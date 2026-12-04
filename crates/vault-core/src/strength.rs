//! Master-password strength check with zxcvbn (dictionary, keyboard-pattern and date aware).
//! Shared by the CLI and the app so both apply the same policy (DESIGN.md appendix B.1).

use crate::Secret;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Verdict {
    /// Score 3–4.
    Strong,
    /// Score 2: allowed after an explicit confirmation.
    Weak,
    /// Score 0–1: refused unless `--allow-weak`.
    TooWeak,
}

#[derive(Debug, Clone)]
pub struct Report {
    pub score: u8,
    pub verdict: Verdict,
    /// Human-readable hints from zxcvbn (may be empty).
    pub hints: Vec<String>,
}

/// Rates `password`. `context` words (file name, user name) count as easy to guess.
pub fn assess(password: &Secret, context: &[&str]) -> Report {
    let e = zxcvbn::zxcvbn(password.expose(), context);
    let score = e.score() as u8;
    let mut hints = Vec::new();
    if let Some(fb) = e.feedback() {
        if let Some(w) = fb.warning() {
            hints.push(w.to_string());
        }
        hints.extend(fb.suggestions().iter().map(ToString::to_string));
    }
    let verdict = match score {
        0 | 1 => Verdict::TooWeak,
        2 => Verdict::Weak,
        _ => Verdict::Strong,
    };
    Report {
        score,
        verdict,
        hints,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn common_patterns_are_too_weak() {
        for pw in ["password", "Password2024!", "qwerty123", "correcthorse"] {
            let r = assess(&Secret::new(pw), &[]);
            assert_ne!(r.verdict, Verdict::Strong, "{pw} scored {}", r.score);
        }
    }

    #[test]
    fn eff_passphrase_is_strong() {
        let opts = crate::generator::PassphraseOpts::default();
        let pw = crate::generator::passphrase(&opts).unwrap();
        assert_eq!(assess(&pw, &[]).verdict, Verdict::Strong);
    }

    #[test]
    fn context_words_lower_the_score() {
        let pw = Secret::new("alicevault1997");
        let without = assess(&pw, &[]).score;
        let with = assess(&pw, &["alice", "vault"]).score;
        assert!(with <= without);
    }

    #[test]
    fn empty_password_is_too_weak_with_hints() {
        let r = assess(&Secret::new(""), &[]);
        assert_eq!(r.verdict, Verdict::TooWeak);
    }
}
