//! Monotonic modification timestamps (DESIGN.md §5.1).

/// Current wall-clock time in Unix milliseconds (UTC).
pub fn now_ms() -> i64 {
    let d = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default();
    i64::try_from(d.as_millis()).unwrap_or(i64::MAX)
}

/// Next `modified_at` for an entry: never goes backwards even if the device clock does,
/// so a local edit always beats the version it was made from.
pub fn next_modified(previous: i64, now: i64) -> i64 {
    now.max(previous.saturating_add(1))
}

/// Unix ms → `2026-12-04 16:45 UTC`, for display.
pub fn format_utc(ms: i64) -> String {
    let (y, m, d) = civil_from_days(ms.div_euclid(86_400_000));
    let rem = ms.rem_euclid(86_400_000);
    format!(
        "{y:04}-{m:02}-{d:02} {:02}:{:02} UTC",
        rem / 3_600_000,
        rem / 60_000 % 60
    )
}

/// Howard Hinnant's `civil_from_days`: days since 1970-01-01 → (year, month, day).
pub fn civil_from_days(z: i64) -> (i64, i64, i64) {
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
pub fn days_from_civil(y: i64, m: i64, d: i64) -> i64 {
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
    fn normal_clock_uses_now() {
        assert_eq!(next_modified(1_000, 5_000), 5_000);
    }

    #[test]
    fn format_utc_is_readable() {
        assert_eq!(format_utc(1_796_402_701_123), "2026-12-04 16:45 UTC");
        assert_eq!(format_utc(0), "1970-01-01 00:00 UTC");
    }

    #[test]
    fn clock_moved_backwards_still_increases() {
        assert_eq!(next_modified(5_000, 1_000), 5_001);
        assert_eq!(next_modified(5_000, 5_000), 5_001);
    }
}
