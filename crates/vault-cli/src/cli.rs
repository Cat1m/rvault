//! Command-line surface (DESIGN.md §9). No flag ever takes the master password as a value:
//! it is read from the console, or from stdin with `--password-stdin`.

use std::path::PathBuf;

use clap::{Args, Parser, Subcommand};

#[derive(Debug, Parser)]
#[command(
    name = "rvault",
    version,
    about = "Personal password manager",
    max_term_width = 100
)]
pub struct Cli {
    /// Vault file to use (overrides RVAULT_PATH and the config file).
    #[arg(long, global = true, value_name = "PATH")]
    pub vault: Option<PathBuf>,

    /// Read passwords from stdin, one per line, instead of the console (for scripts).
    #[arg(long, global = true)]
    pub password_stdin: bool,

    #[command(subcommand)]
    pub command: Command,
}

#[derive(Debug, Subcommand)]
pub enum Command {
    /// Create a new vault.
    Init(InitArgs),
    /// Add an entry.
    Add(AddArgs),
    /// Copy an entry's password to the clipboard (or show a field).
    Get(GetArgs),
    /// Edit an entry, field by field or with --set.
    Edit(EditArgs),
    /// Delete an entry.
    Rm(RmArgs),
    /// List entries (never shows secrets).
    Ls(LsArgs),
    /// Fuzzy search titles, usernames, URLs and tags.
    Search(SearchArgs),
    /// Show an entry's password history.
    History(HistoryArgs),
    /// Generate a password or passphrase.
    Gen(GenArgs),
    /// Merge another copy of this vault (e.g. a sync conflict file) into it.
    Merge(MergeArgs),
    /// Change the master password.
    Passwd(PasswdArgs),
    /// Change the key-derivation cost.
    Kdf(KdfArgs),
    /// List or restore local backups.
    #[command(subcommand)]
    Backup(BackupCommand),
    /// Open the vault, check it and report conflict copies.
    Verify,
    /// Internal: owns the clipboard for a while, then clears it. Secret arrives on stdin.
    #[command(name = "__clip", hide = true)]
    Clip(ClipArgs),
}

#[derive(Debug, Args)]
pub struct InitArgs {
    /// Where to create the vault (default: the configured vault path).
    #[arg(long)]
    pub path: Option<PathBuf>,
    /// Accept a master password that zxcvbn rates as weak.
    #[arg(long)]
    pub allow_weak: bool,
    #[command(flatten)]
    pub kdf: KdfOverride,
}

/// Argon2id cost; defaults to DESIGN.md §4.3.
#[derive(Debug, Args, Default, Clone)]
pub struct KdfOverride {
    /// Memory cost in KiB.
    #[arg(long = "kdf-m", hide = true)]
    pub m: Option<u32>,
    /// Iterations.
    #[arg(long = "kdf-t", hide = true)]
    pub t: Option<u32>,
    /// Parallelism.
    #[arg(long = "kdf-p", hide = true)]
    pub p: Option<u8>,
}

#[derive(Debug, Args)]
pub struct AddArgs {
    #[arg(long)]
    pub title: Option<String>,
    #[arg(long = "user")]
    pub username: Option<String>,
    /// Repeat for several URLs.
    #[arg(long = "url")]
    pub urls: Vec<String>,
    /// Repeat for several tags.
    #[arg(long = "tag")]
    pub tags: Vec<String>,
    /// Generate a 20-character password.
    #[arg(long = "gen", conflicts_with = "prompt_password")]
    pub generate: bool,
    /// Type the password (hidden input).
    #[arg(long)]
    pub prompt_password: bool,
    /// Ask for a note (one line).
    #[arg(long)]
    pub note: bool,
    /// otpauth:// URI for TOTP. It contains the TOTP secret: prefer --totp-prompt.
    #[arg(long, value_name = "URI")]
    pub totp: Option<String>,
    /// Ask for the otpauth:// URI (keeps it out of shell history).
    #[arg(long, conflicts_with = "totp")]
    pub totp_prompt: bool,
    /// Store as a secure note instead of a login.
    #[arg(long)]
    pub secure_note: bool,
    #[arg(long)]
    pub favorite: bool,
}

