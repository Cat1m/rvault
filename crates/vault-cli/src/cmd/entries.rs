//! Entry commands: add, get, edit, rm, ls, search, history.

use anyhow::{Context, Result, bail};
use vault_core::generator::{self, PasswordOpts};
use vault_core::model::{Entry, EntryKind};
use vault_core::{EntryDraft, EntryPatch, Filter, Secret, totp};

use super::{Ctx, save, stdout_is_terminal};
use crate::cli::{AddArgs, EditArgs, GetArgs, HistoryArgs, LsArgs, RmArgs, SearchArgs};
use crate::clipboard;
use crate::output;

pub fn add(ctx: &mut Ctx, a: AddArgs) -> Result<()> {
    let mut o = ctx.open()?;
    let title = match a.title {
        Some(t) => t,
        None => ctx.prompt.line("Title", None)?,
    };
    if title.trim().is_empty() {
        bail!("a title is required");
    }
    let password = if a.generate {
        Some(generator::password(&PasswordOpts::default())?)
    } else if a.prompt_password {
        Some(ctx.prompt.new_secret("Entry password")?)
    } else {
        None
    };
    let notes = if a.note {
        Some(Secret::new(ctx.prompt.line("Note", None)?))
    } else {
        None
    };
    let totp_uri = match (a.totp, a.totp_prompt) {
        (Some(uri), _) => Some(Secret::new(uri)),
        (None, true) => Some(ctx.prompt.secret("otpauth:// URI")?),
        _ => None,
    };
    let totp = totp_uri
        .map(|u| totp::parse_otpauth_uri(u.expose()))
        .transpose()?;
    let id = o.vault.add(EntryDraft {
        kind: if a.secure_note {
            EntryKind::SecureNote
        } else {
            EntryKind::Login
        },
        title: title.clone(),
        username: a.username,
        password: password.clone(),
        urls: a.urls,
        notes,
        totp,
        tags: a.tags,
        favorite: a.favorite,
        custom_fields: vec![],
    });
    save(&mut o.vault)?;
    println!("Added {} ({})", title, &id.to_string()[..8]);
    if a.generate
        && let Some(pw) = password
        && stdout_is_terminal()
    {
        clipboard::copy_and_clear_later(pw.expose(), ctx.config.clipboard_clear_secs)?;
        eprintln!(
            "Generated password copied (clears in {}s).",
            ctx.config.clipboard_clear_secs
        );
    }
    Ok(())
}

pub fn get(ctx: &mut Ctx, a: GetArgs) -> Result<()> {
    let o = ctx.open()?;
    let id = ctx.pick(&o.vault, &a.query)?;
    let e = o.vault.get(id).context("entry vanished")?;
    let secs = ctx.config.clipboard_clear_secs;
    if let Some(field) = a.field {
        let value = field_value(e, &field)?;
        if a.json {
            println!(
                "{}",
                serde_json::json!({ "field": field, "value": value.expose() })
            );
        } else {
            println!("{}", value.expose());
        }
    } else if a.totp {
        let (code, left) = totp_code(e)?;
        clipboard::copy_and_clear_later(&code, secs.min(u64::from(left)).max(5))?;
        eprintln!("Copied TOTP code for {} ({left}s left).", e.title);
    } else {
        let pw = e
            .password
            .as_ref()
            .with_context(|| format!("\"{}\" has no password", e.title))?;
        if a.show {
            println!("{}", pw.expose());
            if stdout_is_terminal() {
                eprintln!("(the password stays in your terminal's scrollback)");
            }
        } else {
            clipboard::copy_and_clear_later(pw.expose(), secs)?;
            eprintln!("Copied password for {} (clears in {secs}s).", e.title);
        }
    }
    Ok(())
}

fn totp_code(e: &Entry) -> Result<(String, u32)> {
    let cfg = e
        .totp
        .as_ref()
        .with_context(|| format!("\"{}\" has no TOTP", e.title))?;
    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)?
        .as_secs();
    Ok(totp::code(cfg, now)?)
}

/// Value of a named field. Custom fields match by name, case-insensitively.
fn field_value(e: &Entry, field: &str) -> Result<Secret> {
    let missing = || anyhow::anyhow!("\"{}\" has no {field}", e.title);
    Ok(match field.to_lowercase().as_str() {
        "title" => Secret::new(e.title.as_str()),
        "username" | "user" => Secret::new(e.username.as_deref().ok_or_else(missing)?),
        "password" => e.password.clone().ok_or_else(missing)?,
        "url" | "urls" => {
            if e.urls.is_empty() {
                return Err(missing());
            }
            Secret::new(e.urls.join("\n"))
        }
        "notes" | "note" => e.notes.clone().ok_or_else(missing)?,
        "totp" => Secret::new(totp_code(e)?.0),
        other => e
            .custom_fields
            .iter()
            .find(|c| c.name.to_lowercase() == other)
            .map(|c| c.value.clone())
            .ok_or_else(missing)?,
    })
}

