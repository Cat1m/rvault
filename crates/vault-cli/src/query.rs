//! Turns a user's `<query>` into one entry (DESIGN.md §9.2): UUID, UUID prefix, or fuzzy title.

use uuid::Uuid;
use vault_core::{EntrySummary, Filter, Vault, search};

#[derive(Debug, PartialEq, Eq)]
pub enum Resolved {
    One(Uuid),
    /// Several candidates: the caller asks the user or fails. Never pick one silently.
    Many(Vec<EntrySummary>),
    None,
}

/// Resolution order: full UUID, then a hex prefix of at least 4 characters, then fuzzy title.
/// A unique exact title (case-insensitive) wins over other fuzzy hits.
pub fn resolve(vault: &Vault, query: &str) -> Resolved {
    let q = query.trim();
    if let Ok(id) = Uuid::parse_str(q) {
        return if vault.entries.contains_key(&id) {
            Resolved::One(id)
        } else {
            Resolved::None
        };
    }
    let lower = q.to_lowercase();
    if lower.len() >= 4 && lower.chars().all(|c| c.is_ascii_hexdigit() || c == '-') {
        let hits: Vec<&Uuid> = vault
            .entries
            .keys()
            .filter(|id| id.to_string().starts_with(&lower))
            .collect();
        match hits.as_slice() {
            [one] => return Resolved::One(**one),
            [] => {}
            _ => {
                return Resolved::Many(
                    hits.iter().map(|id| (&vault.entries[*id]).into()).collect(),
                );
            }
        }
    }
    let hits = search::list(
        vault,
        &Filter {
            query: Some(q.to_owned()),
            ..Default::default()
        },
    );
    let exact: Vec<&EntrySummary> = hits
        .iter()
        .filter(|s| s.title.to_lowercase() == lower)
        .collect();
    match (hits.len(), exact.as_slice()) {
        (0, _) => Resolved::None,
        (1, _) => Resolved::One(hits[0].id),
        (_, [one]) => Resolved::One(one.id),
        _ => Resolved::Many(hits),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use vault_core::{DeviceId, EntryDraft};

    fn vault(titles: &[&str]) -> (Vault, Vec<Uuid>) {
        let mut v = Vault::new();
        let ids = titles
            .iter()
            .map(|t| {
                v.add(
                    EntryDraft {
                        title: (*t).into(),
                        ..Default::default()
                    },
                    &DeviceId("d".into()),
                    1,
                )
            })
            .collect();
        (v, ids)
    }

    fn ids(r: &Resolved) -> Vec<Uuid> {
        match r {
            Resolved::Many(m) => m.iter().map(|s| s.id).collect(),
            _ => vec![],
        }
    }

    #[test]
    fn full_uuid_resolves_even_if_title_matches_others() {
        let (v, ids) = vault(&["Bank", "Bank 2"]);
        assert_eq!(resolve(&v, &ids[1].to_string()), Resolved::One(ids[1]));
        assert_eq!(resolve(&v, &Uuid::new_v4().to_string()), Resolved::None);
    }

    #[test]
    fn unique_uuid_prefix_of_four_or_more_resolves() {
        let (v, ids) = vault(&["Bank"]);
        let prefix = &ids[0].to_string()[..6];
        assert_eq!(resolve(&v, prefix), Resolved::One(ids[0]));
    }

    #[test]
    fn prefix_shared_by_two_ids_is_ambiguous() {
        let mut v = Vault::new();
        for (n, t) in [(0xabcd_0001u128, "A"), (0xabcd_0002, "B")] {
            let id = v.add(
                EntryDraft {
                    title: t.into(),
                    ..Default::default()
                },
                &DeviceId("d".into()),
                1,
            );
            let mut e = v.entries.remove(&id).unwrap();
            e.id = Uuid::from_u128(n << 96);
            v.entries.insert(e.id, e);
        }
        // Ids are abcd0001-0000-… and abcd0002-0000-…: they share the prefix "abcd000".
        let r = resolve(&v, "abcd000");
        assert_eq!(ids(&r).len(), 2, "{r:?}");
    }

    #[test]
    fn single_fuzzy_hit_resolves() {
        let (v, ids) = vault(&["Google Mail", "Bank"]);
        assert_eq!(resolve(&v, "gmail"), Resolved::One(ids[0]));
    }

    #[test]
    fn exact_title_wins_over_other_fuzzy_hits() {
        let (v, ids) = vault(&["GitHub", "GitHub Enterprise"]);
        assert_eq!(resolve(&v, "github"), Resolved::One(ids[0]));
    }

    #[test]
    fn several_fuzzy_hits_are_returned_not_guessed() {
        let (v, _) = vault(&["Bank A", "Bank B", "Mail"]);
        assert_eq!(ids(&resolve(&v, "bank")).len(), 2);
    }

    #[test]
    fn nothing_matches() {
        let (v, _) = vault(&["Bank"]);
        assert_eq!(resolve(&v, "zzz"), Resolved::None);
    }
}
