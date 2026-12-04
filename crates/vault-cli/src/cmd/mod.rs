//! Shared plumbing for commands: config, opening and saving the vault, picking an entry.

pub mod entries;
pub mod generate;
pub mod vault;

use std::io::IsTerminal;
use std::path::PathBuf;
use std::time::Duration;

use anyhow::{Context, Result};
use uuid::Uuid;
use vault_core::{Credential, Options, SaveReport, Secret, UnlockedVault};

use crate::config::{self, Config, Dirs};
use crate::error::CliError;
use crate::prompt::Prompter;
use crate::query::{self, Resolved};

pub struct Ctx {
    pub vault_flag: Option<PathBuf>,
    pub dirs: Dirs,
    pub config: Config,
    pub prompt: Prompter<std::io::StdinLock<'static>>,
}

/// An open vault plus the master password it was opened with (needed by `passwd`/`kdf`).
pub struct Opened {
    pub vault: UnlockedVault,
    pub password: Secret,
}

impl Ctx {
    pub fn new(vault_flag: Option<PathBuf>, password_stdin: bool) -> Result<Self> {
        let dirs = Dirs::from_env()?;
        let config = Config::load_or_create(&dirs)?;
        Ok(Self {
            vault_flag,
            dirs,
            config,
            prompt: Prompter::from_stdin(password_stdin),
        })
    }

    pub fn vault_path(&self) -> Result<PathBuf> {
        let env = std::env::var_os("RVAULT_PATH")
            .filter(|v| !v.is_empty())
            .map(PathBuf::from);
        config::resolve_vault_path(
            self.vault_flag.as_deref(),
            env.as_deref(),
            self.config.vault_path.as_deref(),
        )
    }

    pub fn options(&self) -> Options {
        Options {
            backup_root: Some(self.dirs.backup_root()),
            mirror_root: Some(self.dirs.mirror_root()),
            backup_policy: self.config.backup_policy(),
            conflict_patterns: self.config.conflict_patterns.clone(),
            lock_timeout: Duration::from_secs(2),
        }
    }

    /// Asks for the master password, opens the vault, writes back anything this device's mirror
    /// restored, and warns about sync-conflict copies and mirror problems.
    pub fn open(&mut self) -> Result<Opened> {
        let path = self.vault_path()?;
        if !path.exists() {
            anyhow::bail!(
                "vault file {} does not exist (run `rvault init`?)",
                path.display()
            );
        }
        let password = self.prompt.secret("Master password")?;
        let vault = UnlockedVault::open(
            &path,
            Credential::Password(&password),
            self.config.device(),
            self.options(),
        )
        .with_context(|| format!("cannot open {}", path.display()))?;
        let mut vault = vault;
        let healed = vault.healed_from_mirror();
        if healed > 0 {
            // Persist now: a read-only command would otherwise leave the shared file without them.
            vault.save()?;
            eprintln!(
                "Restored {healed} change(s) made on this device that the synced file had lost \
                 (it was overwritten from an older copy). Saved them back."
            );
        }
        if let Some(problem) = vault.mirror_problem() {
            eprintln!("warning: {problem}");
        }
        if let Ok(conflicts) = vault.find_conflict_copies()
            && !conflicts.is_empty()
        {
            eprintln!("warning: found sync-conflict copies of this vault:");
            for c in &conflicts {
                eprintln!("  {}", c.display());
            }
            eprintln!("  merge each with `rvault merge <file>`, then delete it yourself.");
        }
        Ok(Opened { vault, password })
    }

    /// Resolves a query to one entry id, asking the user when several match.
    pub fn pick(&mut self, v: &UnlockedVault, q: &str) -> Result<Uuid> {
        match query::resolve(v.vault(), q) {
            Resolved::One(id) => Ok(id),
            Resolved::None => Err(CliError::NotFound(q.to_owned()).into()),
            Resolved::Many(hits) => {
                let labels: Vec<String> = hits.iter().map(crate::output::one_line).collect();
                match self.prompt.choose("Several entries match:", &labels)? {
                    Some(i) => Ok(hits[i].id),
                    None => Err(CliError::Ambiguous(labels.join("\n")).into()),
                }
            }
        }
    }

    pub fn confirm_or_abort(&mut self, question: &str, yes: bool) -> Result<()> {
        if yes || self.prompt.confirm(question)? {
            Ok(())
        } else {
            Err(CliError::Aborted.into())
        }
    }
}

/// Saves and tells the user if changes from another device were merged in.
pub fn save(v: &mut UnlockedVault) -> Result<SaveReport> {
    let r = v.save()?;
    if r.merged_from_disk && r.entries_changed > 0 {
        eprintln!(
            "Merged {} change(s) made on another device.",
            r.entries_changed
        );
    }
    Ok(r)
}

pub fn stdout_is_terminal() -> bool {
    std::io::stdout().is_terminal()
}