pub fn edit(ctx: &mut Ctx, a: EditArgs) -> Result<()> {
    let mut o = ctx.open()?;
    let id = ctx.pick(&o.vault, &a.query)?;
    let current = o.vault.get(id).context("entry vanished")?.clone();
    let patch = if a.set.is_empty() {
        interactive_patch(ctx, &current)?
    } else {
        patch_from_sets(&a.set)?
    };
    if is_noop(&patch, &current) {
        eprintln!("No changes.");
        return Ok(());
    }
    o.vault.update(id, patch)?;
    save(&mut o.vault)?;
    println!(
        "Updated {}",
        o.vault.get(id).map_or("entry", |e| e.title.as_str())
    );
    Ok(())
}

fn split_list(s: &str) -> Vec<String> {
    s.split(',')
        .map(str::trim)
        .filter(|x| !x.is_empty())
        .map(str::to_owned)
        .collect()
}

/// `--set field=value` for non-secret fields only. Secrets would end up in shell history.
pub fn patch_from_sets(sets: &[String]) -> Result<EntryPatch> {
    let mut p = EntryPatch::default();
    for s in sets {
        let (k, v) = s
            .split_once('=')
            .with_context(|| format!("--set expects FIELD=VALUE, got \"{s}\""))?;
        match k.trim().to_lowercase().as_str() {
            "title" if v.trim().is_empty() => bail!("title cannot be empty"),
            "title" => p.title = Some(v.to_owned()),
            "username" | "user" => p.username = Some(Some(v.to_owned()).filter(|v| !v.is_empty())),
            "urls" | "url" => p.urls = Some(split_list(v)),
            "tags" | "tag" => p.tags = Some(split_list(v)),
            "favorite" => {
                p.favorite = Some(match v.trim().to_lowercase().as_str() {
                    "true" | "yes" | "1" => true,
                    "false" | "no" | "0" => false,
                    _ => bail!("favorite must be true or false"),
                });
            }
            "password" | "notes" | "note" | "totp" => bail!(
                "refusing to take {k} on the command line (it would be saved in your shell history); \
                 run `rvault edit <query>` without --set to be prompted"
            ),
            other => bail!("unknown field \"{other}\" (title, username, urls, tags, favorite)"),
        }
    }
    Ok(p)
}

/// Field-by-field prompts; Enter keeps the current value.
fn interactive_patch(ctx: &mut Ctx, e: &Entry) -> Result<EntryPatch> {
    let p = &mut ctx.prompt;
    let mut patch = EntryPatch::default();
    let title = p.line("Title", Some(&e.title))?;
    if title != e.title {
        patch.title = Some(title);
    }
    let user = p.line("Username ('-' to clear)", e.username.as_deref())?;
    if user == "-" {
        patch.username = Some(None);
    } else if Some(user.as_str()) != e.username.as_deref() && !user.is_empty() {
        patch.username = Some(Some(user));
    }
    let urls = p.line(
        "URLs (comma-separated, '-' to clear)",
        Some(&e.urls.join(", ")),
    )?;
    let urls = if urls == "-" {
        vec![]
    } else {
        split_list(&urls)
    };
    if urls != e.urls {
        patch.urls = Some(urls);
    }
    let tags = p.line(
        "Tags (comma-separated, '-' to clear)",
        Some(&e.tags.join(", ")),
    )?;
    let tags = if tags == "-" {
        vec![]
    } else {
        split_list(&tags)
    };
    if tags != e.tags {
        patch.tags = Some(tags);
    }
    let fav = p.line("Favorite (y/n)", Some(if e.favorite { "y" } else { "n" }))?;
    let fav = fav.trim().eq_ignore_ascii_case("y") || fav.trim().eq_ignore_ascii_case("yes");
    if fav != e.favorite {
        patch.favorite = Some(fav);
    }
    match p
        .line("Password: [k]eep, [g]enerate, [t]ype, [r]emove", Some("k"))?
        .trim()
    {
        "g" => patch.password = Some(Some(generator::password(&PasswordOpts::default())?)),
        "t" => patch.password = Some(Some(p.new_secret("New entry password")?)),
        "r" => patch.password = Some(None),
        "k" | "" => {}
        other => bail!("unknown choice \"{other}\""),
    }
    match p
        .line("Notes: [k]eep, [r]eplace, [c]lear", Some("k"))?
        .trim()
    {
        "r" => patch.notes = Some(Some(Secret::new(p.line("New note", None)?))),
        "c" => patch.notes = Some(None),
        "k" | "" => {}
        other => bail!("unknown choice \"{other}\""),
    }
    match p.line("TOTP: [k]eep, [s]et, [r]emove", Some("k"))?.trim() {
        "s" => {
            let uri = p.secret("otpauth:// URI")?;
            patch.totp = Some(Some(totp::parse_otpauth_uri(uri.expose())?));
        }
        "r" => patch.totp = Some(None),
        "k" | "" => {}
        other => bail!("unknown choice \"{other}\""),
    }
    Ok(patch)
}

