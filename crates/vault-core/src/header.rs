//! Fixed 157-byte binary header of a `.rvault` file (DESIGN.md §4.2). Pure, no crypto.

use crate::{Error, Result};

pub const MAGIC: [u8; 8] = *b"RVAULT\0\x01";
pub const FORMAT_VERSION: u16 = 1;
pub const KDF_ARGON2ID: u8 = 1;
pub const AEAD_XCHACHA20POLY1305: u8 = 1;
pub const HEADER_LEN: usize = 157;
/// End of the bytes authenticated when wrapping the vault key (magic .. aead_id).
pub const WRAP_AAD_END: usize = 53;
pub const NONCE_LEN: usize = 24;
pub const WRAPPED_VK_LEN: usize = 48;
pub const SALT_LEN: usize = 32;

/// Argon2id cost parameters as stored in the header.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct KdfParams {
    pub m_cost_kib: u32,
    pub t_cost: u32,
    pub p_cost: u8,
}

impl Default for KdfParams {
    fn default() -> Self {
        Self {
            m_cost_kib: 65_536,
            t_cost: 3,
            p_cost: 1,
        }
    }
}

impl KdfParams {
    /// Lowest memory cost accepted when reading. Only this crate's own unit-test binary
    /// (`cfg(test)`) lowers it; a cargo feature would leak into other crates through feature
    /// unification (e.g. the `rvault` binary built by `cargo test --workspace`).
    pub const MIN_M_COST_KIB: u32 = if cfg!(test) { 8 } else { 19_456 };
    pub const MAX_M_COST_KIB: u32 = 1_048_576;

    /// The cheapest parameters a release build accepts (19 MiB, one pass). For fast tests.
    pub const MIN: Self = Self {
        m_cost_kib: 19_456,
        t_cost: 1,
        p_cost: 1,
    };

    /// Tiny parameters for this crate's unit tests only.
    #[cfg(test)]
    pub const TEST: Self = Self {
        m_cost_kib: 8,
        t_cost: 1,
        p_cost: 1,
    };

    /// Rejects parameters that would allow a DoS (huge memory) or a downgrade (trivially cheap KDF).
    pub fn validate(&self) -> Result<()> {
        let m_ok = (Self::MIN_M_COST_KIB..=Self::MAX_M_COST_KIB).contains(&self.m_cost_kib);
        let t_ok = (1..=20).contains(&self.t_cost);
        let p_ok = (1..=8).contains(&self.p_cost);
        if m_ok && t_ok && p_ok {
            Ok(())
        } else {
            Err(Error::KdfParamsOutOfRange)
        }
    }
}

/// Parsed header. `encode()` and `parse()` are exact inverses.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Header {
    pub kdf: KdfParams,
    pub kdf_salt: [u8; SALT_LEN],
    pub wrap_nonce: [u8; NONCE_LEN],
    pub wrapped_vk: [u8; WRAPPED_VK_LEN],
    pub body_nonce: [u8; NONCE_LEN],
    pub body_len: u64,
}

impl Header {
    pub fn encode(&self) -> [u8; HEADER_LEN] {
        let mut b = [0u8; HEADER_LEN];
        b[0..8].copy_from_slice(&MAGIC);
        b[8..10].copy_from_slice(&FORMAT_VERSION.to_le_bytes());
        b[10] = KDF_ARGON2ID;
        b[11..15].copy_from_slice(&self.kdf.m_cost_kib.to_le_bytes());
        b[15..19].copy_from_slice(&self.kdf.t_cost.to_le_bytes());
        b[19] = self.kdf.p_cost;
        b[20..52].copy_from_slice(&self.kdf_salt);
        b[52] = AEAD_XCHACHA20POLY1305;
        b[53..77].copy_from_slice(&self.wrap_nonce);
        b[77..125].copy_from_slice(&self.wrapped_vk);
        b[125..149].copy_from_slice(&self.body_nonce);
        b[149..157].copy_from_slice(&self.body_len.to_le_bytes());
        b
    }

