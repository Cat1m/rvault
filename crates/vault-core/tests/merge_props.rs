//! Merge must behave like a CRDT join: commutative, associative, idempotent, and lossless
//! except where a newer tombstone says otherwise (DESIGN.md §6.2, §13).
#![allow(clippy::unwrap_used)] // panicking on failure is the point of a test

use std::collections::BTreeMap;

use proptest::prelude::*;
use uuid::Uuid;
use vault_core::model::{
    DeviceId, Entry, Extra, PasswordHistoryItem, Tombstone, Vault, VaultSettings,
};
use vault_core::{Error, Secret, merge};

/// 512 by default; `PROPTEST_CASES=5000` for a deeper run.
fn cases() -> u32 {
    std::env::var("PROPTEST_CASES")
        .ok()
        .and_then(|s| s.parse().ok())
        .unwrap_or(512)
}

const VAULT_ID: Uuid = Uuid::from_u128(0xabc);

fn id(n: u8) -> Uuid {
    Uuid::from_u128(u128::from(n) + 1)
}

fn pw_strategy(pool: u8) -> impl Strategy<Value = Option<Secret>> {
    prop::option::weighted(0.8, (0..pool).prop_map(|i| Secret::new(format!("pw{i}"))))
}

fn entry_strategy(n: u8, pool: u8, max_hist: usize) -> impl Strategy<Value = Entry> {
    (
        0i64..12,
        prop::sample::select(vec!["x", "y"]),
        prop::sample::select(vec!["Bank", "Mail", "Shop"]),
        pw_strategy(pool),
        prop::collection::vec((0..pool, 0i64..12), 0..max_hist),
        any::<bool>(),
    )
        .prop_map(move |(modified_at, by, title, password, hist, favorite)| {
            let mut e = Entry {
                id: id(n),
                kind: Default::default(),
                title: title.into(),
                username: None,
                password,
                urls: vec![],
                notes: None,
                totp: None,
                tags: vec![],
                favorite,
                custom_fields: vec![],
                // Invariant kept by the real code: history items are never newer than the entry.
                password_history: hist
                    .into_iter()
                    .map(|(p, t)| PasswordHistoryItem {
                        password: Secret::new(format!("pw{p}")),
                        replaced_at: t.min(modified_at),
                    })
                    .collect(),
                created_at: 0,
                modified_at,
                modified_by: DeviceId(by.into()),
                extra: Extra::new(),
            };
            e.normalize_history();
            e
        })
}

#[allow(clippy::large_enum_variant)]
#[derive(Debug, Clone)]
enum Slot {
    Absent,
    Alive(Entry),
    Dead(Tombstone),
}

fn slot_strategy(n: u8, pool: u8, max_hist: usize, tombstones: bool) -> BoxedStrategy<Slot> {
    let tomb = (0i64..12, prop::sample::select(vec!["x", "y"])).prop_map(move |(t, by)| {
        Slot::Dead(Tombstone {
            id: id(n),
            deleted_at: t,
            deleted_by: DeviceId(by.into()),
        })
    });
    let alive = entry_strategy(n, pool, max_hist).prop_map(Slot::Alive);
    if tombstones {
        prop_oneof![1 => Just(Slot::Absent), 3 => alive, 1 => tomb].boxed()
    } else {
        prop_oneof![1 => Just(Slot::Absent), 3 => alive].boxed()
    }
}

fn vault_strategy_with(
    pool: u8,
    max_hist: usize,
    tombstones: bool,
) -> impl Strategy<Value = Vault> {
    (
        (0u8..4).prop_flat_map(move |_| {
            (0u8..4)
                .map(move |n| slot_strategy(n, pool, max_hist, tombstones))
                .collect::<Vec<_>>()
        }),
        0i64..4,
        prop::sample::select(vec![30u32, 365]),
        prop::option::of(0i64..3),
    )
        .prop_map(|(slots, settings_at, retention, extra)| {
            let mut v = Vault::new();
            v.vault_id = VAULT_ID;
            v.settings = VaultSettings {
                tombstone_retention_days: retention,
                settings_modified_at: settings_at,
                extra: Extra::new(),
            };
            if let Some(x) = extra {
                v.extra.insert("future".into(), x.into());
            }
            for s in slots {
                match s {
                    Slot::Absent => {}
                    Slot::Alive(e) => {
                        v.entries.insert(e.id, e);
                    }
                    Slot::Dead(t) => {
                        v.tombstones.insert(t.id, t);
                    }
                }
            }
            v
        })
}

fn vault_strategy() -> impl Strategy<Value = Vault> {
    vault_strategy_with(6, 5, true)
}

