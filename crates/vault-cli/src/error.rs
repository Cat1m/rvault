//! CLI-specific errors and the mapping of every failure to a process exit code.

use std::fmt;

/// Failures that only exist at the CLI level.
#[derive(Debug)]
pub enum CliError {
    /// No entry matches the query.
    NotFound(String),
    /// Several entries match and nobody could pick one.
    Ambiguous(String),
    /// The user said no.
    Aborted,
}

impl fmt::Display for CliError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NotFound(q) => write!(f, "no entry matches \"{q}\""),
            Self::Ambiguous(list) => write!(
                f,
                "several entries match; use a longer query or an id:\n{list}"
            ),
            Self::Aborted => f.write_str("aborted"),
        }
    }
}

impl std::error::Error for CliError {}

/// 0 ok · 1 other · 2 usage (clap) · 3 wrong password or corrupted · 4 locked · 5 not found or ambiguous.
pub fn exit_code(err: &anyhow::Error) -> u8 {
    for cause in err.chain() {
        if let Some(e) = cause.downcast_ref::<vault_core::Error>() {
            return match e {
                vault_core::Error::WrongPasswordOrCorrupted => 3,
                vault_core::Error::Locked => 4,
                vault_core::Error::EntryNotFound => 5,
                _ => 1,
            };
        }
        if let Some(e) = cause.downcast_ref::<CliError>() {
            return match e {
                CliError::NotFound(_) | CliError::Ambiguous(_) => 5,
                CliError::Aborted => 1,
            };
        }
    }
    1
}

#[cfg(test)]
mod tests {
    use super::*;
    use anyhow::Context;

    #[test]
    fn codes_survive_added_context() {
        let wrapped = Err::<(), _>(vault_core::Error::WrongPasswordOrCorrupted)
            .context("opening vault")
            .unwrap_err();
        assert_eq!(exit_code(&wrapped), 3);
        assert_eq!(exit_code(&anyhow::Error::new(vault_core::Error::Locked)), 4);
        assert_eq!(
            exit_code(&anyhow::Error::new(CliError::NotFound("x".into()))),
            5
        );
        assert_eq!(exit_code(&anyhow::anyhow!("anything else")), 1);
    }
}
