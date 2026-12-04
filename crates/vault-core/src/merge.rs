//! Conflict-free merge of two copies of the same vault (DESIGN.md §6.2).
//!
//! Every id is a last-writer-wins register. Edits and deletions are ranked in one total order,
//! `(time, deletion-beats-edit, device, content bytes)`, and the maximum wins. Taking a maximum
//! over a total order is what makes `merge` commutative, associative and idempotent.

use std::cmp::Ordering;
use std::collections::BTreeSet;

use uuid::Uuid;

use crate::model::{
    Entry, Extra, PasswordHistoryItem, Tombstone, Vault, VaultSettings, normalized_history,
};
use crate::{Error, Result};

/// Merges two copies of the same vault. Pure: no clock, no I/O. Fails with `VaultMismatch`
/// if the copies belong to different vaults.
pub fn merge(a: &Vault, b: &Vault) -> Result<Vault> {
    if a.vault_id != b.vault_id {
        return Err(Error::VaultMismatch);
    }
    let mut out = Vault {
        schema_version: a.schema_version.max(b.schema_version),
        vault_id: a.vault_id,
        entries: Default::default(),
        tombstones: Default::default(),
        settings: merge_settings(&a.settings, &b.settings),
        extra: merge_extra(&a.extra, &b.extra),
    };
    let ids: BTreeSet<Uuid> = [a, b]
        .iter()
        .flat_map(|v| v.entries.keys().chain(v.tombstones.keys()))
        .copied()
        .collect();
    for id in ids {
        match merge_slot(slot(a, id), slot(b, id)) {
            Slot::Alive(e) => {
                out.entries.insert(id, e);
            }
            Slot::Dead(t) => {
                out.tombstones.insert(id, t);
            }
        }
    }
    Ok(out)
}

// Short-lived, one at a time; boxing the entry would only add an allocation.
#[allow(clippy::large_enum_variant)]
enum Slot {
    Alive(Entry),
    Dead(Tombstone),
}

fn slot(v: &Vault, id: Uuid) -> Option<Slot> {
    // Prefer the tombstone if a malformed vault has both; merge output never does.
    v.tombstones
        .get(&id)
        .map(|t| Slot::Dead(t.clone()))
        .or_else(|| v.entries.get(&id).map(|e| Slot::Alive(e.clone())))
}

fn merge_slot(a: Option<Slot>, b: Option<Slot>) -> Slot {
    match (a, b) {
        (Some(x), None) | (None, Some(x)) => x,
        (None, None) => unreachable!("id comes from one of the two vaults"),
        (Some(Slot::Alive(x)), Some(Slot::Alive(y))) => Slot::Alive(merge_entries(x, y)),
        (Some(Slot::Dead(x)), Some(Slot::Dead(y))) => {
            Slot::Dead(if tombstone_key(&x) >= tombstone_key(&y) {
                x
            } else {
                y
            })
        }
        (Some(Slot::Alive(e)), Some(Slot::Dead(t)))
        | (Some(Slot::Dead(t)), Some(Slot::Alive(e))) => {
            // A deletion at the same millisecond as an edit wins (spec: deleted_at >= modified_at).
            if t.deleted_at >= e.modified_at {
                Slot::Dead(t)
            } else {
                Slot::Alive(e)
            }
        }
    }
}

fn tombstone_key(t: &Tombstone) -> (i64, &str) {
    (t.deleted_at, t.modified_by_str())
}

impl Tombstone {
    fn modified_by_str(&self) -> &str {
        &self.deleted_by.0
    }
}

/// Orders two versions of the same entry: newer time, then device id, then the canonical JSON
/// bytes as a last resort so two different versions are never "equal".
fn entry_order(a: &Entry, b: &Entry) -> Ordering {
    (a.modified_at, &a.modified_by)
        .cmp(&(b.modified_at, &b.modified_by))
        .then_with(|| canonical(a).cmp(&canonical(b)))
}

fn canonical(e: &Entry) -> Vec<u8> {
    // History is excluded: it is merged separately and must not decide the winner.
    let mut e = e.clone();
    e.password_history.clear();
    serde_json::to_vec(&e).unwrap_or_default()
}

fn merge_entries(a: Entry, b: Entry) -> Entry {
    let (mut winner, loser) = if entry_order(&a, &b) == Ordering::Less {
        (b, a)
    } else {
        (a, b)
    };
    let mut items: Vec<PasswordHistoryItem> = Vec::new();
    items.append(&mut winner.password_history);
    items.extend(loser.password_history);
    if let Some(p) = loser.password {
        items.push(PasswordHistoryItem {
            password: p,
            replaced_at: loser.modified_at,
        });
    }
    winner.password_history = normalized_history(items, winner.password.as_ref(), usize::MAX);
    winner
}