/// What a user can observe of a merge outcome: which ids are alive (and at which version)
/// and which are deleted (and when). Ignores password history.
fn outcome(v: &Vault) -> BTreeMap<Uuid, (bool, i64, DeviceId, String)> {
    let mut m = BTreeMap::new();
    for e in v.entries.values() {
        m.insert(
            e.id,
            (true, e.modified_at, e.modified_by.clone(), e.title.clone()),
        );
    }
    for t in v.tombstones.values() {
        m.insert(
            t.id,
            (false, t.deleted_at, t.deleted_by.clone(), String::new()),
        );
    }
    m
}

proptest! {
    #![proptest_config(ProptestConfig::with_cases(cases()))]

    #[test]
    fn commutative(a in vault_strategy(), b in vault_strategy()) {
        prop_assert_eq!(merge(&a, &b).unwrap(), merge(&b, &a).unwrap());
    }

    #[test]
    fn idempotent(a in vault_strategy()) {
        prop_assert_eq!(merge(&a, &a).unwrap(), a);
    }

    /// Full equality (history included) when no tombstones are involved.
    #[test]
    fn associative_without_tombstones(
        a in vault_strategy_with(6, 5, false),
        b in vault_strategy_with(6, 5, false),
        c in vault_strategy_with(6, 5, false),
    ) {
        let left = merge(&merge(&a, &b).unwrap(), &c).unwrap();
        let right = merge(&a, &merge(&b, &c).unwrap()).unwrap();
        prop_assert_eq!(left, right);
    }

    /// Same, with histories longer than the 20-item cap (merge itself never truncates).
    #[test]
    fn associative_with_long_history(
        a in vault_strategy_with(40, 30, false),
        b in vault_strategy_with(40, 30, false),
        c in vault_strategy_with(40, 30, false),
    ) {
        let left = merge(&merge(&a, &b).unwrap(), &c).unwrap();
        let right = merge(&a, &merge(&b, &c).unwrap()).unwrap();
        prop_assert_eq!(left, right);
    }

    /// With tombstones, which ids live or die (and at which version) is order independent.
    /// Password history may differ: a tombstone that wins in an intermediate step erases the
    /// deleted version's secrets, by design (see DESIGN.md §6.2, clarification).
    #[test]
    fn associative_outcome_with_tombstones(a in vault_strategy(), b in vault_strategy(), c in vault_strategy()) {
        let left = merge(&merge(&a, &b).unwrap(), &c).unwrap();
        let right = merge(&a, &merge(&b, &c).unwrap()).unwrap();
        prop_assert_eq!(outcome(&left), outcome(&right));
        prop_assert_eq!(&left.settings, &right.settings);
        prop_assert_eq!(&left.extra, &right.extra);
    }

    #[test]
    fn result_keeps_id_in_exactly_one_map(a in vault_strategy(), b in vault_strategy()) {
        let m = merge(&a, &b).unwrap();
        for id in m.entries.keys() {
            prop_assert!(!m.tombstones.contains_key(id));
        }
    }

    /// An entry only disappears if a tombstone at least as new as it exists.
    #[test]
    fn no_entry_lost_without_newer_tombstone(a in vault_strategy(), b in vault_strategy()) {
        let m = merge(&a, &b).unwrap();
        for e in a.entries.values().chain(b.entries.values()) {
            match (m.entries.get(&e.id), m.tombstones.get(&e.id)) {
                (Some(kept), _) => prop_assert!(kept.modified_at >= e.modified_at),
                (None, Some(t)) => prop_assert!(t.deleted_at >= e.modified_at),
                (None, None) => prop_assert!(false, "entry {} vanished", e.id),
            }
        }
    }

    /// When two versions of an entry meet, the losing version's password ends up in history.
    #[test]
    fn loser_password_always_in_history(a in vault_strategy(), b in vault_strategy()) {
        let m = merge(&a, &b).unwrap();
        for (id, ea) in &a.entries {
            let (Some(eb), Some(w)) = (b.entries.get(id), m.entries.get(id)) else { continue };
            for side in [ea, eb] {
                if let Some(p) = &side.password
                    && Some(p) != w.password.as_ref()
                {
                    prop_assert!(
                        w.password_history.iter().any(|h| &h.password == p),
                        "password of losing version missing from history"
                    );
                }
            }
        }
    }
}

#[test]
fn different_vault_ids_refuse_to_merge() {
    let (a, b) = (Vault::new(), Vault::new());
    assert!(matches!(merge(&a, &b), Err(Error::VaultMismatch)));
}
