//! Copy a secret and clear it later (DESIGN.md §9.2).
//!
//! The parent `rvault` process spawns a detached copy of itself (`rvault __clip --secs N`) and sends
//! the secret over the child's **stdin**: argv and environment are visible to other processes.
//! The child owns the clipboard (on Linux the content vanishes when its owner exits), reports
//! "ok", waits, then clears the clipboard only if it still holds the secret.

use std::io::{BufRead, BufReader, Read, Write};
use std::process::{Command, Stdio};
use std::time::Duration;

use anyhow::{Context, Result, bail};
use zeroize::Zeroizing;

/// What the clear-later logic needs from a clipboard; faked in tests.
pub trait Clip {
    fn get(&mut self) -> Option<String>;
    fn clear(&mut self) -> Result<()>;
}

/// Clears the clipboard if it still holds `secret`. Returns whether it cleared.
/// If the user copied something else meanwhile, that is left alone.
pub fn clear_if_unchanged(cb: &mut impl Clip, secret: &str) -> Result<bool> {
    match cb.get() {
        Some(current) if current == secret => {
            cb.clear()?;
            Ok(true)
        }
        _ => Ok(false),
    }
}

/// The real OS clipboard.
struct Os(arboard::Clipboard);

impl Os {
    fn new() -> Result<Self> {
        Ok(Self(
            arboard::Clipboard::new().context("no clipboard available")?,
        ))
    }

    /// Sets text marked as sensitive so clipboard history/sync tools skip it where the OS allows.
    fn set_secret(&mut self, text: &str) -> Result<()> {
        let set = self.0.set();
        #[cfg(windows)]
        let set = {
            use arboard::SetExtWindows;
            set.exclude_from_monitoring()
        };
        #[cfg(target_os = "macos")]
        let set = {
            use arboard::SetExtApple;
            set.exclude_from_history()
        };
        #[cfg(all(unix, not(target_os = "macos")))]
        let set = {
            use arboard::SetExtLinux;
            set.exclude_from_history()
        };
        set.text(text).context("could not write to the clipboard")
    }
}

impl Clip for Os {
    fn get(&mut self) -> Option<String> {
        self.0.get_text().ok()
    }
    fn clear(&mut self) -> Result<()> {
        // Overwrite rather than only clear(): some Windows clipboard viewers keep the last text.
        self.0
            .set_text(String::new())
            .context("could not clear the clipboard")
    }
}

/// Copies `secret` and arranges for it to be cleared after `secs` seconds.
/// Returns once the helper confirms the clipboard holds the secret.
pub fn copy_and_clear_later(secret: &str, secs: u64) -> Result<()> {
    let exe = std::env::current_exe().context("cannot find own executable")?;
    let mut cmd = Command::new(exe);
    cmd.args(["__clip", "--secs", &secs.to_string()])
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null());
    detach(&mut cmd);
    let mut child = cmd.spawn().context("cannot start the clipboard helper")?;
    {
        let mut stdin = child.stdin.take().context("helper stdin")?;
        stdin.write_all(secret.as_bytes())?;
    } // dropping stdin sends EOF
    let mut line = String::new();
    BufReader::new(child.stdout.take().context("helper stdout")?).read_line(&mut line)?;
    if line.trim_end() != "ok" {
        bail!(
            "clipboard unavailable{}; use --show to print instead",
            line.trim_end()
                .strip_prefix("err:")
                .map(|e| format!(" ({})", e.trim()))
                .unwrap_or_default()
        );
    }
    Ok(())
}

/// Lets the helper outlive this process and the terminal it was started from.
#[cfg(windows)]
fn detach(cmd: &mut Command) {
    use std::os::windows::process::CommandExt;
    const DETACHED_PROCESS: u32 = 0x0000_0008;
    const CREATE_NEW_PROCESS_GROUP: u32 = 0x0000_0200;
    cmd.creation_flags(DETACHED_PROCESS | CREATE_NEW_PROCESS_GROUP);
}

#[cfg(unix)]
fn detach(cmd: &mut Command) {
    use std::os::unix::process::CommandExt;
    // Own process group: Ctrl-C in the terminal and the terminal's hang-up do not reach it.
    cmd.process_group(0);
}

/// Body of the hidden `rvault __clip` subcommand.
pub fn run_helper(secs: u64) -> Result<()> {
    let mut secret = Zeroizing::new(String::new());
    std::io::stdin().read_to_string(&mut secret)?;
    let mut out = std::io::stdout();
    let mut cb = match Os::new().and_then(|mut cb| cb.set_secret(&secret).map(|()| cb)) {
        Ok(cb) => cb,
        Err(e) => {
            let _ = writeln!(out, "err: {e:#}");
            return Err(e);
        }
    };
    writeln!(out, "ok")?;
    out.flush()?;
    // Keeping `cb` alive keeps serving the selection on X11/Wayland.
    std::thread::sleep(Duration::from_secs(secs));
    clear_if_unchanged(&mut cb, &secret)?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    struct Fake(Option<String>);
    impl Clip for Fake {
        fn get(&mut self) -> Option<String> {
            self.0.clone()
        }
        fn clear(&mut self) -> Result<()> {
            self.0 = None;
            Ok(())
        }
    }

    #[test]
    fn clears_when_still_holding_the_secret() {
        let mut cb = Fake(Some("pw".into()));
        assert!(clear_if_unchanged(&mut cb, "pw").unwrap());
        assert_eq!(cb.0, None);
    }

    #[test]
    fn leaves_something_the_user_copied_later() {
        let mut cb = Fake(Some("a link I copied".into()));
        assert!(!clear_if_unchanged(&mut cb, "pw").unwrap());
        assert_eq!(cb.0.as_deref(), Some("a link I copied"));
    }

    #[test]
    fn empty_clipboard_is_left_alone() {
        let mut cb = Fake(None);
        assert!(!clear_if_unchanged(&mut cb, "pw").unwrap());
    }
}
