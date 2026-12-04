//! `rvault gen`: needs no vault.

use anyhow::Result;
use vault_core::generator::{self, PassphraseOpts, PasswordOpts};

use crate::cli::GenArgs;
use crate::clipboard;

pub fn run(a: GenArgs, clear_secs: u64) -> Result<()> {
    let (secret, bits) = if a.passphrase {
        let o = PassphraseOpts {
            words: a.words,
            ..Default::default()
        };
        (
            generator::passphrase(&o)?,
            generator::passphrase_entropy_bits(&o),
        )
    } else {
        let o = PasswordOpts {
            length: a.length,
            uppercase: !a.no_uppercase,
            digits: !a.no_digits,
            symbols: !a.no_symbols,
            exclude_ambiguous: a.exclude_ambiguous,
            ..Default::default()
        };
        (
            generator::password(&o)?,
            generator::password_entropy_bits(&o),
        )
    };
    if a.copy {
        clipboard::copy_and_clear_later(secret.expose(), clear_secs)?;
        eprintln!("Copied (clears in {clear_secs}s), about {bits:.0} bits.");
    } else {
        println!("{}", secret.expose());
        eprintln!("about {bits:.0} bits of entropy");
    }
    Ok(())
}
