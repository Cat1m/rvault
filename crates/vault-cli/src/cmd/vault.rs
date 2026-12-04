//! Whole-vault commands: init, merge, passwd, kdf, backup, verify.

use std::path::{Path, PathBuf};

use anyhow::{Context, Result, bail};
use vault_core::backup;
use vault_core::{Credential, Error as CoreError, KdfParams, Secret, UnlockedVault};

use super::{Ctx, save};
use crate::cli::{BackupCommand, InitArgs, KdfArgs, KdfOverride, MergeArgs, PasswdArgs};
use crate::output::human_size;
use vault_core::strength::{self, Verdict};

/// Applies the zxcvbn policy: refuse 0–1 unless `allow_weak`, ask for 2, accept 3–4.
fn check_strength(ctx: &mut Ctx, pw: &Secret, context: &[&str], allow_weak: bool) -> Result<()> {
    let r = strength::assess(pw, context);
    if r.verdict == Verdict::Strong {
        return Ok(());
    }
    eprintln!(
        "warning: this master password is weak (strength {}/4).",
        r.score
    );
    for h in &r.hints {
        eprintln!("  - {h}");
    }
    eprintln!(
        "  Anyone who gets the vault file can try guesses offline. Try `rvault gen --passphrase`."
    );
    match (r.verdict, allow_weak) {
        (_, true) => Ok(()),
        (Verdict::TooWeak, false) => {
            bail!("refusing a very weak master password (pass --allow-weak to override)")
        }
        _ => ctx.confirm_or_abort("Use it anyway?", false),
    }
}

fn kdf_from(o: &KdfOverride, base: KdfParams) -> Result<KdfParams> {
    let k = KdfParams {
        m_cost_kib: o.m.unwrap_or(base.m_cost_kib),
        t_cost: o.t.unwrap_or(base.t_cost),
        p_cost: o.p.unwrap_or(base.p_cost),
    };
    k.validate()
        .context("KDF parameters out of range (m 19456..=1048576 KiB, t 1..=20, p 1..=8)")?;
    Ok(k)
}

pub fn init(ctx: &mut Ctx, a: InitArgs) -> Result<()> {
    let path = match &a.path {
        Some(p) => p.clone(),
        None => ctx.vault_path()?,
    };
    if path.exists() {
        bail!(
            "{} already exists; refusing to overwrite it",
            path.display()
        );
    }
    if let Some(dir) = path.parent().filter(|d| !d.as_os_str().is_empty()) {
        std::fs::create_dir_all(dir).with_context(|| format!("cannot create {}", dir.display()))?;
    }
    let kdf = kdf_from(&a.kdf, KdfParams::default())?;
    let pw = ctx.prompt.new_secret("New master password")?;
    let stem = path
        .file_stem()
        .map(|s| s.to_string_lossy().into_owned())
        .unwrap_or_default();
    check_strength(ctx, &pw, &[stem.as_str(), "rvault"], a.allow_weak)?;
    let v = UnlockedVault::create(&path, &pw, kdf, ctx.config.device(), ctx.options())?;
    println!("Created {}", path.display());
    if ctx.config.vault_path.is_none() {
        ctx.config.vault_path = Some(absolute(&path));
        ctx.config.save(&ctx.dirs)?;
        eprintln!(
            "Set as the default vault in {}",
            ctx.dirs.config_file().display()
        );
    } else if ctx.config.vault_path.as_deref() != Some(absolute(&path).as_path()) {
        eprintln!(
            "Note: your default vault is still {}; use --vault to pick this one.",
            ctx.config
                .vault_path
                .as_ref()
                .map_or(String::new(), |p| p.display().to_string())
        );
    }
    eprintln!("Local backups go to {}", v.backup_dir()?.display());
    Ok(())
}

fn absolute(p: &Path) -> PathBuf {
    std::path::absolute(p).unwrap_or_else(|_| p.to_path_buf())
}

