//! Key hierarchy (DESIGN.md §4.1): password ─Argon2id→ KEK ─wraps→ VK ─encrypts→ body.

use argon2::{Algorithm, Argon2, Params, Version};
use chacha20poly1305::aead::{Aead, KeyInit, Payload};
use chacha20poly1305::{Key, XChaCha20Poly1305, XNonce};
use zeroize::Zeroizing;

use crate::header::{HEADER_LEN, Header, KdfParams, NONCE_LEN, SALT_LEN, WRAP_AAD_END};
use crate::{Error, Result};

const TAG_LEN: usize = 16;

/// The random 32-byte key that encrypts the vault body. Stable across password changes.
#[derive(Clone, PartialEq, Eq)]
pub struct VaultKey(Zeroizing<[u8; 32]>);

impl VaultKey {
    pub fn generate() -> Self {
        Self(Zeroizing::new(random_bytes()))
    }

    pub fn from_bytes(bytes: [u8; 32]) -> Self {
        Self(Zeroizing::new(bytes))
    }

    /// Raw bytes, e.g. to store in the OS keychain. Handle with care.
    pub fn as_bytes(&self) -> &[u8; 32] {
        &self.0
    }
}

impl std::fmt::Debug for VaultKey {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("VaultKey(***)")
    }
}

/// Fills an array from the OS CSPRNG. Panics only if the OS has no randomness source,
/// in which case no safe operation is possible anyway.
pub fn random_bytes<const N: usize>() -> [u8; N] {
    let mut b = [0u8; N];
    getrandom::fill(&mut b).expect("OS random number generator unavailable");
    b
}

/// Runs Argon2id to turn the master password into the key-encryption key.
pub fn derive_kek(
    password: &[u8],
    salt: &[u8; SALT_LEN],
    kdf: KdfParams,
) -> Result<Zeroizing<[u8; 32]>> {
    let params = Params::new(kdf.m_cost_kib, kdf.t_cost, u32::from(kdf.p_cost), Some(32))
        .map_err(|_| Error::KdfParamsOutOfRange)?;
    let mut kek = Zeroizing::new([0u8; 32]);
    Argon2::new(Algorithm::Argon2id, Version::V0x13, params)
        .hash_password_into(password, salt, kek.as_mut())
        .map_err(|_| Error::KdfParamsOutOfRange)?;
    Ok(kek)
}

fn cipher(key: &[u8; 32]) -> XChaCha20Poly1305 {
    XChaCha20Poly1305::new(&Key::from(*key))
}

/// Builds a fresh header for `vk` protected by `password`: new salt, new wrap nonce.
/// Used on create, password change and KDF change. Body fields are filled by [`seal`].
pub fn new_header(password: &[u8], kdf: KdfParams, vk: &VaultKey) -> Result<Header> {
    kdf.validate()?;
    let mut header = Header {
        kdf,
        kdf_salt: random_bytes(),
        wrap_nonce: random_bytes(),
        wrapped_vk: [0; 48],
        body_nonce: [0; NONCE_LEN],
        body_len: 0,
    };
    let kek = derive_kek(password, &header.kdf_salt, kdf)?;
    let aad = header.encode();
    let wrapped = cipher(&kek)
        .encrypt(
            &XNonce::from(header.wrap_nonce),
            Payload {
                msg: vk.as_bytes(),
                aad: &aad[..WRAP_AAD_END],
            },
        )
        .map_err(|_| Error::InvalidFormat("vault key wrap failed".into()))?;
    header.wrapped_vk.copy_from_slice(&wrapped);
    Ok(header)
}

/// Encrypts `plaintext` under `vk` with a fresh body nonce and returns the complete file bytes.
/// `header` is updated in place (body_nonce, body_len) so the caller can keep it.
pub fn seal(header: &mut Header, vk: &VaultKey, plaintext: &[u8]) -> Result<Vec<u8>> {
    header.body_nonce = random_bytes();
    header.body_len = (plaintext.len() + TAG_LEN) as u64;
    let aad = header.encode();
    let ct = cipher(vk.as_bytes())
        .encrypt(
            &XNonce::from(header.body_nonce),
            Payload {
                msg: plaintext,
                aad: &aad,
            },
        )
        .map_err(|_| Error::InvalidFormat("body encryption failed".into()))?;
    let mut file = Vec::with_capacity(HEADER_LEN + ct.len());
    file.extend_from_slice(&aad);
    file.extend_from_slice(&ct);
    Ok(file)
}

/// Decrypts a file with an already-known vault key (no Argon2). Used by biometric unlock and autofill.
pub fn open_with_key(file: &[u8], vk: &VaultKey) -> Result<(Header, Zeroizing<Vec<u8>>)> {
    let (header, body) = Header::parse(file)?;
    let plaintext = cipher(vk.as_bytes())
        .decrypt(
            &XNonce::from(header.body_nonce),
            Payload {
                msg: body,
                aad: &file[..HEADER_LEN],
            },
        )
        .map_err(|_| Error::WrongPasswordOrCorrupted)?;
    Ok((header, Zeroizing::new(plaintext)))
}

