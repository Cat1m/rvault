//! All user input. Prompts go to stderr so stdout stays clean for pipes.
//!
//! When stdin is not a terminal, every answer (and, with `--password-stdin`, every secret) is the
//! next line of stdin. That makes each interactive flow scriptable and testable.

use std::io::{BufRead, IsTerminal, Write};

use anyhow::{Context, Result, bail};
use vault_core::Secret;

const NO_CONSOLE_HELP: &str = "Use PowerShell or Windows Terminal, run `winpty rvault …` in Git Bash, \
     or pass the password on stdin with --password-stdin.";

/// Why a hidden console prompt cannot work here, if it cannot. Checked before calling rpassword
/// because on Windows it otherwise waits forever on a console nobody can type into.
pub fn console_unavailable(
    stdin_tty: bool,
    stderr_tty: bool,
    term_program: &str,
) -> Option<&'static str> {
    if term_program.eq_ignore_ascii_case("mintty") {
        Some("mintty (Git Bash's own window) has no Windows console for hidden input.")
    } else if !stdin_tty && !stderr_tty {
        Some("no terminal is attached, so nobody can type the master password.")
    } else {
        None
    }
}

pub struct Prompter<R: BufRead> {
    input: R,
    /// Secrets come from `input` instead of the console.
    password_stdin: bool,
    /// `input` is a terminal: show prompts and allow menus.
    interactive: bool,
}

impl Prompter<std::io::StdinLock<'static>> {
    pub fn from_stdin(password_stdin: bool) -> Self {
        let stdin = std::io::stdin();
        let interactive = stdin.is_terminal();
        Self {
            input: stdin.lock(),
            password_stdin,
            interactive,
        }
    }
}

impl<R: BufRead> Prompter<R> {
    #[cfg(test)]
    pub fn scripted(input: R) -> Self {
        Self {
            input,
            password_stdin: true,
            interactive: false,
        }
    }

    fn next_line(&mut self) -> Result<String> {
        let mut line = String::new();
        if self.input.read_line(&mut line)? == 0 {
            bail!("input ended while waiting for an answer");
        }
        while line.ends_with(['\n', '\r']) {
            line.pop();
        }
        // Windows PowerShell 5.1 with a UTF-8 $OutputEncoding prefixes piped text with a BOM.
        if let Some(rest) = line.strip_prefix('\u{feff}') {
            line = rest.to_owned();
        }
        Ok(line)
    }

    /// Hidden input: console via rpassword, or the next stdin line with `--password-stdin`.
    pub fn secret(&mut self, label: &str) -> Result<Secret> {
        if self.password_stdin {
            let line = zeroize::Zeroizing::new(self.next_line()?);
            return Ok(Secret::new(line.as_str()));
        }
        let term_program = std::env::var("TERM_PROGRAM").unwrap_or_default();
        if let Some(why) = console_unavailable(
            std::io::stdin().is_terminal(),
            std::io::stderr().is_terminal(),
            &term_program,
        ) {
            bail!("{why}\n{NO_CONSOLE_HELP}");
        }
        let pw = rpassword::prompt_password(format!("{label}: ")).map_err(|e| {
            anyhow::anyhow!("cannot read a hidden password ({e}).\n{NO_CONSOLE_HELP}")
        })?;
        Ok(Secret::new(zeroize::Zeroizing::new(pw).as_str()))
    }

    /// Asks twice and insists on a match (for new master passwords).
    pub fn new_secret(&mut self, label: &str) -> Result<Secret> {
        let first = self.secret(label)?;
        if self.password_stdin {
            return Ok(first);
        }
        let again = self.secret("Repeat to confirm")?;
        if first != again {
            bail!("the two passwords do not match");
        }
        Ok(first)
    }

    /// Visible one-line answer. `default` is returned for an empty answer.
    pub fn line(&mut self, label: &str, default: Option<&str>) -> Result<String> {
        if self.interactive {
            match default {
                Some(d) if !d.is_empty() => eprint!("{label} [{d}]: "),
                _ => eprint!("{label}: "),
            }
            std::io::stderr().flush()?;
        }
        let answer = self.next_line()?;
        Ok(if answer.is_empty() {
            default.unwrap_or_default().to_owned()
        } else {
            answer
        })
    }

    /// Yes/no question, "no" unless the answer starts with y.
    pub fn confirm(&mut self, question: &str) -> Result<bool> {
        let a = self
            .line(&format!("{question} [y/N]"), None)
            .context("no confirmation given")?;
        Ok(matches!(a.trim().to_lowercase().as_str(), "y" | "yes"))
    }

    /// Numbered menu. Returns `None` when not interactive, so callers never guess for the user.
    pub fn choose(&mut self, title: &str, items: &[String]) -> Result<Option<usize>> {
        if !self.interactive {
            return Ok(None);
        }
        eprintln!("{title}");
        for (i, it) in items.iter().enumerate() {
            eprintln!("  {}) {it}", i + 1);
        }
        let a = self.line("Number (empty to cancel)", None)?;
        if a.trim().is_empty() {
            return Ok(None);
        }
        match a.trim().parse::<usize>() {
            Ok(n) if (1..=items.len()).contains(&n) => Ok(Some(n - 1)),
            _ => bail!("not a number between 1 and {}", items.len()),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Cursor;

    #[test]
    fn scripted_secrets_and_answers_are_consecutive_lines() {
        let mut p = Prompter::scripted(Cursor::new("s3cret\r\nMy title\n\ny\n"));
        assert_eq!(p.secret("pw").unwrap().expose(), "s3cret");
        assert_eq!(p.line("Title", None).unwrap(), "My title");
        assert_eq!(
            p.line("User", Some("alice")).unwrap(),
            "alice",
            "empty answer keeps default"
        );
        assert!(p.confirm("Delete?").unwrap());
    }

    /// Windows PowerShell 5.1 with a UTF-8 `$OutputEncoding` prefixes piped text with a BOM.
    /// Without stripping it, the master password is wrong and nothing says why.
    #[test]
    fn utf8_bom_from_powershell_pipe_is_ignored() {
        let mut p = Prompter::scripted(Cursor::new(b"\xef\xbb\xbfs3cret\r\nnext\n".to_vec()));
        assert_eq!(p.secret("pw").unwrap().expose(), "s3cret");
        assert_eq!(p.line("x", None).unwrap(), "next");
    }

    #[test]
    fn hidden_prompt_needs_someone_to_see_and_answer_it() {
        assert_eq!(console_unavailable(true, true, ""), None, "normal terminal");
        assert_eq!(
            console_unavailable(false, true, ""),
            None,
            "stdin piped, console still usable"
        );
        assert!(
            console_unavailable(false, false, "").is_some(),
            "no terminal at all (cron, CI)"
        );
    }

    /// mintty (Git Bash's own window) is not a Windows console: rpassword would wait forever.
    #[test]
    fn mintty_is_refused_up_front() {
        assert!(console_unavailable(true, true, "mintty").is_some());
    }

    #[test]
    fn running_out_of_input_is_an_error_not_a_hang() {
        let mut p = Prompter::scripted(Cursor::new(""));
        assert!(p.secret("pw").is_err());
    }

    #[test]
    fn confirm_defaults_to_no() {
        let mut p = Prompter::scripted(Cursor::new("\nnope\n"));
        assert!(!p.confirm("a").unwrap());
        assert!(!p.confirm("b").unwrap());
    }

    #[test]
    fn menus_are_never_answered_when_not_interactive() {
        let mut p = Prompter::scripted(Cursor::new("1\n"));
        assert_eq!(p.choose("pick", &["a".into(), "b".into()]).unwrap(), None);
    }
}
