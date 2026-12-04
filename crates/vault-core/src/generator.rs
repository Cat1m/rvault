//! Password and passphrase generator. All randomness comes from the OS CSPRNG and every
//! choice is uniform (rejection sampling), so the entropy estimate is honest.

use crate::{Error, Result, Secret};

const LOWER: &str = "abcdefghijklmnopqrstuvwxyz";
const UPPER: &str = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
const DIGITS: &str = "0123456789";
const SYMBOLS: &str = "!@#$%^&*()-_=+[]{};:,.<>/?~";
/// Characters easily confused when read or typed by hand.
const AMBIGUOUS: &str = "Il1O0o|`'\"";

#[derive(Debug, Clone)]
pub struct PasswordOpts {
    pub length: usize,
    pub lowercase: bool,
    pub uppercase: bool,
    pub digits: bool,
    pub symbols: bool,
    pub exclude_ambiguous: bool,
    /// Minimum characters from each enabled class.
    pub min_each_class: usize,
}

impl Default for PasswordOpts {
    fn default() -> Self {
        Self {
            length: 20,
            lowercase: true,
            uppercase: true,
            digits: true,
            symbols: true,
            exclude_ambiguous: false,
            min_each_class: 1,
        }
    }
}

/// Uniform integer in `0..n` from the OS RNG, without modulo bias.
pub fn uniform(n: u32) -> u32 {
    assert!(n > 0, "uniform(0)");
    // Largest multiple of n that fits in u32 range; values at or above it are rejected.
    let zone = u64::from(u32::MAX) + 1 - ((u64::from(u32::MAX) + 1) % u64::from(n));
    loop {
        let x = u64::from(getrandom::u32().expect("OS random number generator unavailable"));
        if x < zone {
            return (x % u64::from(n)) as u32;
        }
    }
}

fn pick(chars: &[char]) -> char {
    chars[uniform(chars.len() as u32) as usize]
}

/// Fisher-Yates shuffle driven by [`uniform`].
fn shuffle<T>(v: &mut [T]) {
    for i in (1..v.len()).rev() {
        v.swap(i, uniform(i as u32 + 1) as usize);
    }
}

fn classes(o: &PasswordOpts) -> Vec<Vec<char>> {
    [
        (o.lowercase, LOWER),
        (o.uppercase, UPPER),
        (o.digits, DIGITS),
        (o.symbols, SYMBOLS),
    ]
    .into_iter()
    .filter(|(on, _)| *on)
    .map(|(_, set)| {
        set.chars()
            .filter(|c| !(o.exclude_ambiguous && AMBIGUOUS.contains(*c)))
            .collect()
    })
    .collect()
}

/// Generates a random password honouring `min_each_class` for every enabled class.
pub fn password(o: &PasswordOpts) -> Result<Secret> {
    let classes = classes(o);
    if classes.is_empty() {
        return Err(Error::InvalidInput(
            "enable at least one character class".into(),
        ));
    }
    if o.length == 0 || o.length > 1024 {
        return Err(Error::InvalidInput("length must be 1..=1024".into()));
    }
    if o.min_each_class * classes.len() > o.length {
        return Err(Error::InvalidInput(
            "length too short for min_each_class".into(),
        ));
    }
    let union: Vec<char> = classes.concat();
    let mut out: Vec<char> = Vec::with_capacity(o.length);
    for class in &classes {
        out.extend((0..o.min_each_class).map(|_| pick(class)));
    }
    while out.len() < o.length {
        out.push(pick(&union));
    }
    shuffle(&mut out);
    let s = Secret::new(out.iter().collect::<String>());
    zeroize::Zeroize::zeroize(&mut out);
    Ok(s)
}

/// Upper-bound entropy estimate: `length × log2(alphabet)`. Slightly optimistic when
/// `min_each_class` > 0, which is the usual convention for password meters.
pub fn password_entropy_bits(o: &PasswordOpts) -> f64 {
    let n: usize = classes(o).iter().map(Vec::len).sum();
    if n == 0 {
        0.0
    } else {
        o.length as f64 * (n as f64).log2()
    }
}

#[derive(Debug, Clone)]
pub struct PassphraseOpts {
    pub words: usize,
    pub separator: String,
    /// Capitalize every word. Adds no entropy (it is predictable) but satisfies picky sites.
    pub capitalize: bool,
    /// Append one random digit to one random word.
    pub add_digit: bool,
}