/// True if applying `p` would change nothing visible (so we skip bumping modified_at).
fn is_noop(p: &EntryPatch, e: &Entry) -> bool {
    p.kind.is_none_or(|k| k == e.kind)
        && p.title.as_ref().is_none_or(|t| *t == e.title)
        && p.username.as_ref().is_none_or(|u| *u == e.username)
        && p.password.as_ref().is_none_or(|x| *x == e.password)
        && p.urls.as_ref().is_none_or(|u| *u == e.urls)
        && p.notes.as_ref().is_none_or(|n| *n == e.notes)
        && p.totp.as_ref().is_none_or(|t| *t == e.totp)
        && p.tags.as_ref().is_none_or(|t| *t == e.tags)
        && p.favorite.is_none_or(|f| f == e.favorite)
        && p.custom_fields
            .as_ref()
            .is_none_or(|c| *c == e.custom_fields)
}

pub fn rm(ctx: &mut Ctx, a: RmArgs) -> Result<()> {
    let mut o = ctx.open()?;
    let id = ctx.pick(&o.vault, &a.query)?;
    let title = o.vault.get(id).map(|e| e.title.clone()).unwrap_or_default();
    ctx.confirm_or_abort(&format!("Delete \"{title}\"?"), a.yes)?;
    o.vault.delete(id)?;
    save(&mut o.vault)?;
    println!("Deleted {title}");
    Ok(())
}

pub fn ls(ctx: &mut Ctx, a: LsArgs) -> Result<()> {
    let o = ctx.open()?;
    let list = o.vault.list(&Filter {
        query: None,
        tag: a.tag,
        favorites_only: a.favorites,
    });
    output::print_entries(&list, a.json)
}

pub fn search(ctx: &mut Ctx, a: SearchArgs) -> Result<()> {
    let o = ctx.open()?;
    let list = o.vault.list(&Filter {
        query: Some(a.text),
        ..Default::default()
    });
    output::print_entries(&list, a.json)
}

pub fn history(ctx: &mut Ctx, a: HistoryArgs) -> Result<()> {
    let o = ctx.open()?;
    let id = ctx.pick(&o.vault, &a.query)?;
    let e = o.vault.get(id).context("entry vanished")?;
    if e.password_history.is_empty() {
        eprintln!("No earlier passwords for {}.", e.title);
    }
    for h in &e.password_history {
        let pw = if a.show {
            h.password.expose()
        } else {
            "********"
        };
        println!("{}  {pw}", vault_core::clock::format_utc(h.replaced_at));
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn set_accepts_non_secret_fields() {
        let p = patch_from_sets(&[
            "title=New".into(),
            "username=".into(),
            "urls=https://a, https://b".into(),
            "favorite=yes".into(),
        ])
        .unwrap();
        assert_eq!(p.title.as_deref(), Some("New"));
        assert_eq!(p.username, Some(None), "empty username clears it");
        assert_eq!(p.urls.unwrap(), ["https://a", "https://b"]);
        assert_eq!(p.favorite, Some(true));
    }

    /// Secrets on the command line end up in shell history, so --set refuses them.
    #[test]
    fn set_refuses_secret_fields() {
        for s in [
            "password=hunter2",
            "notes=x",
            "totp=otpauth://totp/x?secret=A",
        ] {
            let err = patch_from_sets(&[s.into()]).unwrap_err().to_string();
            assert!(err.contains("shell history"), "{s}: {err}");
            assert!(!err.contains("hunter2"));
        }
    }

    #[test]
    fn set_rejects_unknown_and_malformed() {
        assert!(patch_from_sets(&["color=red".into()]).is_err());
        assert!(patch_from_sets(&["title".into()]).is_err());
        assert!(patch_from_sets(&["title=".into()]).is_err());
    }
}