    /// Parses a whole file: header plus body. Returns the header and the body ciphertext.
    ///
    /// Fails without panicking on any input: short files, bad magic, unknown algorithms,
    /// out-of-range KDF parameters, and a length mismatch (including trailing bytes).
    pub fn parse(file: &[u8]) -> Result<(Header, &[u8])> {
        if file.len() < HEADER_LEN {
            return Err(Error::InvalidFormat("file shorter than header".into()));
        }
        let (h, body) = file.split_at(HEADER_LEN);
        if h[0..8] != MAGIC {
            return Err(Error::InvalidFormat("bad magic".into()));
        }
        let version = u16::from_le_bytes([h[8], h[9]]);
        if version > FORMAT_VERSION {
            return Err(Error::UnsupportedVersion {
                found: version,
                max: FORMAT_VERSION,
            });
        }
        if version == 0 {
            return Err(Error::InvalidFormat("format_version 0".into()));
        }
        if h[10] != KDF_ARGON2ID {
            return Err(Error::InvalidFormat(format!("unknown kdf_id {}", h[10])));
        }
        if h[52] != AEAD_XCHACHA20POLY1305 {
            return Err(Error::InvalidFormat(format!("unknown aead_id {}", h[52])));
        }
        let kdf = KdfParams {
            m_cost_kib: u32::from_le_bytes(arr(&h[11..15])),
            t_cost: u32::from_le_bytes(arr(&h[15..19])),
            p_cost: h[19],
        };
        kdf.validate()?;
        let body_len = u64::from_le_bytes(arr(&h[149..157]));
        if body_len != body.len() as u64 {
            return Err(Error::InvalidFormat(format!(
                "body_len {body_len} but {} bytes follow the header",
                body.len()
            )));
        }
        let header = Header {
            kdf,
            kdf_salt: arr(&h[20..52]),
            wrap_nonce: arr(&h[53..77]),
            wrapped_vk: arr(&h[77..125]),
            body_nonce: arr(&h[125..149]),
            body_len,
        };
        Ok((header, body))
    }
}

/// Copies a slice whose length the caller already fixed by a constant range.
fn arr<const N: usize>(s: &[u8]) -> [u8; N] {
    let mut a = [0u8; N];
    a.copy_from_slice(s);
    a
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample(body_len: u64) -> Header {
        Header {
            kdf: KdfParams::default(),
            kdf_salt: [1; 32],
            wrap_nonce: [2; 24],
            wrapped_vk: [3; 48],
            body_nonce: [4; 24],
            body_len,
        }
    }

    fn file(h: &Header, body: &[u8]) -> Vec<u8> {
        let mut v = h.encode().to_vec();
        v.extend_from_slice(body);
        v
    }

    #[test]
    fn roundtrip_and_offsets_match_spec() {
        let h = sample(3);
        let f = file(&h, b"abc");
        assert_eq!(&f[0..8], b"RVAULT\0\x01");
        assert_eq!(&f[11..15], &65_536u32.to_le_bytes());
        assert_eq!(&f[149..157], &3u64.to_le_bytes());
        let (parsed, body) = Header::parse(&f).unwrap();
        assert_eq!(parsed, h);
        assert_eq!(body, b"abc");
    }

    #[test]
    fn truncated_input_is_invalid_format_not_panic() {
        let f = file(&sample(0), b"");
        for n in 0..HEADER_LEN {
            assert!(
                matches!(Header::parse(&f[..n]), Err(Error::InvalidFormat(_))),
                "len {n}"
            );
        }
    }

    #[test]
    fn bad_magic_rejected() {
        let mut f = file(&sample(0), b"");
        f[0] = b'X';
        assert!(matches!(Header::parse(&f), Err(Error::InvalidFormat(_))));
    }

    #[test]
    fn newer_version_reports_found_and_max() {
        let mut f = file(&sample(0), b"");
        f[8..10].copy_from_slice(&2u16.to_le_bytes());
        assert!(matches!(
            Header::parse(&f),
            Err(Error::UnsupportedVersion { found: 2, max: 1 })
        ));
    }

    #[test]
    fn trailing_byte_after_body_rejected() {
        let f = file(&sample(3), b"abcX");
        assert!(matches!(Header::parse(&f), Err(Error::InvalidFormat(_))));
    }

    #[test]
    fn kdf_params_just_outside_range_rejected() {
        let bad = [
            KdfParams {
                m_cost_kib: KdfParams::MIN_M_COST_KIB - 1,
                ..Default::default()
            },
            KdfParams {
                m_cost_kib: KdfParams::MAX_M_COST_KIB + 1,
                ..Default::default()
            },
            KdfParams {
                t_cost: 0,
                ..Default::default()
            },
            KdfParams {
                t_cost: 21,
                ..Default::default()
            },
            KdfParams {
                p_cost: 0,
                ..Default::default()
            },
            KdfParams {
                p_cost: 9,
                ..Default::default()
            },
        ];
        for kdf in bad {
            let f = file(&Header { kdf, ..sample(0) }, b"");
            assert!(
                matches!(Header::parse(&f), Err(Error::KdfParamsOutOfRange)),
                "{kdf:?}"
            );
        }
    }

    #[test]
    fn kdf_params_at_range_edges_accepted() {
        for kdf in [
            KdfParams {
                m_cost_kib: KdfParams::MIN_M_COST_KIB,
                t_cost: 1,
                p_cost: 1,
            },
            KdfParams {
                m_cost_kib: KdfParams::MAX_M_COST_KIB,
                t_cost: 20,
                p_cost: 8,
            },
        ] {
            assert!(Header::parse(&file(&Header { kdf, ..sample(0) }, b"")).is_ok());
        }
    }
}
