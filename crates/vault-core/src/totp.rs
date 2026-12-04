//! Time-based one-time passwords (RFC 6238 on top of RFC 4226 HOTP).

use hmac::{Hmac, KeyInit, Mac};

use crate::model::{TotpAlgorithm, TotpConfig};
use crate::{Error, Result, Secret};

/// HMAC of the 8-byte big-endian counter. HMAC accepts keys of any length, so this cannot fail.
macro_rules! hmac {
    ($digest:ty, $key:expr, $counter:expr) => {{
        let mut mac = <Hmac<$digest> as KeyInit>::new_from_slice($key)
            .map_err(|_| Error::InvalidInput("bad TOTP key".into()))?;
        mac.update(&$counter.to_be_bytes());
        mac.finalize().into_bytes().to_vec()
    }};
}

/// Current code for `cfg` at `unix_secs`, plus seconds until it changes.
pub fn code(cfg: &TotpConfig, unix_secs: u64) -> Result<(String, u32)> {
    validate(cfg.digits, cfg.period)?;
    let key = zeroize::Zeroizing::new(decode_secret(cfg.secret.expose())?);
    let counter = unix_secs / cfg.period;
    let mac = match cfg.algorithm {
        TotpAlgorithm::Sha1 => hmac!(sha1::Sha1, &key, counter),
        TotpAlgorithm::Sha256 => hmac!(sha2::Sha256, &key, counter),
        TotpAlgorithm::Sha512 => hmac!(sha2::Sha512, &key, counter),
    };
    // RFC 4226 §5.3 dynamic truncation.
    let offset = usize::from(mac[mac.len() - 1] & 0x0f);
    let bin = u32::from_be_bytes([
        mac[offset],
        mac[offset + 1],
        mac[offset + 2],
        mac[offset + 3],
    ]) & 0x7fff_ffff;
    let value = bin % 10u32.pow(cfg.digits);
    let remaining = u32::try_from(cfg.period - unix_secs % cfg.period).unwrap_or(u32::MAX);
    Ok((
        format!("{value:0width$}", width = cfg.digits as usize),
        remaining,
    ))
}

fn validate(digits: u32, period: u64) -> Result<()> {
    if !(6..=8).contains(&digits) {
        return Err(Error::InvalidInput(format!(
            "TOTP digits must be 6-8, got {digits}"
        )));
    }
    if period == 0 {
        return Err(Error::InvalidInput("TOTP period must be > 0".into()));
    }
    Ok(())
}

/// Normalizes a user-typed base32 secret: upper case, no spaces/dashes, no padding.
fn normalize_secret(s: &str) -> String {
    s.chars()
        .filter(|c| !c.is_whitespace() && *c != '-' && *c != '=')
        .map(|c| c.to_ascii_uppercase())
        .collect()
}

fn decode_secret(s: &str) -> Result<Vec<u8>> {
    let bytes = data_encoding::BASE32_NOPAD
        .decode(normalize_secret(s).as_bytes())
        .map_err(|_| Error::InvalidInput("TOTP secret is not valid base32".into()))?;
    if bytes.is_empty() {
        return Err(Error::InvalidInput("TOTP secret is empty".into()));
    }
    Ok(bytes)
}

/// Parses an `otpauth://totp/...` URI as produced by QR codes.
/// Only TOTP is supported; label and issuer are ignored (the entry title holds that).
pub fn parse_otpauth_uri(uri: &str) -> Result<TotpConfig> {
    let bad = |why: &str| Error::InvalidInput(format!("otpauth URI: {why}"));
    let rest = uri
        .strip_prefix("otpauth://totp/")
        .ok_or_else(|| bad("must start with otpauth://totp/"))?;
    let query = rest
        .split_once('?')
        .map(|(_, q)| q)
        .ok_or_else(|| bad("missing parameters"))?;
    let (mut secret, mut digits, mut period, mut algorithm) =
        (None, 6u32, 30u64, TotpAlgorithm::Sha1);
    for pair in query.split('&') {
        let (k, v) = pair.split_once('=').unwrap_or((pair, ""));
        let v = percent_decode(v).ok_or_else(|| bad("bad percent-encoding"))?;
        match k.to_ascii_lowercase().as_str() {
            "secret" => secret = Some(normalize_secret(&v)),
            "digits" => digits = v.parse().map_err(|_| bad("digits"))?,
            "period" => period = v.parse().map_err(|_| bad("period"))?,
            "algorithm" => {
                algorithm = match v.to_ascii_uppercase().as_str() {
                    "SHA1" => TotpAlgorithm::Sha1,
                    "SHA256" => TotpAlgorithm::Sha256,
                    "SHA512" => TotpAlgorithm::Sha512,
                    _ => return Err(bad("unsupported algorithm")),
                }
            }
            _ => {}
        }
    }
    let secret = secret.ok_or_else(|| bad("missing secret"))?;
    validate(digits, period)?;
    decode_secret(&secret)?;
    Ok(TotpConfig {
        secret: Secret::new(secret),
        digits,
        period,
        algorithm,
    })
}