fn merge_settings(a: &VaultSettings, b: &VaultSettings) -> VaultSettings {
    let key = |s: &VaultSettings| {
        (
            s.settings_modified_at,
            serde_json::to_vec(s).unwrap_or_default(),
        )
    };
    if key(a) >= key(b) {
        a.clone()
    } else {
        b.clone()
    }
}

/// Per-key union of unknown vault-level fields; on conflict the larger JSON text wins so the
/// choice is deterministic.
fn merge_extra(a: &Extra, b: &Extra) -> Extra {
    let mut out = a.clone();
    for (k, vb) in b {
        let keep_ours = out.get(k).is_some_and(|va| {
            let (sa, sb) = (va.to_string(), vb.to_string());
            sa >= sb
        });
        if !keep_ours {
            out.insert(k.clone(), vb.clone());
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::{DeviceId, EntryDraft, EntryPatch};

    fn dev(s: &str) -> DeviceId {
        DeviceId(s.into())
    }

    /// Two devices that started from the same vault with one entry `X` (password "base").
    fn base() -> (Vault, Uuid) {
        let mut v = Vault::new();
        let x = v.add(
            EntryDraft {
                title: "X".into(),
                password: Some("base".into()),
                ..Default::default()
            },
            &dev("laptop"),
            10,
        );
        (v, x)
    }

    #[test]
    fn delete_vs_later_edit_edit_wins() {
        let (mut laptop, x) = base();
        let mut phone = laptop.clone();
        laptop.delete(x, &dev("laptop"), 100).unwrap();
        phone
            .update(
                x,
                EntryPatch {
                    title: Some("edited".into()),
                    ..Default::default()
                },
                &dev("phone"),
                150,
            )
            .unwrap();
        let m = merge(&laptop, &phone).unwrap();
        assert_eq!(m.entries[&x].title, "edited");
        assert!(m.tombstones.is_empty());
    }

    #[test]
    fn edit_then_older_delete_loses() {
        let (mut laptop, x) = base();
        let mut phone = laptop.clone();
        phone
            .update(
                x,
                EntryPatch {
                    title: Some("edited".into()),
                    ..Default::default()
                },
                &dev("phone"),
                100,
            )
            .unwrap();
        laptop.delete(x, &dev("laptop"), 150).unwrap();
        let m = merge(&laptop, &phone).unwrap();
        assert!(m.entries.is_empty());
        assert_eq!(m.tombstones[&x].deleted_at, 150);
    }

    #[test]
    fn delete_and_edit_in_same_millisecond_delete_wins() {
        let (mut laptop, x) = base();
        let mut phone = laptop.clone();
        phone
            .update(
                x,
                EntryPatch {
                    title: Some("edited".into()),
                    ..Default::default()
                },
                &dev("phone"),
                100,
            )
            .unwrap();
        laptop.delete(x, &dev("laptop"), 100).unwrap();
        assert!(merge(&laptop, &phone).unwrap().entries.is_empty());
    }

    #[test]
    fn concurrent_password_change_keeps_loser_in_history() {
        let (mut laptop, x) = base();
        let mut phone = laptop.clone();
        let set = |p: &str| EntryPatch {
            password: Some(Some(p.into())),
            ..Default::default()
        };
        laptop
            .update(x, set("from-laptop"), &dev("laptop"), 100)
            .unwrap();
        phone
            .update(x, set("from-phone"), &dev("phone"), 200)
            .unwrap();
        let m = merge(&laptop, &phone).unwrap();
        let e = &m.entries[&x];
        assert_eq!(e.password.as_ref().unwrap().expose(), "from-phone");
        let hist: Vec<_> = e
            .password_history
            .iter()
            .map(|h| (h.password.expose(), h.replaced_at))
            .collect();
        // Both devices replaced "base"; the latest replacement time is kept.
        assert_eq!(hist, [("base", 200), ("from-laptop", 100)]);
    }

    #[test]
    fn merge_does_not_cap_history_but_compact_does() {
        let (mut a, x) = base();
        let mut b = a.clone();
        let set = |p: String| EntryPatch {
            password: Some(Some(p.as_str().into())),
            ..Default::default()
        };
        for i in 0..15 {
            a.update(x, set(format!("a{i}")), &dev("laptop"), 100 + i)
                .unwrap();
            b.update(x, set(format!("b{i}")), &dev("phone"), 100 + i)
                .unwrap();
        }
        let mut m = merge(&a, &b).unwrap();
        assert!(m.entries[&x].password_history.len() > 20);
        m.compact(0);
        assert_eq!(m.entries[&x].password_history.len(), 20);
    }

    #[test]
    fn newer_settings_win() {
        let (mut a, _) = base();
        let mut b = a.clone();
        a.settings.tombstone_retention_days = 30;
        a.settings.settings_modified_at = 5;
        b.settings.tombstone_retention_days = 90;
        b.settings.settings_modified_at = 9;
        assert_eq!(merge(&a, &b).unwrap().settings.tombstone_retention_days, 90);
    }
}