impl Default for PassphraseOpts {
    fn default() -> Self {
        Self {
            words: 6,
            separator: "-".into(),
            capitalize: false,
            add_digit: false,
        }
    }
}

/// The EFF large wordlist (7776 words), parsed once from the embedded file.
pub fn wordlist() -> &'static [&'static str] {
    static WORDS: std::sync::OnceLock<Vec<&'static str>> = std::sync::OnceLock::new();
    WORDS.get_or_init(|| parse_wordlist(include_str!("wordlist/eff_large.txt")))
}

/// Parses "11111<TAB>abacus" lines. Uses `lines()`, not `split('\n')`: it also strips the '\r'
/// left when git checks the file out with CRLF endings (core.autocrlf on Windows).
fn parse_wordlist(text: &str) -> Vec<&str> {
    text.lines()
        .filter_map(|l| l.split('\t').nth(1))
        .filter(|w| !w.is_empty())
        .collect()
}

/// Diceware-style passphrase from the EFF large wordlist.
pub fn passphrase(o: &PassphraseOpts) -> Result<Secret> {
    if !(1..=64).contains(&o.words) {
        return Err(Error::InvalidInput("words must be 1..=64".into()));
    }
    let list = wordlist();
    let mut words: Vec<String> = (0..o.words)
        .map(|_| {
            let w = list[uniform(list.len() as u32) as usize];
            if o.capitalize {
                capitalize(w)
            } else {
                w.to_owned()
            }
        })
        .collect();
    if o.add_digit {
        let i = uniform(o.words as u32) as usize;
        words[i].push(char::from(b'0' + uniform(10) as u8));
    }
    let s = Secret::new(words.join(&o.separator));
    zeroize::Zeroize::zeroize(&mut words);
    Ok(s)
}

fn capitalize(w: &str) -> String {
    let mut c = w.chars();
    c.next().map_or_else(String::new, |f| {
        f.to_ascii_uppercase().to_string() + c.as_str()
    })
}

