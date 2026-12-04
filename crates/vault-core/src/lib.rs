//! Core of rvault: file format, crypto, data model, merge, storage, generator and TOTP.
//!
//! Everything a front end (CLI, Flutter bridge, native FFI) needs lives here; front ends stay thin.
#![forbid(unsafe_code)]

pub mod atomic;
pub mod backup;
pub mod clock;
pub mod crypto;
pub mod error;
pub mod generator;
pub mod header;
pub mod merge;
pub mod model;
pub mod search;
pub mod secret;
pub mod storage;
pub mod strength;
pub mod totp;

pub use crypto::VaultKey;
pub use error::{Error, Result};
pub use header::KdfParams;
pub use merge::merge;
pub use model::{DeviceId, Entry, EntryDraft, EntryKind, EntryPatch, Vault};
pub use search::{EntrySummary, Filter};
pub use secret::Secret;
pub use storage::{Credential, MergeReport, Options, SaveReport, UnlockedVault};
