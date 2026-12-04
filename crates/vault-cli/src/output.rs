//! Rendering of non-secret data: entry lists, history, backups.

use vault_core::EntrySummary;

/// `1a2b3c4d  Title  (username)  [tag, tag]` — used in tables and in "several match" lists.
pub fn one_line(s: &EntrySummary) -> String {
    let id = s.id.to_string();
    let mut line = format!(
        "{}  {}{}",
        &id[..8],
        if s.favorite { "* " } else { "" },
        s.title
    );
    if let Some(u) = s.username.as_deref().filter(|u| !u.is_empty()) {
        line.push_str(&format!("  ({u})"));
    }
    if !s.tags.is_empty() {
        line.push_str(&format!("  [{}]", s.tags.join(", ")));
    }
    line
}

pub fn print_entries(list: &[EntrySummary], json: bool) -> anyhow::Result<()> {
    if json {
        println!("{}", serde_json::to_string_pretty(list)?);
    } else if list.is_empty() {
        eprintln!("(no entries)");
    } else {
        for s in list {
            println!("{}", one_line(s));
        }
    }
    Ok(())
}

pub fn human_size(bytes: u64) -> String {
    if bytes < 1024 {
        format!("{bytes} B")
    } else {
        format!("{:.1} KiB", bytes as f64 / 1024.0)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use vault_core::{DeviceId, EntryDraft, Vault};

    #[test]
    fn one_line_shows_short_id_title_user_tags_and_no_secret() {
        let mut v = Vault::new();
        let id = v.add(
            EntryDraft {
                title: "Bank".into(),
                username: Some("alice".into()),
                password: Some("hunter2".into()),
                tags: vec!["money".into()],
                favorite: true,
                ..Default::default()
            },
            &DeviceId("d".into()),
            1,
        );
        let line = one_line(&(&v.entries[&id]).into());
        assert!(line.starts_with(&id.to_string()[..8]));
        assert!(line.contains("* Bank") && line.contains("(alice)") && line.contains("[money]"));
        assert!(!line.contains("hunter2"));
    }
}