/// Exact entropy: `words × log2(7776)`, plus `log2(10 × words)` with `add_digit`.
pub fn passphrase_entropy_bits(o: &PassphraseOpts) -> f64 {
    let words = o.words as f64 * (wordlist().len() as f64).log2();
    if o.add_digit && o.words > 0 {
        words + (10.0 * o.words as f64).log2()
    } else {
        words
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn count(s: &str, set: &str) -> usize {
        s.chars().filter(|c| set.contains(*c)).count()
    }

    #[test]
    fn length_and_min_each_class_always_hold() {
        let o = PasswordOpts {
            length: 8,
            min_each_class: 2,
            ..Default::default()
        };
        for _ in 0..2_000 {
            let p = password(&o).unwrap();
            let p = p.expose();
            assert_eq!(p.chars().count(), 8);
            for set in [LOWER, UPPER, DIGITS, SYMBOLS] {
                assert!(count(p, set) >= 2, "{set} in {p}");
            }
        }
    }

    #[test]
    fn exclude_ambiguous_removes_lookalikes() {
        let o = PasswordOpts {
            length: 200,
            exclude_ambiguous: true,
            ..Default::default()
        };
        let p = password(&o).unwrap();
        assert_eq!(count(p.expose(), AMBIGUOUS), 0);
    }

    #[test]
    fn disabled_classes_never_appear() {
        let o = PasswordOpts {
            length: 200,
            symbols: false,
            digits: false,
            ..Default::default()
        };
        let p = password(&o).unwrap();
        assert_eq!(count(p.expose(), DIGITS) + count(p.expose(), SYMBOLS), 0);
    }

    #[test]
    fn impossible_options_are_errors() {
        let none = PasswordOpts {
            lowercase: false,
            uppercase: false,
            digits: false,
            symbols: false,
            ..Default::default()
        };
        assert!(password(&none).is_err());
        assert!(
            password(&PasswordOpts {
                length: 3,
                min_each_class: 1,
                ..Default::default()
            })
            .is_err()
        );
        assert!(
            password(&PasswordOpts {
                length: 0,
                ..Default::default()
            })
            .is_err()
        );
    }

    /// Rough chi-square on 100k lowercase characters: 25 degrees of freedom, p≈1e-8 at 80.
    #[test]
    fn character_distribution_is_roughly_uniform() {
        let o = PasswordOpts {
            length: 1000,
            uppercase: false,
            digits: false,
            symbols: false,
            min_each_class: 0,
            ..Default::default()
        };
        let mut counts = [0f64; 26];
        for _ in 0..100 {
            for c in password(&o).unwrap().expose().bytes() {
                counts[usize::from(c - b'a')] += 1.0;
            }
        }
        let expected = 100_000.0 / 26.0;
        let chi2: f64 = counts
            .iter()
            .map(|c| (c - expected).powi(2) / expected)
            .sum();
        assert!(chi2 < 80.0, "chi2 = {chi2}");
    }

    #[test]
    fn uniform_covers_whole_range_and_handles_n_1() {
        assert_eq!(uniform(1), 0);
        let mut seen = [false; 7];
        for _ in 0..1_000 {
            seen[uniform(7) as usize] = true;
        }
        assert!(seen.iter().all(|s| *s));
    }

    #[test]
    fn entropy_matches_formula() {
        let o = PasswordOpts {
            length: 10,
            uppercase: false,
            symbols: false,
            ..Default::default()
        };
        assert!((password_entropy_bits(&o) - 10.0 * 36f64.log2()).abs() < 1e-9);
    }

    #[test]
    fn wordlist_is_the_eff_large_list() {
        let w = wordlist();
        assert_eq!(w.len(), 7776);
        assert_eq!((w[0], w[7775]), ("abacus", "zoom"));
        assert!(
            w.iter()
                .all(|x| !x.is_empty() && x.bytes().all(|b| b.is_ascii_lowercase() || b == b'-'))
        );
    }

    #[test]
    fn passphrase_has_requested_words_from_the_list() {
        let o = PassphraseOpts {
            words: 7,
            separator: " ".into(),
            ..Default::default()
        };
        let p = passphrase(&o).unwrap();
        let parts: Vec<&str> = p.expose().split(' ').collect();
        assert_eq!(parts.len(), 7);
        assert!(parts.iter().all(|w| wordlist().contains(w)), "{parts:?}");
    }

    #[test]
    fn capitalize_and_add_digit() {
        let o = PassphraseOpts {
            words: 4,
            separator: ".".into(),
            capitalize: true,
            add_digit: true,
        };
        for _ in 0..200 {
            let p = passphrase(&o).unwrap();
            let parts: Vec<&str> = p.expose().split('.').collect();
            assert_eq!(parts.len(), 4);
            assert!(
                parts
                    .iter()
                    .all(|w| w.starts_with(|c: char| c.is_ascii_uppercase()))
            );
            assert_eq!(p.expose().chars().filter(char::is_ascii_digit).count(), 1);
        }
    }

    #[test]
    fn passphrase_entropy_matches_diceware_math() {
        let six = PassphraseOpts::default();
        assert!((passphrase_entropy_bits(&six) - 6.0 * 7776f64.log2()).abs() < 1e-9);
        assert!(passphrase_entropy_bits(&six) > 77.5);
        let capped = PassphraseOpts {
            capitalize: true,
            ..PassphraseOpts::default()
        };
        assert_eq!(
            passphrase_entropy_bits(&capped),
            passphrase_entropy_bits(&six)
        );
        let digit = PassphraseOpts {
            add_digit: true,
            ..PassphraseOpts::default()
        };
        assert!(
            (passphrase_entropy_bits(&digit) - passphrase_entropy_bits(&six) - 60f64.log2()).abs()
                < 1e-9
        );
    }

    #[test]
    fn wordlist_parsing_survives_crlf_checkout() {
        assert_eq!(
            parse_wordlist("11111\tabacus\r\n11112\tabdomen\r\n"),
            ["abacus", "abdomen"]
        );
    }

    #[test]
    fn passphrase_rejects_bad_word_counts() {
        assert!(
            passphrase(&PassphraseOpts {
                words: 0,
                ..Default::default()
            })
            .is_err()
        );
        assert!(
            passphrase(&PassphraseOpts {
                words: 65,
                ..Default::default()
            })
            .is_err()
        );
    }
}
