//! Per-device settings in `<config_dir>/rvault/config.toml` (DESIGN.md §9.1).

use std::path::{Path, PathBuf};

use anyhow::{Context, Result, bail};
use serde::{Deserialize, Serialize};
use vault_core::DeviceId;
use vault_core::backup::BackupPolicy;
use vault_core::storage::DEFAULT_CONFLICT_PATTERNS;

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Config {
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub vault_path: Option<PathBuf>,
    pub device_id: String,
    #[serde(default = "default_clear_secs")]
    pub clipboard_clear_secs: u64,
    #[serde(default)]
    pub backup: BackupConfig,
    #[serde(default = "default_patterns")]
    pub conflict_patterns: Vec<String>,
    /// Keys written by newer versions are kept when we rewrite the file.
    #[serde(flatten)]
    pub extra: toml::Table,
}

#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct BackupConfig {
    #[serde(default = "default_keep_last")]
    pub keep_last: usize,
    #[serde(default = "default_daily_days")]
    pub daily_days: u32,
}

impl Default for BackupConfig {
    fn default() -> Self {
        let p = BackupPolicy::default();
        Self {
            keep_last: p.keep_last,
            daily_days: p.daily_days,
        }
    }
}

fn default_clear_secs() -> u64 {
    20
}
fn default_keep_last() -> usize {
    BackupPolicy::default().keep_last
}
fn default_daily_days() -> u32 {
    BackupPolicy::default().daily_days
}
fn default_patterns() -> Vec<String> {
    DEFAULT_CONFLICT_PATTERNS
        .iter()
        .map(|s| (*s).to_owned())
        .collect()
}

/// Where config and local data live. Overridable by env so tests never touch the real profile.
#[derive(Debug, Clone)]
pub struct Dirs {
    pub config_dir: PathBuf,
    pub data_dir: PathBuf,
}

impl Dirs {
    pub fn from_env() -> Result<Self> {
        let project = directories::ProjectDirs::from("", "", "rvault");
        let pick = |var: &str, fallback: Option<PathBuf>| -> Result<PathBuf> {
            match std::env::var_os(var) {
                Some(v) if !v.is_empty() => Ok(PathBuf::from(v)),
                _ => fallback.with_context(|| format!("cannot find a home directory; set {var}")),
            }
        };
        Ok(Self {
            config_dir: pick(
                "RVAULT_CONFIG_DIR",
                project.as_ref().map(|p| p.config_dir().to_path_buf()),
            )?,
            data_dir: pick(
                "RVAULT_DATA_DIR",
                project.as_ref().map(|p| p.data_local_dir().to_path_buf()),
            )?,
        })
    }

    pub fn config_file(&self) -> PathBuf {
        self.config_dir.join("config.toml")
    }

    pub fn backup_root(&self) -> PathBuf {
        self.data_dir.join("backups")
    }

    /// This device's last written copy of each vault (see `UnlockedVault::healed_from_mirror`).
    pub fn mirror_root(&self) -> PathBuf {
        self.data_dir.join("mirror")
    }
}

impl Config {
    /// Loads the config, creating it (with a fresh device id) on first run.
    pub fn load_or_create(dirs: &Dirs) -> Result<Self> {
        let path = dirs.config_file();
        match std::fs::read_to_string(&path) {
            Ok(text) => toml::from_str(&text)
                .with_context(|| format!("invalid config file {}", path.display())),
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
                let cfg = Self::new();
                cfg.save(dirs)?;
                Ok(cfg)
            }
            Err(e) => Err(e).with_context(|| format!("cannot read {}", path.display())),
        }
    }

    fn new() -> Self {
        Self {
            vault_path: None,
            device_id: DeviceId::generate().0,
            clipboard_clear_secs: default_clear_secs(),
            backup: BackupConfig::default(),
            conflict_patterns: default_patterns(),
            extra: toml::Table::new(),
        }
    }

    pub fn save(&self, dirs: &Dirs) -> Result<()> {
        std::fs::create_dir_all(&dirs.config_dir)?;
        let text = toml::to_string_pretty(self)?;
        vault_core::atomic::write_atomic(&dirs.config_file(), text.as_bytes(), |_| Ok(()))?;
        Ok(())
    }

    pub fn device(&self) -> DeviceId {
        DeviceId(self.device_id.clone())
    }

    pub fn backup_policy(&self) -> BackupPolicy {
        BackupPolicy {
            keep_last: self.backup.keep_last,
            daily_days: self.backup.daily_days,
        }
    }
}

/// `--vault` beats `RVAULT_PATH`, which beats `vault_path` in the config file.
pub fn resolve_vault_path(
    flag: Option<&Path>,
    env: Option<&Path>,
    config: Option<&Path>,
) -> Result<PathBuf> {
    match flag.or(env).or(config) {
        Some(p) => Ok(p.to_path_buf()),
        None => {
            bail!("no vault configured: run `rvault init --path <file>` or pass --vault <file>")
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn dirs(root: &Path) -> Dirs {
        Dirs {
            config_dir: root.join("cfg"),
            data_dir: root.join("data"),
        }
    }

    #[test]
    fn precedence_flag_then_env_then_config() {
        let (f, e, c) = (Path::new("flag"), Path::new("env"), Path::new("cfg"));
        assert_eq!(resolve_vault_path(Some(f), Some(e), Some(c)).unwrap(), f);
        assert_eq!(resolve_vault_path(None, Some(e), Some(c)).unwrap(), e);
        assert_eq!(resolve_vault_path(None, None, Some(c)).unwrap(), c);
        assert!(resolve_vault_path(None, None, None).is_err());
    }

    #[test]
    fn first_run_creates_config_and_device_id_is_stable() {
        let tmp = tempfile::tempdir().unwrap();
        let d = dirs(tmp.path());
        let first = Config::load_or_create(&d).unwrap();
        assert!(d.config_file().exists());
        assert_eq!(first.device_id.len(), 16);
        assert_eq!(
            Config::load_or_create(&d).unwrap().device_id,
            first.device_id
        );
    }

    #[test]
    fn unknown_keys_survive_a_rewrite() {
        let tmp = tempfile::tempdir().unwrap();
        let d = dirs(tmp.path());
        std::fs::create_dir_all(&d.config_dir).unwrap();
        std::fs::write(
            d.config_file(),
            "device_id = \"abc\"\nfuture_option = 7\n[future_table]\nx = true\n",
        )
        .unwrap();
        let mut cfg = Config::load_or_create(&d).unwrap();
        assert_eq!(cfg.clipboard_clear_secs, 20);
        cfg.vault_path = Some("v.rvault".into());
        cfg.save(&d).unwrap();
        let text = std::fs::read_to_string(d.config_file()).unwrap();
        assert!(
            text.contains("future_option = 7") && text.contains("[future_table]"),
            "{text}"
        );
    }
}
