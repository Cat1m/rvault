//! Plaintext data model stored (as JSON) inside the encrypted body (DESIGN.md §5).

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::clock::next_modified;
use crate::secret::Secret;
use crate::{Error, Result};

pub const SCHEMA_VERSION: u32 = 1;
pub const MAX_PASSWORD_HISTORY: usize = 20;

/// Unknown JSON fields, kept verbatim so an older app never deletes a newer app's data.
pub type Extra = serde_json::Map<String, serde_json::Value>;

/// Short random per-device id; breaks ties between edits made in the same millisecond.
#[derive(Debug, Clone, Default, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(transparent)]
pub struct DeviceId(pub String);

impl DeviceId {
    /// 8 random bytes as hex. Generated once per device and stored in local config.
    pub fn generate() -> Self {
        let b: [u8; 8] = crate::crypto::random_bytes();
        Self(data_encoding::HEXLOWER.encode(&b))
    }
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum EntryKind {
    #[default]
    Login,
    SecureNote,
    Card,
    Identity,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "UPPERCASE")]
pub enum TotpAlgorithm {
    #[default]
    Sha1,
    Sha256,
    Sha512,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct TotpConfig {
    /// Base32 (RFC 4648, no padding required) shared secret.
    pub secret: Secret,
    #[serde(default = "default_digits")]
    pub digits: u32,
    #[serde(default = "default_period")]
    pub period: u64,
    #[serde(default)]
    pub algorithm: TotpAlgorithm,
}

fn default_digits() -> u32 {
    6
}
fn default_period() -> u64 {
    30
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CustomField {
    pub name: String,
    pub value: Secret,
    #[serde(default)]
    pub hidden: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PasswordHistoryItem {
    pub password: Secret,
    pub replaced_at: i64,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Entry {
    pub id: Uuid,
    #[serde(default)]
    pub kind: EntryKind,
    pub title: String,
    #[serde(default)]
    pub username: Option<String>,
    #[serde(default)]
    pub password: Option<Secret>,
    #[serde(default)]
    pub urls: Vec<String>,
    #[serde(default)]
    pub notes: Option<Secret>,
    #[serde(default)]
    pub totp: Option<TotpConfig>,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub favorite: bool,
    #[serde(default)]
    pub custom_fields: Vec<CustomField>,
    /// Newest first, at most [`MAX_PASSWORD_HISTORY`], never contains the current password
    /// and never the same password twice. See [`Entry::normalize_history`].
    #[serde(default)]
    pub password_history: Vec<PasswordHistoryItem>,
    pub created_at: i64,
    pub modified_at: i64,
    pub modified_by: DeviceId,
    #[serde(flatten)]
    pub extra: Extra,
}

impl Entry {
    /// Puts the history in canonical form: one item per password (latest `replaced_at` wins),
    /// current password removed, newest first, capped at [`MAX_PASSWORD_HISTORY`].
    pub fn normalize_history(&mut self) {
        let items = std::mem::take(&mut self.password_history);
        self.password_history =
            normalized_history(items, self.password.as_ref(), MAX_PASSWORD_HISTORY);
    }
}

/// See [`Entry::normalize_history`]. `merge` passes `usize::MAX`: truncating inside merge would
/// make the result depend on merge order, so the cap is applied later by [`Vault::compact`].
pub(crate) fn normalized_history(
    items: impl IntoIterator<Item = PasswordHistoryItem>,
    current: Option<&Secret>,
    cap: usize,
) -> Vec<PasswordHistoryItem> {
    let mut latest: BTreeMap<Secret, i64> = BTreeMap::new();
    for it in items {
        let slot = latest.entry(it.password).or_insert(it.replaced_at);
        *slot = (*slot).max(it.replaced_at);
    }
    if let Some(cur) = current {
        latest.remove(cur);
    }
    let mut v: Vec<_> = latest
        .into_iter()
        .map(|(password, replaced_at)| PasswordHistoryItem {
            password,
            replaced_at,
        })
        .collect();
    // Newest first; ties broken by password so the order is total and deterministic.
    v.sort_by(|a, b| {
        b.replaced_at
            .cmp(&a.replaced_at)
            .then_with(|| a.password.cmp(&b.password))
    });
    v.truncate(cap);
    v
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Tombstone {
    pub id: Uuid,
    pub deleted_at: i64,
    pub deleted_by: DeviceId,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct VaultSettings {
    #[serde(default = "default_retention")]
    pub tombstone_retention_days: u32,
    #[serde(default)]
    pub settings_modified_at: i64,
    #[serde(flatten)]
    pub extra: Extra,
}

fn default_retention() -> u32 {
    365
}

impl Default for VaultSettings {
    fn default() -> Self {
        Self {
            tombstone_retention_days: default_retention(),
            settings_modified_at: 0,
            extra: Extra::new(),
        }
    }
}

/// The whole decrypted vault. Invariant: an id is in `entries` or in `tombstones`, never both.
#[derive(Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Vault {
    pub schema_version: u32,
    pub vault_id: Uuid,
    #[serde(default)]
    pub entries: BTreeMap<Uuid, Entry>,
    #[serde(default)]
    pub tombstones: BTreeMap<Uuid, Tombstone>,
    #[serde(default)]
    pub settings: VaultSettings,
    #[serde(flatten)]
    pub extra: Extra,
}

impl std::fmt::Debug for Vault {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("Vault")
            .field("vault_id", &self.vault_id)
            .field("entries", &self.entries.len())
            .field("tombstones", &self.tombstones.len())
            .finish_non_exhaustive()
    }
}

/// Fields for a new entry. Timestamps and ids are filled in by [`Vault::add`].
#[derive(Debug, Clone, Default)]
pub struct EntryDraft {
    pub kind: EntryKind,
    pub title: String,
    pub username: Option<String>,
    pub password: Option<Secret>,
    pub urls: Vec<String>,
    pub notes: Option<Secret>,
    pub totp: Option<TotpConfig>,
    pub tags: Vec<String>,
    pub favorite: bool,
    pub custom_fields: Vec<CustomField>,
}

/// Partial update: `None` leaves a field unchanged; `Some(None)` clears an optional field.
#[derive(Debug, Clone, Default)]
pub struct EntryPatch {
    pub kind: Option<EntryKind>,
    pub title: Option<String>,
    pub username: Option<Option<String>>,
    pub password: Option<Option<Secret>>,
    pub urls: Option<Vec<String>>,
    pub notes: Option<Option<Secret>>,
    pub totp: Option<Option<TotpConfig>>,
    pub tags: Option<Vec<String>>,
    pub favorite: Option<bool>,
    pub custom_fields: Option<Vec<CustomField>>,
}

impl Vault {
    pub fn new() -> Self {
        Self {
            schema_version: SCHEMA_VERSION,
            vault_id: Uuid::new_v4(),
            entries: BTreeMap::new(),
            tombstones: BTreeMap::new(),
            settings: VaultSettings::default(),
            extra: Extra::new(),
        }
    }

    pub fn add(&mut self, d: EntryDraft, device: &DeviceId, now: i64) -> Uuid {
        let id = Uuid::new_v4();
        let entry = Entry {
            id,
            kind: d.kind,
            title: d.title,
            username: d.username,
            password: d.password,
            urls: d.urls,
            notes: d.notes,
            totp: d.totp,
            tags: d.tags,
            favorite: d.favorite,
            custom_fields: d.custom_fields,
            password_history: Vec::new(),
            created_at: now,
            modified_at: now,
            modified_by: device.clone(),
            extra: Extra::new(),
        };
        self.entries.insert(id, entry);
        id
    }

    /// Applies a patch. A changed password moves the old one into the history.
    pub fn update(&mut self, id: Uuid, p: EntryPatch, device: &DeviceId, now: i64) -> Result<bool> {
        let current = self.entries.get_mut(&id).ok_or(Error::EntryNotFound)?;
        let mut e = current.clone();
        let modified_at = next_modified(e.modified_at, now);
        if let Some(new_pw) = p.password
            && new_pw != e.password
        {
            if let Some(old) = e.password.take() {
                e.password_history.push(PasswordHistoryItem {
                    password: old,
                    replaced_at: modified_at,
                });
            }
            e.password = new_pw;
        }
        if let Some(v) = p.kind {
            e.kind = v;
        }
        if let Some(v) = p.title {
            e.title = v;
        }
        if let Some(v) = p.username {
            e.username = v;
        }
        if let Some(v) = p.urls {
            e.urls = v;
        }
        if let Some(v) = p.notes {
            e.notes = v;
        }
        if let Some(v) = p.totp {
            e.totp = v;
        }
        if let Some(v) = p.tags {
            e.tags = v;
        }
        if let Some(v) = p.favorite {
            e.favorite = v;
        }
        if let Some(v) = p.custom_fields {
            e.custom_fields = v;
        }
        if e == *current {
            return Ok(false);
        }
        e.modified_at = modified_at;
        e.modified_by = device.clone();
        e.normalize_history();
        *current = e;
        Ok(true)
    }

    /// Removes the entry and records a tombstone so the deletion propagates through merge.
    pub fn delete(&mut self, id: Uuid, device: &DeviceId, now: i64) -> Result<()> {
        let e = self.entries.remove(&id).ok_or(Error::EntryNotFound)?;
        let deleted_at = next_modified(e.modified_at, now);
        self.tombstones.insert(
            id,
            Tombstone {
                id,
                deleted_at,
                deleted_by: device.clone(),
            },
        );
        Ok(())
    }

    /// Housekeeping run before every save: expires old tombstones and caps password histories.
    /// Kept out of `merge` because both steps would make merge order-dependent.
    pub fn compact(&mut self, now: i64) {
        self.prune_tombstones(now);
        for e in self.entries.values_mut() {
            e.password_history.truncate(MAX_PASSWORD_HISTORY);
        }
    }

    /// Drops tombstones older than the retention period. Returns how many were removed.
    pub fn prune_tombstones(&mut self, now: i64) -> usize {
        let keep_ms = i64::from(self.settings.tombstone_retention_days) * 86_400_000;
        let before = self.tombstones.len();
        self.tombstones
            .retain(|_, t| now.saturating_sub(t.deleted_at) <= keep_ms);
        before - self.tombstones.len()
    }
}

impl Default for Vault {
    fn default() -> Self {
        Self::new()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn dev(s: &str) -> DeviceId {
        DeviceId(s.into())
    }

    fn login(title: &str, pw: &str) -> EntryDraft {
        EntryDraft {
            title: title.into(),
            password: Some(pw.into()),
            ..Default::default()
        }
    }

    #[test]
    fn debug_of_entry_and_vault_never_shows_secrets() {
        let mut v = Vault::new();
        let id = v.add(
            EntryDraft {
                notes: Some("my-note-xyz".into()),
                ..login("Bank", "pw-abc-123")
            },
            &dev("d"),
            1,
        );
        let dbg = format!("{:?} {:?}", v, v.entries[&id]);
        assert!(
            !dbg.contains("pw-abc-123") && !dbg.contains("my-note-xyz"),
            "{dbg}"
        );
    }

    #[test]
    fn unknown_fields_survive_a_roundtrip() {
        let json = serde_json::json!({
            "schema_version": 1,
            "vault_id": Uuid::new_v4(),
            "future_vault_field": {"a": 1},
            "settings": {"tombstone_retention_days": 30, "settings_modified_at": 0, "future_setting": true},
            "entries": {
                "6f9619ff-8b86-d011-b42d-00c04fc964ff": {
                    "id": "6f9619ff-8b86-d011-b42d-00c04fc964ff",
                    "title": "t", "created_at": 1, "modified_at": 1, "modified_by": "d",
                    "passkey": {"rp": "example.com"}
                }
            }
        });
        let v: Vault = serde_json::from_value(json.clone()).unwrap();
        let back = serde_json::to_value(&v).unwrap();
        assert_eq!(back["future_vault_field"], json["future_vault_field"]);
        assert_eq!(back["settings"]["future_setting"], true);
        let e = &back["entries"]["6f9619ff-8b86-d011-b42d-00c04fc964ff"];
        assert_eq!(e["passkey"]["rp"], "example.com");
    }

    #[test]
    fn changing_password_moves_old_one_to_history() {
        let mut v = Vault::new();
        let id = v.add(login("Mail", "old"), &dev("d"), 10);
        let patch = EntryPatch {
            password: Some(Some("new".into())),
            ..Default::default()
        };
        v.update(id, patch, &dev("d"), 20).unwrap();
        let e = &v.entries[&id];
        assert_eq!(e.password.as_ref().unwrap().expose(), "new");
        assert_eq!(e.password_history.len(), 1);
        assert_eq!(e.password_history[0].password.expose(), "old");
        assert_eq!(e.password_history[0].replaced_at, 20);
    }

    #[test]
    fn reusing_an_old_password_removes_it_from_history() {
        let mut v = Vault::new();
        let id = v.add(login("Mail", "A"), &dev("d"), 10);
        for (pw, t) in [("B", 20), ("A", 30)] {
            let patch = EntryPatch {
                password: Some(Some(pw.into())),
                ..Default::default()
            };
            v.update(id, patch, &dev("d"), t).unwrap();
        }
        let hist: Vec<_> = v.entries[&id]
            .password_history
            .iter()
            .map(|h| h.password.expose())
            .collect();
        assert_eq!(hist, ["B"]);
    }

    #[test]
    fn history_is_capped_at_20_newest_first() {
        let mut v = Vault::new();
        let id = v.add(login("Mail", "p0"), &dev("d"), 0);
        for i in 1..=30 {
            let patch = EntryPatch {
                password: Some(Some(format!("p{i}").as_str().into())),
                ..Default::default()
            };
            v.update(id, patch, &dev("d"), i).unwrap();
        }
        let h = &v.entries[&id].password_history;
        assert_eq!(h.len(), MAX_PASSWORD_HISTORY);
        assert_eq!(h[0].password.expose(), "p29");
        assert!(h.windows(2).all(|w| w[0].replaced_at > w[1].replaced_at));
    }

    /// A no-op edit must not win a later merge against a real edit made elsewhere.
    #[test]
    fn update_without_a_real_change_leaves_the_entry_untouched() {
        let mut v = Vault::new();
        let id = v.add(login("Mail", "a"), &dev("d"), 10);
        let history: Vec<_> = (0..25)
            .map(|i| PasswordHistoryItem {
                password: format!("old{i}").as_str().into(),
                replaced_at: i,
            })
            .collect();
        v.entries.get_mut(&id).unwrap().password_history = history;
        let before = v.entries[&id].clone();
        let same = EntryPatch {
            title: Some("Mail".into()),
            password: Some(Some("a".into())),
            username: Some(None),
            ..Default::default()
        };
        assert!(!v.update(id, same, &dev("other"), 99).unwrap());
        assert_eq!(v.entries[&id], before);
        let real = EntryPatch {
            title: Some("New".into()),
            ..Default::default()
        };
        assert!(v.update(id, real, &dev("d"), 99).unwrap());
    }

    #[test]
    fn edit_with_clock_behind_still_advances_modified_at() {
        let mut v = Vault::new();
        let id = v.add(login("Mail", "a"), &dev("d"), 1_000);
        v.update(
            id,
            EntryPatch {
                title: Some("x".into()),
                ..Default::default()
            },
            &dev("d"),
            5,
        )
        .unwrap();
        assert_eq!(v.entries[&id].modified_at, 1_001);
    }

    #[test]
    fn delete_creates_tombstone_and_prune_respects_retention() {
        let mut v = Vault::new();
        let id = v.add(login("Mail", "a"), &dev("d"), 1_000);
        v.delete(id, &dev("d"), 2_000).unwrap();
        assert!(v.entries.is_empty());
        assert_eq!(v.tombstones[&id].deleted_at, 2_000);
        assert_eq!(v.prune_tombstones(2_000 + 365 * 86_400_000), 0);
        assert_eq!(v.prune_tombstones(2_001 + 365 * 86_400_000), 1);
        assert!(matches!(
            v.delete(id, &dev("d"), 3_000),
            Err(Error::EntryNotFound)
        ));
    }
}
