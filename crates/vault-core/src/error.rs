//! Error type shared by every public API of `vault-core`.

/// All failures `vault-core` can report.
///
/// A wrong password and a tampered file are intentionally indistinguishable
/// (`WrongPasswordOrCorrupted`): the AEAD tag cannot tell them apart.
#[derive(Debug, thiserror::Error)]
pub enum Error {
    #[error("wrong password or corrupted vault file")]
    WrongPasswordOrCorrupted,
    #[error("unsupported format version {found} (this build supports up to {max})")]
    UnsupportedVersion { found: u16, max: u16 },
    #[error("invalid vault format: {0}")]
    InvalidFormat(String),
    #[error("invalid input: {0}")]
    InvalidInput(String),
    #[error("KDF parameters out of the accepted range")]
    KdfParamsOutOfRange,
    #[error("the two vaults have different vault_id and cannot be merged")]
    VaultMismatch,
    #[error("entry not found")]
    EntryNotFound,
    #[error("vault file is locked by another process")]
    Locked,
    #[error(transparent)]
    Io(#[from] std::io::Error),
    #[error(transparent)]
    Serde(#[from] serde_json::Error),
}

pub type Result<T, E = Error> = std::result::Result<T, E>;
