//! `UnlockedVault`: an open vault file plus its key, with the save protocol of DESIGN.md §6.4.

use std::fs::{self, OpenOptions};
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use sha2::{Digest, Sha256};
use uuid::Uuid;
use zeroize::Zeroizing;

use crate::atomic::write_atomic;
use crate::backup::{self, BackupPolicy};
use crate::clock::now_ms;
use crate::crypto::{self, VaultKey};
use crate::header::{Header, KdfParams};
use crate::model::{DeviceId, Entry, EntryDraft, EntryPatch, Vault};
use crate::search::{self, EntrySummary, Filter};
use crate::{Error, Result, Secret, merge};

/// How to unlock a vault file.
#[derive(Debug, Clone, Copy)]
pub enum Credential<'a> {
    Password(&'a Secret),
    Key(&'a VaultKey),
}

/// Local, per-device settings that are not stored in the vault.
#[derive(Debug, Clone)]
pub struct Options {
    /// Root for backups; `None` = [`backup::default_root`]. Must be outside the sync folder.
    pub backup_root: Option<PathBuf>,
    pub backup_policy: BackupPolicy,
    /// File name patterns of sync-conflict copies. `{stem}` is the vault file stem, `*` any text.
    pub conflict_patterns: Vec<String>,
    /// How long `save` waits for another process holding the file lock.
    pub lock_timeout: Duration,
    /// Root for this device's mirror copies; `None` = default local data dir. Must be outside the
    /// sync folder and private to this device.
    pub mirror_root: Option<PathBuf>,
}

/// Dropbox / Google Drive / iCloud ("vault (…).rvault", "vault 2.rvault"),
/// Syncthing ("vault.sync-conflict-….rvault"), OneDrive ("vault-DESKTOP-ABC.rvault").
pub const DEFAULT_CONFLICT_PATTERNS: [&str; 3] = [
    "{stem} *.rvault",
    "{stem}.sync-conflict-*.rvault",
    "{stem}-*.rvault",
];

impl Default for Options {
    fn default() -> Self {
        Self {
            backup_root: None,
            backup_policy: BackupPolicy::default(),
            conflict_patterns: DEFAULT_CONFLICT_PATTERNS
                .iter()
                .map(|s| (*s).to_owned())
                .collect(),
            lock_timeout: Duration::from_secs(2),
            mirror_root: None,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct SaveReport {
    /// The file had been changed by another device since we last read it and was merged in.
    pub merged_from_disk: bool,
    /// Number of entries/tombstones that the merge from disk changed in our copy.
    pub entries_changed: usize,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct MergeReport {
    pub entries_changed: usize,
}

pub struct UnlockedVault {
    path: PathBuf,
    vault: Vault,
    vk: VaultKey,
    header: Header,
    /// SHA-256 of the file as we last read or wrote it.
    known_hash: Option<[u8; 32]>,
    /// This device changed the password/KDF and has not saved yet: keep our header on merge.
    header_dirty: bool,
    device: DeviceId,
    opts: Options,
    /// SHA-256 of this device's mirror copy as last merged or written.
    mirror_hash: Option<[u8; 32]>,
    /// Entries/tombstones the mirror restored when the vault was opened.
    healed_from_mirror: usize,
    /// Why the mirror could not be read or written, if it could not. Never blocks opening or saving.
    mirror_problem: Option<String>,
}

impl std::fmt::Debug for UnlockedVault {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("UnlockedVault")
            .field("path", &self.path)
            .field("vault", &self.vault)
            .finish_non_exhaustive()
    }
}

fn sha256(b: &[u8]) -> [u8; 32] {
    Sha256::digest(b).into()
}

fn decode_vault(plaintext: &[u8]) -> Result<Vault> {
    Ok(serde_json::from_slice(plaintext)?)
}

impl UnlockedVault {
    /// Creates a new vault file. Fails if `path` already exists.
    pub fn create(
        path: &Path,
        password: &Secret,
        kdf: KdfParams,
        device: DeviceId,
        opts: Options,
    ) -> Result<Self> {
        if path.exists() {
            return Err(Error::InvalidInput(format!(
                "{} already exists",
                path.display()
            )));
        }
        let vk = VaultKey::generate();
        let header = crypto::new_header(password.expose().as_bytes(), kdf, &vk)?;
        let mut v = Self {
            path: path.to_path_buf(),
            vault: Vault::new(),
            vk,
            header,
            known_hash: None,
            header_dirty: false,
            device,
            opts,
            mirror_hash: None,
            healed_from_mirror: 0,
            mirror_problem: None,
        };
        v.save()?;
        Ok(v)
    }

    pub fn open(
        path: &Path,
        cred: Credential<'_>,
        device: DeviceId,
        opts: Options,
    ) -> Result<Self> {
        let bytes = fs::read(path)?;
        let (header, vk, plaintext) = match cred {
            Credential::Password(pw) => crypto::open_with_password(&bytes, pw.expose().as_bytes())?,
            Credential::Key(k) => {
                let (h, pt) = crypto::open_with_key(&bytes, k)?;
                (h, k.clone(), pt)
            }
        };
        let mut v = Self {
            path: path.to_path_buf(),
            vault: decode_vault(&plaintext)?,
            vk,
            header,
            known_hash: Some(sha256(&bytes)),
            header_dirty: false,
            device,
            opts,
            mirror_hash: None,
            healed_from_mirror: 0,
            mirror_problem: None,
        };
        v.healed_from_mirror = v.merge_mirror();
        Ok(v)
    }

    /// How many entries this device's mirror restored on open: changes this device wrote that
    /// the shared file had lost (e.g. overwritten from a stale copy). Save to write them back.
    pub fn healed_from_mirror(&self) -> usize {
        self.healed_from_mirror
    }

    /// Set when the mirror could not be read or written; the vault itself is unaffected.
    pub fn mirror_problem(&self) -> Option<&str> {
        self.mirror_problem.as_deref()
    }

    /// `<mirror_root>/<vault_id>.rvault`
    fn mirror_path(&self) -> Result<PathBuf> {
        let root = match &self.opts.mirror_root {
            Some(r) => r.clone(),
            None => backup::default_mirror_root().ok_or_else(|| {
                Error::InvalidInput("no local data directory for the mirror".into())
            })?,
        };
        Ok(root.join(format!("{}.rvault", self.vault.vault_id)))
    }

    /// Merges this device's last written copy into memory. The mirror's header is never adopted:
    /// it may predate a password change made on another device. Problems are recorded, not raised.
    fn merge_mirror(&mut self) -> usize {
        let bytes = match self.mirror_path().and_then(|p| Ok(fs::read(p)?)) {
            Ok(b) => b,
            Err(Error::Io(e)) if e.kind() == std::io::ErrorKind::NotFound => return 0,
            Err(e) => {
                self.mirror_problem = Some(format!("cannot read the local mirror: {e}"));
                return 0;
            }
        };
        let hash = sha256(&bytes);
        if Some(hash) == self.mirror_hash {
            return 0;
        }
        let merged = crypto::open_with_key(&bytes, &self.vk)
            .and_then(|(_, pt)| decode_vault(&pt))
            .and_then(|other| self.merge_vault(&other));
        match merged {
            Ok(n) => {
                self.mirror_hash = Some(hash);
                n
            }
            Err(e) => {
                self.mirror_problem = Some(format!("local mirror ignored: {e}"));
                0
            }
        }
    }

    /// Records `bytes` as this device's last written copy.
    fn write_mirror(&mut self, bytes: &[u8]) {
        let written = self.mirror_path().and_then(|p| {
            if let Some(dir) = p.parent() {
                fs::create_dir_all(dir)?;
            }
            write_atomic(&p, bytes, |_| Ok(()))
        });
        match written {
            Ok(()) => self.mirror_hash = Some(sha256(bytes)),
            Err(e) => self.mirror_problem = Some(format!("cannot update the local mirror: {e}")),
        }
    }

    /// The vault key, for storing in the OS keychain behind biometrics.
    pub fn vault_key(&self) -> &VaultKey {
        &self.vk
    }

    pub fn path(&self) -> &Path {
        &self.path
    }

    /// Argon2id parameters of the current header.
    pub fn kdf_params(&self) -> KdfParams {
        self.header.kdf
    }

    pub fn vault(&self) -> &Vault {
        &self.vault
    }

    pub fn list(&self, filter: &Filter) -> Vec<EntrySummary> {
        search::list(&self.vault, filter)
    }

    pub fn get(&self, id: Uuid) -> Option<&Entry> {
        self.vault.entries.get(&id)
    }

    pub fn add(&mut self, draft: EntryDraft) -> Uuid {
        self.vault.add(draft, &self.device, now_ms())
    }

    pub fn update(&mut self, id: Uuid, patch: EntryPatch) -> Result<bool> {
        self.vault.update(id, patch, &self.device, now_ms())
    }

    pub fn delete(&mut self, id: Uuid) -> Result<()> {
        self.vault.delete(id, &self.device, now_ms())
    }

    fn lock_path(&self) -> PathBuf {
        let mut name = self.path.file_name().unwrap_or_default().to_os_string();
        name.push(".lock");
        self.path.with_file_name(name)
    }

    /// Saves following DESIGN.md §6.4: lock, merge in changes another device made on disk,
    /// compact, back up the old file, write atomically with verification.
    pub fn save(&mut self) -> Result<SaveReport> {
        let lock_file = OpenOptions::new()
            .create(true)
            .truncate(false)
            .write(true)
            .open(self.lock_path())?;
        let mut lock = fd_lock::RwLock::new(lock_file);
        let deadline = Instant::now() + self.opts.lock_timeout;
        let _guard = loop {
            match lock.try_write() {
                Ok(g) => break g,
                Err(e)
                    if e.kind() == std::io::ErrorKind::WouldBlock && Instant::now() < deadline =>
                {
                    std::thread::sleep(Duration::from_millis(50));
                }
                Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => return Err(Error::Locked),
                Err(e) => return Err(e.into()),
            }
        };

        let on_disk = match fs::read(&self.path) {
            Ok(b) => Some(b),
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => None,
            Err(e) => return Err(e.into()),
        };
        let mut report = SaveReport {
            merged_from_disk: false,
            entries_changed: 0,
        };
        if let Some(disk) = &on_disk
            && Some(sha256(disk)) != self.known_hash
        {
            report.entries_changed = self.merge_bytes(disk)?;
            report.merged_from_disk = true;
        }
        // Another process on this device may have saved since we opened.
        report.entries_changed += self.merge_mirror();

        let now = now_ms();
        self.vault.compact(now);
        if let Some(disk) = &on_disk {
            backup::store(&self.backup_dir()?, disk, now, self.opts.backup_policy)?;
        }

        let json = Zeroizing::new(serde_json::to_vec(&self.vault)?);
        let mut header = self.header.clone();
        let file = crypto::seal(&mut header, &self.vk, &json)?;
        let vk = &self.vk;
        write_atomic(&self.path, &file, |back| {
            let (_, pt) = crypto::open_with_key(back, vk)?;
            if pt[..] == json[..] {
                Ok(())
            } else {
                Err(Error::WrongPasswordOrCorrupted)
            }
        })?;
        self.header = header;
        self.header_dirty = false;
        self.known_hash = Some(sha256(&file));
        self.write_mirror(&file);
        Ok(report)
    }

    /// Merges a file of the same vault (encrypted with our key) into memory. Adopts its header
    /// unless we changed the password ourselves, so a password change made on another device
    /// is not reverted by our next save.
    fn merge_bytes(&mut self, bytes: &[u8]) -> Result<usize> {
        let (disk_header, plaintext) = crypto::open_with_key(bytes, &self.vk)?;
        let other = decode_vault(&plaintext)?;
        let changed = self.merge_vault(&other)?;
        if !self.header_dirty {
            self.header = disk_header;
        }
        Ok(changed)
    }

    fn merge_vault(&mut self, other: &Vault) -> Result<usize> {
        let merged = merge(&self.vault, other)?;
        let changed = count_changes(&self.vault, &merged);
        self.vault = merged;
        Ok(changed)
    }

    /// Merges a copy of this vault received as bytes (e.g. read from a cloud provider's URI).
    /// Like a merge from disk in [`save`](Self::save): adopts the remote header unless this device
    /// changed the password itself, so a password change made elsewhere stays in force.
    pub fn pull(&mut self, remote: &[u8]) -> Result<MergeReport> {
        let entries_changed = self.merge_bytes(remote)?;
        Ok(MergeReport { entries_changed })
    }

    /// Bytes of the vault file as last saved, to upload to a remote copy.
    /// Fails if the local file changed since this handle last read or wrote it.
    pub fn file_bytes(&self) -> Result<Vec<u8>> {
        let bytes = fs::read(&self.path)?;
        if Some(sha256(&bytes)) != self.known_hash {
            return Err(Error::InvalidInput(
                "the local vault file changed since it was last saved; save first".into(),
            ));
        }
        Ok(bytes)
    }

    /// Checks that bytes read back after an upload are exactly what was saved.
    /// Byte equality is required: a provider that ignored truncation leaves old bytes at the end.
    pub fn verify_upload(&self, uploaded: &[u8]) -> Result<()> {
        if uploaded == self.file_bytes()? {
            return Ok(());
        }
        // Surface the most specific reason (truncated, trailing bytes, wrong key) when there is one.
        crypto::open_with_key(uploaded, &self.vk)?;
        Err(Error::InvalidFormat(
            "the uploaded copy differs from the saved vault".into(),
        ))
    }

    /// Picks up changes another device wrote, without writing anything.
    pub fn reload(&mut self) -> Result<()> {
        let bytes = fs::read(&self.path)?;
        let hash = sha256(&bytes);
        if Some(hash) != self.known_hash {
            self.merge_bytes(&bytes)?;
            self.known_hash = Some(hash);
        }
        Ok(())
    }

    /// Merges another copy of this vault (e.g. a sync-conflict file) into memory.
    /// The other file is not modified or deleted. Call [`save`](Self::save) to persist.
    pub fn merge_file(&mut self, other: &Path, cred: Credential<'_>) -> Result<MergeReport> {
        let bytes = fs::read(other)?;
        let plaintext = match cred {
            Credential::Password(pw) => {
                crypto::open_with_password(&bytes, pw.expose().as_bytes())?.2
            }
            Credential::Key(k) => crypto::open_with_key(&bytes, k)?.1,
        };
        let changed = self.merge_vault(&decode_vault(&plaintext)?)?;
        Ok(MergeReport {
            entries_changed: changed,
        })
    }

    /// Merges a copy of this vault received as bytes, whatever password it was made under:
    /// only the contents are taken, never its header, so our password is never changed by it.
    pub fn merge_copy(&mut self, bytes: &[u8]) -> Result<MergeReport> {
        let (_, plaintext) = crypto::open_with_key(bytes, &self.vk)?;
        let entries_changed = self.merge_vault(&decode_vault(&plaintext)?)?;
        Ok(MergeReport { entries_changed })
    }

    /// Files next to the vault that look like sync-conflict copies of it and decrypt with our key
    /// to the same `vault_id`.
    pub fn find_conflict_copies(&self) -> Result<Vec<PathBuf>> {
        let dir = match self.path.parent() {
            Some(d) if !d.as_os_str().is_empty() => d.to_path_buf(),
            _ => PathBuf::from("."),
        };
        let stem = self
            .path
            .file_stem()
            .unwrap_or_default()
            .to_string_lossy()
            .into_owned();
        let own = self.path.file_name().unwrap_or_default().to_os_string();
        let patterns: Vec<String> = self
            .opts
            .conflict_patterns
            .iter()
            .map(|p| p.replace("{stem}", &stem).to_lowercase())
            .collect();
        let mut out = Vec::new();
        for entry in fs::read_dir(dir)? {
            let entry = entry?;
            let name = entry.file_name();
            if name == own || !entry.file_type()?.is_file() {
                continue;
            }
            let lower = name.to_string_lossy().to_lowercase();
            if !patterns.iter().any(|p| glob_match(p, &lower)) {
                continue;
            }
            let Ok(bytes) = fs::read(entry.path()) else {
                continue;
            };
            let same_vault = crypto::open_with_key(&bytes, &self.vk)
                .ok()
                .and_then(|(_, pt)| decode_vault(&pt).ok())
                .is_some_and(|v| v.vault_id == self.vault.vault_id);
            if same_vault {
                out.push(entry.path());
            }
        }
        out.sort();
        Ok(out)
    }

    /// Rewraps the vault key under a new password (and optionally new KDF params), then saves.
    /// The body key does not change, so other devices holding the key keep working.
    pub fn change_password(&mut self, new: &Secret, kdf: Option<KdfParams>) -> Result<SaveReport> {
        let kdf = kdf.unwrap_or(self.header.kdf);
        self.header = crypto::new_header(new.expose().as_bytes(), kdf, &self.vk)?;
        self.header_dirty = true;
        self.save()
    }

    /// Whether `password` unlocks the header held in memory (so it follows `pull` and `change_password`).
    pub fn check_password(&self, password: &Secret) -> Result<bool> {
        match crypto::unwrap_vk(&self.header, password.expose().as_bytes()) {
            Ok(_) => Ok(true),
            Err(Error::WrongPasswordOrCorrupted) => Ok(false),
            Err(e) => Err(e),
        }
    }

    pub fn backup_dir(&self) -> Result<PathBuf> {
        let root = match &self.opts.backup_root {
            Some(r) => r.clone(),
            None => backup::default_root()
                .ok_or_else(|| Error::InvalidInput("no home directory for backups".into()))?,
        };
        Ok(backup::vault_dir(&root, self.vault.vault_id))
    }

    /// Replaces the vault file with a backup (after backing up the current file).
    /// The backup must belong to this vault. Other devices' newer edits will merge back in on
    /// their next save: restoring is not a way to make other devices forget data.
    pub fn restore_backup(&mut self, backup_file: &Path) -> Result<()> {
        let bytes = fs::read(backup_file)?;
        let (header, plaintext) = crypto::open_with_key(&bytes, &self.vk)?;
        let restored = decode_vault(&plaintext)?;
        if restored.vault_id != self.vault.vault_id {
            return Err(Error::VaultMismatch);
        }
        if let Ok(current) = fs::read(&self.path) {
            backup::store(
                &self.backup_dir()?,
                &current,
                now_ms(),
                self.opts.backup_policy,
            )?;
        }
        let vk = &self.vk;
        write_atomic(&self.path, &bytes, |back| {
            crypto::open_with_key(back, vk).map(|_| ())
        })?;
        self.vault = restored;
        self.header = header;
        self.header_dirty = false;
        self.known_hash = Some(sha256(&bytes));
        // Otherwise the next open would merge the newer mirror back and undo the restore.
        self.write_mirror(&bytes);
        Ok(())
    }
}

fn count_changes(before: &Vault, after: &Vault) -> usize {
    let ids: std::collections::BTreeSet<_> = [before, after]
        .iter()
        .flat_map(|v| v.entries.keys().chain(v.tombstones.keys()))
        .copied()
        .collect();
    ids.into_iter()
        .filter(|id| {
            before.entries.get(id) != after.entries.get(id)
                || before.tombstones.get(id) != after.tombstones.get(id)
        })
        .count()
}

/// Minimal glob: `*` matches any run of characters (including none); everything else literal.
fn glob_match(pattern: &str, text: &str) -> bool {
    let (p, t): (Vec<char>, Vec<char>) = (pattern.chars().collect(), text.chars().collect());
    let (mut pi, mut ti, mut star, mut mark) = (0, 0, None, 0);
    while ti < t.len() {
        if pi < p.len() && p[pi] != '*' && p[pi] == t[ti] {
            pi += 1;
            ti += 1;
        } else if pi < p.len() && p[pi] == '*' {
            star = Some(pi);
            mark = ti;
            pi += 1;
        } else if let Some(s) = star {
            pi = s + 1;
            mark += 1;
            ti = mark;
        } else {
            return false;
        }
    }
    p[pi..].iter().all(|c| *c == '*')
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::atomic::{FAIL_AT, Step};

    #[test]
    fn glob_matches_real_sync_conflict_names() {
        let pats: Vec<String> = DEFAULT_CONFLICT_PATTERNS
            .iter()
            .map(|p| p.replace("{stem}", "vault"))
            .collect();
        for name in [
            "vault (alice's conflicted copy 2026-12-04).rvault",
            "vault (1).rvault",
            "vault 2.rvault",
            "vault.sync-conflict-20261204-120000-abcdefg.rvault",
            "vault-desktop-abc123.rvault",
        ] {
            assert!(pats.iter().any(|p| glob_match(p, name)), "{name}");
        }
        for name in [
            "vault.rvault",
            "myvault (1).rvault",
            "vault (1).txt",
            ".vault.rvault.tmp-1234",
        ] {
            assert!(!pats.iter().any(|p| glob_match(p, name)), "{name}");
        }
    }

    /// A failure while writing must leave the previous file readable and unchanged.
    #[test]
    fn failed_save_keeps_previous_file() {
        let dir = tempfile::tempdir().unwrap();
        let opts = Options {
            backup_root: Some(dir.path().join("bk")),
            mirror_root: Some(dir.path().join("mirror")),
            ..Default::default()
        };
        let path = dir.path().join("vault.rvault");
        let pw = Secret::new("pw");
        let mut v = UnlockedVault::create(
            &path,
            &pw,
            KdfParams::TEST,
            DeviceId("d".into()),
            opts.clone(),
        )
        .unwrap();
        v.add(EntryDraft {
            title: "kept".into(),
            ..Default::default()
        });
        v.save().unwrap();
        let before = fs::read(&path).unwrap();

        v.add(EntryDraft {
            title: "lost".into(),
            ..Default::default()
        });
        FAIL_AT.with(|f| f.set(Some(Step::Rename)));
        let r = v.save();
        FAIL_AT.with(|f| f.set(None));
        assert!(r.is_err());
        assert_eq!(fs::read(&path).unwrap(), before);
        let reopened =
            UnlockedVault::open(&path, Credential::Password(&pw), DeviceId("d".into()), opts)
                .unwrap();
        assert_eq!(reopened.vault().entries.len(), 1);
    }

    fn fresh(password: &str) -> (tempfile::TempDir, UnlockedVault) {
        let dir = tempfile::tempdir().unwrap();
        let opts = Options {
            backup_root: Some(dir.path().join("bk")),
            mirror_root: Some(dir.path().join("mirror")),
            ..Default::default()
        };
        let vault = UnlockedVault::create(
            &dir.path().join("vault.rvault"),
            &Secret::new(password),
            KdfParams::TEST,
            DeviceId("d".into()),
            opts,
        )
        .unwrap();
        (dir, vault)
    }

    #[test]
    fn check_password_accepts_current_and_rejects_other() {
        let (_dir, v) = fresh("right");
        assert!(v.check_password(&Secret::new("right")).unwrap());
        assert!(!v.check_password(&Secret::new("wrong")).unwrap());
        assert!(!v.check_password(&Secret::new("")).unwrap());
    }

    #[test]
    fn check_password_follows_a_password_change() {
        let (_dir, mut v) = fresh("old");
        v.change_password(&Secret::new("new"), None).unwrap();
        assert!(!v.check_password(&Secret::new("old")).unwrap());
        assert!(v.check_password(&Secret::new("new")).unwrap());
    }
}