/// Unwraps the vault key stored in `header` with the master password (runs Argon2).
pub fn unwrap_vk(header: &Header, password: &[u8]) -> Result<VaultKey> {
    let kek = derive_kek(password, &header.kdf_salt, header.kdf)?;
    let aad = header.encode();
    let vk_bytes = Zeroizing::new(
        cipher(&kek)
            .decrypt(
                &XNonce::from(header.wrap_nonce),
                Payload {
                    msg: &header.wrapped_vk,
                    aad: &aad[..WRAP_AAD_END],
                },
            )
            .map_err(|_| Error::WrongPasswordOrCorrupted)?,
    );
    let mut raw = [0u8; 32];
    raw.copy_from_slice(&vk_bytes);
    Ok(VaultKey::from_bytes(raw))
}

/// Unwraps the vault key with the master password, then decrypts the body.
pub fn open_with_password(
    file: &[u8],
    password: &[u8],
) -> Result<(Header, VaultKey, Zeroizing<Vec<u8>>)> {
    let (header, _) = Header::parse(file)?;
    let vk = unwrap_vk(&header, password)?;
    let (header, plaintext) = open_with_key(file, &vk)?;
    Ok((header, vk, plaintext))
}

#[cfg(test)]
mod tests {
    use super::*;

    const PW: &[u8] = b"correct horse";

    fn make(plaintext: &[u8]) -> (Vec<u8>, VaultKey) {
        let vk = VaultKey::generate();
        let mut h = new_header(PW, KdfParams::TEST, &vk).unwrap();
        (seal(&mut h, &vk, plaintext).unwrap(), vk)
    }

    #[test]
    fn roundtrip_with_password_and_with_key() {
        let (file, vk) = make(b"{\"hello\":1}");
        let (_, got_vk, pt) = open_with_password(&file, PW).unwrap();
        assert_eq!(got_vk, vk);
        assert_eq!(&pt[..], b"{\"hello\":1}");
        assert_eq!(&open_with_key(&file, &vk).unwrap().1[..], b"{\"hello\":1}");
    }

    #[test]
    fn wrong_password_is_wrong_password_or_corrupted() {
        let (file, _) = make(b"x");
        assert!(matches!(
            open_with_password(&file, b"nope"),
            Err(Error::WrongPasswordOrCorrupted)
        ));
    }

    #[test]
    fn wrong_key_is_wrong_password_or_corrupted() {
        let (file, _) = make(b"x");
        assert!(matches!(
            open_with_key(&file, &VaultKey::generate()),
            Err(Error::WrongPasswordOrCorrupted)
        ));
    }

    /// Every single header byte is authenticated: flipping any of them must make opening fail.
    /// Structural bytes (magic, version, algorithm ids, KDF params, body_len) may fail earlier
    /// with a format error; every other byte must fail the AEAD check.
    #[test]
    fn flipping_any_header_byte_fails() {
        let (file, _) = make(b"secret payload");
        let structural = |i: usize| i < 20 || i == 52 || (149..157).contains(&i);
        for i in 0..HEADER_LEN {
            let mut f = file.clone();
            f[i] ^= 0x01;
            let r = open_with_password(&f, PW);
            assert!(r.is_err(), "byte {i} flip was accepted");
            if !structural(i) {
                assert!(
                    matches!(r, Err(Error::WrongPasswordOrCorrupted)),
                    "byte {i}: {:?}",
                    r.err()
                );
            }
        }
    }

    #[test]
    fn flipping_any_body_byte_fails() {
        let (file, vk) = make(b"secret payload");
        for i in HEADER_LEN..file.len() {
            let mut f = file.clone();
            f[i] ^= 0x80;
            assert!(
                matches!(open_with_key(&f, &vk), Err(Error::WrongPasswordOrCorrupted)),
                "byte {i}"
            );
        }
    }

    /// Splicing: a different valid header for the same VK (e.g. from before a password change)
    /// glued onto this body must not open. Only the full-header AAD on the body prevents it.
    #[test]
    fn body_is_bound_to_its_exact_header() {
        let (file, vk) = make(b"secret payload");
        let (orig, _) = Header::parse(&file).unwrap();
        let mut other = new_header(b"old password", KdfParams::TEST, &vk).unwrap();
        other.body_nonce = orig.body_nonce;
        other.body_len = orig.body_len;
        let mut spliced = other.encode().to_vec();
        spliced.extend_from_slice(&file[HEADER_LEN..]);
        assert!(matches!(
            open_with_key(&spliced, &vk),
            Err(Error::WrongPasswordOrCorrupted)
        ));
    }

    #[test]
    fn every_seal_uses_a_new_body_nonce() {
        let vk = VaultKey::generate();
        let mut h = new_header(PW, KdfParams::TEST, &vk).unwrap();
        let a = seal(&mut h, &vk, b"same").unwrap();
        let b = seal(&mut h, &vk, b"same").unwrap();
        assert_ne!(a[125..149], b[125..149]);
        assert_ne!(a, b);
    }

    #[test]
    fn plaintext_does_not_appear_in_file() {
        let (file, _) = make(b"VERY-RECOGNIZABLE-TITLE");
        assert!(!file.windows(23).any(|w| w == b"VERY-RECOGNIZABLE-TITLE"));
    }

    #[test]
    fn vault_key_debug_is_redacted() {
        assert_eq!(
            format!("{:?}", VaultKey::from_bytes([7; 32])),
            "VaultKey(***)"
        );
    }
}
