//! Listing and fuzzy search. Results are [`EntrySummary`] values, which never carry secrets,
//! so front ends can display lists without touching passwords or notes.

use uuid::Uuid;

use crate::model::{Entry, EntryKind, Vault};

/// Non-secret view of an entry, safe to send to UI layers and print.
#[derive(Debug, Clone, PartialEq, Eq, serde::Serialize)]
pub struct EntrySummary {
    pub id: Uuid,
    pub kind: EntryKind,
    pub title: String,
    pub username: Option<String>,
    pub urls: Vec<String>,
    pub tags: Vec<String>,
    pub favorite: bool,
    pub has_password: bool,
    pub has_totp: bool,
    pub modified_at: i64,
}

impl From<&Entry> for EntrySummary {
    fn from(e: &Entry) -> Self {
        Self {
            id: e.id,
            kind: e.kind,
            title: e.title.clone(),
            username: e.username.clone(),
            urls: e.urls.clone(),
            tags: e.tags.clone(),
            favorite: e.favorite,
            has_password: e.password.is_some(),
            has_totp: e.totp.is_some(),
            modified_at: e.modified_at,
        }
    }
}

#[derive(Debug, Clone, Default)]
pub struct Filter {
    /// Fuzzy text matched against title, username, URLs and tags.
    pub query: Option<String>,
    /// Exact tag (case-insensitive).
    pub tag: Option<String>,
    pub favorites_only: bool,
}

/// Matching entries, best match first; without a query, sorted by title.
pub fn list(vault: &Vault, f: &Filter) -> Vec<EntrySummary> {
    let q = f
        .query
        .as_deref()
        .map(str::trim)
        .filter(|q| !q.is_empty())
        .map(str::to_lowercase);
    let mut hits: Vec<(u32, &Entry)> = vault
        .entries
        .values()
        .filter(|e| !f.favorites_only || e.favorite)
        .filter(|e| {
            f.tag
                .as_ref()
                .is_none_or(|t| e.tags.iter().any(|x| x.eq_ignore_ascii_case(t)))
        })
        .filter_map(|e| match &q {
            None => Some((0, e)),
            Some(q) => score(e, q).map(|s| (s, e)),
        })
        .collect();
    hits.sort_by(|(sa, a), (sb, b)| {
        sb.cmp(sa)
            .then_with(|| a.title.to_lowercase().cmp(&b.title.to_lowercase()))
            .then_with(|| a.id.cmp(&b.id))
    });
    hits.into_iter().map(|(_, e)| e.into()).collect()
}

/// Best score of `q` (already lower-case) over the searchable fields; `None` if nothing matches.
fn score(e: &Entry, q: &str) -> Option<u32> {
    let title = field_score(&e.title, q).map(|s| s * 2);
    let others = e
        .username
        .iter()
        .chain(e.urls.iter())
        .chain(e.tags.iter())
        .filter_map(|f| field_score(f, q));
    title.into_iter().chain(others).max()
}

/// exact = 100, prefix = 80, substring = 60, subsequence = 20.
fn field_score(field: &str, q: &str) -> Option<u32> {
    let f = field.to_lowercase();
    if f == q {
        Some(100)
    } else if f.starts_with(q) {
        Some(80)
    } else if f.contains(q) {
        Some(60)
    } else if is_subsequence(q, &f) {
        Some(20)
    } else {
        None
    }
}

fn is_subsequence(needle: &str, hay: &str) -> bool {
    let mut it = hay.chars();
    needle.chars().all(|c| it.any(|h| h == c))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::{DeviceId, EntryDraft};

    fn vault() -> Vault {
        let mut v = Vault::new();
        let d = DeviceId("d".into());
        for (title, user, url, tag, fav) in [
            (
                "Google Mail",
                "alice",
                "https://mail.google.com",
                "work",
                true,
            ),
            ("GitHub", "alice-dev", "https://github.com", "work", false),
            ("Bank", "a.nguyen", "https://bank.example", "money", true),
        ] {
            v.add(
                EntryDraft {
                    title: title.into(),
                    username: Some(user.into()),
                    password: Some("secret-pw".into()),
                    urls: vec![url.into()],
                    tags: vec![tag.into()],
                    favorite: fav,
                    ..Default::default()
                },
                &d,
                1,
            );
        }
        v
    }

    fn titles(r: &[EntrySummary]) -> Vec<&str> {
        r.iter().map(|s| s.title.as_str()).collect()
    }

    #[test]
    fn no_query_lists_all_sorted_by_title() {
        assert_eq!(
            titles(&list(&vault(), &Filter::default())),
            ["Bank", "GitHub", "Google Mail"]
        );
    }

    #[test]
    fn prefix_beats_subsequence() {
        let r = list(
            &vault(),
            &Filter {
                query: Some("gi".into()),
                ..Default::default()
            },
        );
        assert_eq!(titles(&r)[0], "GitHub");
    }

    #[test]
    fn subsequence_matches_initials() {
        let r = list(
            &vault(),
            &Filter {
                query: Some("gml".into()),
                ..Default::default()
            },
        );
        assert_eq!(titles(&r), ["Google Mail"]);
    }

    #[test]
    fn matches_url_and_username() {
        let v = vault();
        assert_eq!(
            titles(&list(
                &v,
                &Filter {
                    query: Some("bank.example".into()),
                    ..Default::default()
                }
            )),
            ["Bank"]
        );
        assert_eq!(
            titles(&list(
                &v,
                &Filter {
                    query: Some("nguyen".into()),
                    ..Default::default()
                }
            )),
            ["Bank"]
        );
    }

    #[test]
    fn tag_and_favorite_filters() {
        let v = vault();
        let r = list(
            &v,
            &Filter {
                tag: Some("WORK".into()),
                favorites_only: true,
                ..Default::default()
            },
        );
        assert_eq!(titles(&r), ["Google Mail"]);
    }

    #[test]
    fn summaries_never_carry_secrets() {
        let json = serde_json::to_string(&list(&vault(), &Filter::default())).unwrap();
        assert!(!json.contains("secret-pw"));
    }
}
