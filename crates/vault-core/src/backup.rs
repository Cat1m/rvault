//! Local backups of the encrypted vault file (DESIGN.md §7.2). Backups are byte-for-byte copies
//! of the ciphertext, so they reveal nothing extra. They must live outside the sync folder.

use std::collections::BTreeSet;
use std::fs;
use std::path::{Path, PathBuf};

use uuid::Uuid;

use crate::Result;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct BackupPolicy {
    /// Always keep this many most recent backups.
    pub keep_last: usize,
    /// Additionally keep the newest backup of each day for this many days.
    pub daily_days: u32,
}

impl Default for BackupPolicy {
    fn default() -> Self {
        Self {
            keep_last: 10,
            daily_days: 30,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BackupInfo {
    pub path: PathBuf,
    /// Unix ms parsed from the file name.
    pub taken_at: i64,
    pub size: u64,
}

/// Default backup root: the per-user local data dir (never a synced folder).
pub fn default_root() -> Option<PathBuf> {
    directories::ProjectDirs::from("", "", "rvault").map(|d| d.data_local_dir().join("backups"))
}

/// `<root>/<vault_id>/`
pub fn vault_dir(root: &Path, vault_id: Uuid) -> PathBuf {
    root.join(vault_id.to_string())
}

/// Stores `bytes` as a new backup taken at `now`, then applies the retention policy.
pub fn store(dir: &Path, bytes: &[u8], now: i64, policy: BackupPolicy) -> Result<PathBuf> {
    fs::create_dir_all(dir)?;
    let stamp = format_ts(now);
    let mut path = dir.join(format!("{stamp}.rvault"));
    let mut n = 1;
    while path.exists() {
        path = dir.join(format!("{stamp}-{n}.rvault"));
        n += 1;
    }
    fs::write(&path, bytes)?;
    prune(dir, now, policy)?;
    Ok(path)
}

/// Backups in `dir`, newest first. Unknown file names are ignored.
pub fn list(dir: &Path) -> Result<Vec<BackupInfo>> {
    let mut out = Vec::new();
    let rd = match fs::read_dir(dir) {
        Ok(rd) => rd,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(out),
        Err(e) => return Err(e.into()),
    };
    for entry in rd {
        let entry = entry?;
        let name = entry.file_name().to_string_lossy().into_owned();
        if let Some(taken_at) = name.strip_suffix(".rvault").and_then(parse_ts) {
            out.push(BackupInfo {
                path: entry.path(),
                taken_at,
                size: entry.metadata()?.len(),
            });
        }
    }
    out.sort_by(|a, b| {
        b.taken_at
            .cmp(&a.taken_at)
            .then_with(|| b.path.cmp(&a.path))
    });
    Ok(out)
}

/// Deletes backups not selected by the policy. Returns how many were removed.
pub fn prune(dir: &Path, now: i64, policy: BackupPolicy) -> Result<usize> {
    let all = list(dir)?;
    let mut keep: BTreeSet<&Path> = all
        .iter()
        .take(policy.keep_last)
        .map(|b| b.path.as_path())
        .collect();
    let mut days_seen = BTreeSet::new();
    let horizon = now - i64::from(policy.daily_days) * DAY_MS;
    for b in all.iter().filter(|b| b.taken_at >= horizon) {
        // `all` is newest first, so the first backup seen for a day is that day's newest.
        if days_seen.insert(b.taken_at.div_euclid(DAY_MS)) {
            keep.insert(&b.path);
        }
    }
    let mut removed = 0;
    for b in &all {
        if !keep.contains(b.path.as_path()) {
            fs::remove_file(&b.path)?;
            removed += 1;
        }
    }
    Ok(removed)
}

const DAY_MS: i64 = 86_400_000;

/// Unix ms → `YYYYMMDDTHHMMSSmmmZ` (UTC). Lexicographic order equals time order.
fn format_ts(ms: i64) -> String {
    let (days, rem) = (ms.div_euclid(DAY_MS), ms.rem_euclid(DAY_MS));
    let (y, m, d) = civil_from_days(days);
    let (h, min, s, milli) = (
        rem / 3_600_000,
        rem / 60_000 % 60,
        rem / 1000 % 60,
        rem % 1000,
    );
    format!("{y:04}{m:02}{d:02}T{h:02}{min:02}{s:02}{milli:03}Z")
}

/// Inverse of [`format_ts`]; accepts an optional `-N` collision suffix.
fn parse_ts(s: &str) -> Option<i64> {
    let s = s.split_once('-').map_or(s, |(a, _)| a);
    if s.len() != 19 || s.as_bytes()[8] != b'T' || !s.ends_with('Z') {
        return None;
    }
    let n = |r: std::ops::Range<usize>| s.get(r)?.parse::<i64>().ok();
    let days = days_from_civil(n(0..4)?, n(4..6)?, n(6..8)?);
    Some(
        days * DAY_MS
            + n(9..11)? * 3_600_000
            + n(11..13)? * 60_000
            + n(13..15)? * 1000
            + n(15..18)?,
    )
}

/// Howard Hinnant's `civil_from_days`: days since 1970-01-01 → (year, month, day).
fn civil_from_days(z: i64) -> (i64, i64, i64) {
    let z = z + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z.rem_euclid(146_097);
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    (yoe + era * 400 + i64::from(m <= 2), m, d)
}

/// Howard Hinnant's `days_from_civil`.
fn days_from_civil(y: i64, m: i64, d: i64) -> i64 {
    let y = if m <= 2 { y - 1 } else { y };
    let era = y.div_euclid(400);
    let yoe = y.rem_euclid(400);
    let mp = if m > 2 { m - 3 } else { m + 9 };
    let doy = (153 * mp + 2) / 5 + d - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146_097 + doe - 719_468
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn timestamp_format_roundtrips_and_is_readable() {
        // 2026-12-04 16:45:01.123 UTC
        let ms = 1_796_402_701_123;
        assert_eq!(format_ts(ms), "20261204T164501123Z");
        assert_eq!(parse_ts("20261204T164501123Z"), Some(ms));
        assert_eq!(parse_ts("20261204T164501123Z-2"), Some(ms));
        assert_eq!(format_ts(0), "19700101T000000000Z");
        assert_eq!(parse_ts("not-a-backup"), None);
    }

    #[test]
    fn same_millisecond_backups_do_not_overwrite() {
        let dir = tempfile::tempdir().unwrap();
        let p = BackupPolicy::default();
        let a = store(dir.path(), b"a", 1_000, p).unwrap();
        let b = store(dir.path(), b"b", 1_000, p).unwrap();
        assert_ne!(a, b);
        assert_eq!(list(dir.path()).unwrap().len(), 2);
    }

    #[test]
    fn retention_keeps_last_n_plus_one_per_day() {
        let dir = tempfile::tempdir().unwrap();
        let now = 100 * DAY_MS;
        // 3 backups per day for the last 40 days.
        for day in 0..40 {
            for h in 0..3 {
                let t = now - day * DAY_MS - h * 3_600_000;
                fs::write(dir.path().join(format!("{}.rvault", format_ts(t))), b"x").unwrap();
            }
        }
        prune(
            dir.path(),
            now,
            BackupPolicy {
                keep_last: 10,
                daily_days: 30,
            },
        )
        .unwrap();
        let kept = list(dir.path()).unwrap();
        // 10 newest (days 0..3 partially) + newest of each remaining day within 30 days.
        // Days 0..=2 are fully covered by keep_last (9) plus 1 from day 3; days 4..=30 add one each.
        assert_eq!(kept.len(), 10 + (30 - 3));
        assert!(kept.iter().all(|b| b.taken_at >= now - 30 * DAY_MS));
        assert_eq!(kept[0].taken_at, now);
    }

    #[test]
    fn list_of_missing_dir_is_empty() {
        assert!(list(Path::new("definitely/not/here")).unwrap().is_empty());
    }
}
