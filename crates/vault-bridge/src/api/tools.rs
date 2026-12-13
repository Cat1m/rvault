use vault_core::generator::{self, PassphraseOpts, PasswordOpts};
use vault_core::{DeviceId, Secret, strength};

use super::types::*;

pub fn new_device_id() -> String {
    DeviceId::generate().0
}

pub fn generate_password(length: u32, symbols: bool) -> Result<Generated, BridgeError> {
    let opts = PasswordOpts {
        length: length as usize,
        symbols,
        ..PasswordOpts::default()
    };
    Ok(Generated {
        value: generator::password(&opts)?.expose().to_owned(),
        entropy_bits: generator::password_entropy_bits(&opts),
    })
}

pub fn generate_passphrase(words: u32) -> Result<Generated, BridgeError> {
    let opts = PassphraseOpts {
        words: words as usize,
        ..PassphraseOpts::default()
    };
    Ok(Generated {
        value: generator::passphrase(&opts)?.expose().to_owned(),
        entropy_bits: generator::passphrase_entropy_bits(&opts),
    })
}

pub fn assess_strength(password: String) -> Strength {
    let report = strength::assess(&Secret::new(password), &["rvault"]);
    let verdict = match report.verdict {
        strength::Verdict::TooWeak => StrengthVerdict::TooWeak,
        strength::Verdict::Weak => StrengthVerdict::Weak,
        strength::Verdict::Strong => StrengthVerdict::Strong,
    };
    Strength {
        score: report.score,
        verdict,
        hints: report.hints,
    }
}

pub fn bridge_version() -> String {
    env!("CARGO_PKG_VERSION").to_owned()
}