fn percent_decode(s: &str) -> Option<String> {
    let b = s.as_bytes();
    let mut out = Vec::with_capacity(b.len());
    let mut i = 0;
    while i < b.len() {
        match b[i] {
            b'%' => {
                let hex = std::str::from_utf8(b.get(i + 1..i + 3)?).ok()?;
                out.push(u8::from_str_radix(hex, 16).ok()?);
                i += 3;
            }
            b'+' => {
                out.push(b' ');
                i += 1;
            }
            c => {
                out.push(c);
                i += 1;
            }
        }
    }
    String::from_utf8(out).ok()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::Secret;
    use crate::model::TotpAlgorithm;

    fn cfg(ascii_key: &str, algorithm: TotpAlgorithm) -> TotpConfig {
        TotpConfig {
            secret: Secret::new(data_encoding::BASE32_NOPAD.encode(ascii_key.as_bytes())),
            digits: 8,
            period: 30,
            algorithm,
        }
    }

    /// RFC 6238 Appendix B.
    #[test]
    fn rfc6238_test_vectors() {
        let sha1 = cfg("12345678901234567890", TotpAlgorithm::Sha1);
        let sha256 = cfg("12345678901234567890123456789012", TotpAlgorithm::Sha256);
        let sha512 = cfg(
            "1234567890123456789012345678901234567890123456789012345678901234",
            TotpAlgorithm::Sha512,
        );
        let table: [(u64, &str, &str, &str); 6] = [
            (59, "94287082", "46119246", "90693936"),
            (1_111_111_109, "07081804", "68084774", "25091201"),
            (1_111_111_111, "14050471", "67062674", "99943326"),
            (1_234_567_890, "89005924", "91819424", "93441116"),
            (2_000_000_000, "69279037", "90698825", "38618901"),
            (20_000_000_000, "65353130", "77737706", "47863826"),
        ];
        for (t, c1, c256, c512) in table {
            assert_eq!(code(&sha1, t).unwrap().0, c1, "sha1 t={t}");
            assert_eq!(code(&sha256, t).unwrap().0, c256, "sha256 t={t}");
            assert_eq!(code(&sha512, t).unwrap().0, c512, "sha512 t={t}");
        }
    }

    #[test]
    fn remaining_seconds_counts_down_within_period() {
        let c = cfg("12345678901234567890", TotpAlgorithm::Sha1);
        assert_eq!(code(&c, 60).unwrap().1, 30);
        assert_eq!(code(&c, 89).unwrap().1, 1);
    }

    #[test]
    fn parses_typical_otpauth_uri() {
        let uri = "otpauth://totp/Example:alice%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=Example&algorithm=SHA256&digits=8&period=60";
        let c = parse_otpauth_uri(uri).unwrap();
        assert_eq!(c.secret.expose(), "JBSWY3DPEHPK3PXP");
        assert_eq!(
            (c.digits, c.period, c.algorithm),
            (8, 60, TotpAlgorithm::Sha256)
        );
    }

    #[test]
    fn otpauth_defaults_and_lenient_secret() {
        let c = parse_otpauth_uri("otpauth://totp/x?secret=jbsw%20y3dp%20ehpk%203pxp").unwrap();
        assert_eq!(c.secret.expose(), "JBSWY3DPEHPK3PXP");
        assert_eq!(
            (c.digits, c.period, c.algorithm),
            (6, 30, TotpAlgorithm::Sha1)
        );
    }

    #[test]
    fn rejects_bad_otpauth_uris() {
        for uri in [
            "https://example.com",
            "otpauth://hotp/x?secret=JBSWY3DPEHPK3PXP&counter=1",
            "otpauth://totp/x",
            "otpauth://totp/x?secret=not-base32!",
            "otpauth://totp/x?secret=JBSWY3DPEHPK3PXP&digits=12",
            "otpauth://totp/x?secret=JBSWY3DPEHPK3PXP&period=0",
            "otpauth://totp/x?secret=JBSWY3DPEHPK3PXP&algorithm=MD5",
        ] {
            assert!(parse_otpauth_uri(uri).is_err(), "{uri}");
        }
    }
}