pub fn merge(ctx: &mut Ctx, a: MergeArgs) -> Result<()> {
    let mut o = ctx.open()?;
    let key = o.vault.vault_key().clone();
    let report = match o.vault.merge_file(&a.file, Credential::Key(&key)) {
        Err(CoreError::WrongPasswordOrCorrupted) => {
            // A conflict copy made before a password change: same key, but ask in case it differs.
            let pw = ctx
                .prompt
                .secret(&format!("Password for {}", a.file.display()))?;
            o.vault.merge_file(&a.file, Credential::Password(&pw))?
        }
        other => other?,
    };
    save(&mut o.vault)?;
    println!(
        "Merged {}: {} entr{} changed.",
        a.file.display(),
        report.entries_changed,
        if report.entries_changed == 1 {
            "y"
        } else {
            "ies"
        }
    );
    eprintln!(
        "{} was left in place; delete it when you are happy with the result.",
        a.file.display()
    );
    Ok(())
}

pub fn passwd(ctx: &mut Ctx, a: PasswdArgs) -> Result<()> {
    let mut o = ctx.open()?;
    let new = ctx.prompt.new_secret("New master password")?;
    check_strength(ctx, &new, &["rvault"], a.allow_weak)?;
    o.vault.change_password(&new, None)?;
    println!(
        "Master password changed. Devices that saved the vault key (biometric unlock) keep working."
    );
    Ok(())
}

pub fn kdf(ctx: &mut Ctx, a: KdfArgs) -> Result<()> {
    let mut o = ctx.open()?;
    let current = o.vault.kdf_params();
    let new = kdf_from(
        &KdfOverride {
            m: a.m,
            t: a.t,
            p: a.p,
        },
        current,
    )?;
    if new == current {
        println!(
            "KDF unchanged: m={} KiB, t={}, p={}",
            current.m_cost_kib, current.t_cost, current.p_cost
        );
        return Ok(());
    }
    let started = std::time::Instant::now();
    vault_core::crypto::derive_kek(b"timing", &[0; 32], new)?;
    let ms = started.elapsed().as_millis();
    o.vault.change_password(&o.password, Some(new))?;
    println!(
        "KDF set to m={} KiB, t={}, p={} (unlocking takes about {ms} ms here).",
        new.m_cost_kib, new.t_cost, new.p_cost
    );
    Ok(())
}

pub fn backup(ctx: &mut Ctx, c: BackupCommand) -> Result<()> {
    let mut o = ctx.open()?;
    let dir = o.vault.backup_dir()?;
    match c {
        BackupCommand::List => {
            let list = backup::list(&dir)?;
            if list.is_empty() {
                eprintln!("No backups yet in {}", dir.display());
            }
            for b in &list {
                let name = b
                    .path
                    .file_name()
                    .map(|n| n.to_string_lossy().into_owned())
                    .unwrap_or_default();
                println!(
                    "{}  {:>9}  {name}",
                    vault_core::clock::format_utc(b.taken_at),
                    human_size(b.size)
                );
            }
        }
        BackupCommand::Restore { file, yes } => {
            let path = if file.exists() { file } else { dir.join(&file) };
            if !path.exists() {
                bail!("no backup {} (see `rvault backup list`)", path.display());
            }
            ctx.confirm_or_abort(
                &format!(
                    "Replace the vault with {}? The current file is backed up first.",
                    path.display()
                ),
                yes,
            )?;
            o.vault.restore_backup(&path)?;
            println!("Restored {}", path.display());
            eprintln!("Other devices will merge their newer edits back in when they next save.");
        }
    }
    Ok(())
}

pub fn verify(ctx: &mut Ctx) -> Result<()> {
    let o = ctx.open()?;
    let v = o.vault.vault();
    println!(
        "OK: {} decrypts and authenticates.",
        o.vault.path().display()
    );
    println!(
        "  entries: {}, deleted (tombstones): {}",
        v.entries.len(),
        v.tombstones.len()
    );
    let k = o.vault.kdf_params();
    let d = KdfParams::default();
    println!(
        "  KDF: Argon2id m={} KiB, t={}, p={}",
        k.m_cost_kib, k.t_cost, k.p_cost
    );
    if k.m_cost_kib < d.m_cost_kib || k.t_cost < d.t_cost {
        println!(
            "  warning: weaker than the default (m={}, t={}); see `rvault kdf`",
            d.m_cost_kib, d.t_cost
        );
    }
    let conflicts = o.vault.find_conflict_copies()?;
    println!("  conflict copies: {}", conflicts.len());
    let dir = o.vault.backup_dir()?;
    println!(
        "  backups: {} in {}",
        backup::list(&dir)?.len(),
        dir.display()
    );
    Ok(())
}
