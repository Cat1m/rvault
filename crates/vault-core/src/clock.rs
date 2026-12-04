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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normal_clock_uses_now() {
        assert_eq!(next_modified(1_000, 5_000), 5_000);
    }

    #[test]
    fn clock_moved_backwards_still_increases() {
        assert_eq!(next_modified(5_000, 1_000), 5_001);
        assert_eq!(next_modified(5_000, 5_000), 5_001);
    }
}