#[derive(Debug, Args)]
pub struct GetArgs {
    pub query: String,
    /// Print the password instead of copying it.
    #[arg(long, conflicts_with_all = ["field", "totp"])]
    pub show: bool,
    /// Print one field: username, url, notes, totp, password, title or a custom field name.
    #[arg(long, value_name = "F")]
    pub field: Option<String>,
    /// Copy the current TOTP code.
    #[arg(long, conflicts_with = "field")]
    pub totp: bool,
    /// With --field: print {"field": …, "value": …}.
    #[arg(long, requires = "field")]
    pub json: bool,
}

#[derive(Debug, Args)]
pub struct EditArgs {
    pub query: String,
    /// Set a non-secret field without prompts: title, username, urls, tags, favorite.
    /// Lists are comma-separated. Secrets cannot be set here (shell history).
    #[arg(long = "set", value_name = "FIELD=VALUE")]
    pub set: Vec<String>,
}

#[derive(Debug, Args)]
pub struct RmArgs {
    pub query: String,
    /// Do not ask for confirmation.
    #[arg(long)]
    pub yes: bool,
}

#[derive(Debug, Args)]
pub struct LsArgs {
    #[arg(long)]
    pub tag: Option<String>,
    #[arg(long)]
    pub favorites: bool,
    #[arg(long)]
    pub json: bool,
}

#[derive(Debug, Args)]
pub struct SearchArgs {
    pub text: String,
    #[arg(long)]
    pub json: bool,
}

#[derive(Debug, Args)]
pub struct HistoryArgs {
    pub query: String,
    /// Print the old passwords themselves.
    #[arg(long)]
    pub show: bool,
}

#[derive(Debug, Args)]
pub struct GenArgs {
    /// Password length.
    #[arg(short, long, default_value_t = 20)]
    pub length: usize,
    #[arg(long)]
    pub no_symbols: bool,
    #[arg(long)]
    pub no_digits: bool,
    #[arg(long)]
    pub no_uppercase: bool,
    /// Leave out look-alike characters (Il1O0o…).
    #[arg(long)]
    pub exclude_ambiguous: bool,
    /// Generate a passphrase from the EFF wordlist instead.
    #[arg(long)]
    pub passphrase: bool,
    /// Number of words for --passphrase.
    #[arg(short, long, default_value_t = 6)]
    pub words: usize,
    /// Copy instead of printing.
    #[arg(long)]
    pub copy: bool,
}

#[derive(Debug, Args)]
pub struct MergeArgs {
    /// The other vault file. It is never modified or deleted.
    pub file: PathBuf,
}

#[derive(Debug, Args)]
pub struct PasswdArgs {
    #[arg(long)]
    pub allow_weak: bool,
}

#[derive(Debug, Args)]
pub struct KdfArgs {
    /// Memory cost in KiB (default 65536).
    #[arg(long)]
    pub m: Option<u32>,
    /// Iterations (default 3).
    #[arg(long)]
    pub t: Option<u32>,
    /// Parallelism (default 1).
    #[arg(long)]
    pub p: Option<u8>,
}

#[derive(Debug, Subcommand)]
pub enum BackupCommand {
    /// List backups of this vault, newest first.
    List,
    /// Replace the vault with a backup (the current file is backed up first).
    Restore {
        /// Backup file path, or a name from `rvault backup list`.
        file: PathBuf,
        #[arg(long)]
        yes: bool,
    },
}

#[derive(Debug, Args)]
pub struct ClipArgs {
    #[arg(long)]
    pub secs: u64,
}

#[cfg(test)]
mod tests {
    use super::*;
    use clap::CommandFactory;

    #[test]
    fn cli_definition_is_valid() {
        Cli::command().debug_assert();
    }

    /// The master password must never be passable as an argument value.
    #[test]
    fn no_flag_takes_a_password_value() {
        fn walk(cmd: &clap::Command, path: &str) {
            for a in cmd.get_arguments() {
                let id = a.get_id().as_str().to_lowercase();
                let takes_value = a.get_action().takes_values();
                assert!(
                    !(id.contains("password") && takes_value),
                    "{path} --{id} takes a value"
                );
            }
            for sub in cmd.get_subcommands() {
                walk(sub, &format!("{path} {}", sub.get_name()));
            }
        }
        walk(&Cli::command(), "rvault");
    }
}
