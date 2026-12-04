//! Crash-safe file replacement (DESIGN.md §7.1): write a temp file next to the target,
//! fsync, read back and verify, then rename over the target. Any failure leaves the
//! original untouched and removes the temp file.

use std::fs::{self, OpenOptions};
use std::io::{self, Write};
use std::path::{Path, PathBuf};

use crate::Result;

/// Steps where tests can inject a failure.
#[cfg(test)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum Step {
    Create,
    Write,
    Sync,
    Verify,
    Rename,
}

#[cfg(test)]
thread_local! {
    pub(crate) static FAIL_AT: std::cell::Cell<Option<Step>> = const { std::cell::Cell::new(None) };
}

#[cfg(test)]
fn fail_point(step: Step) -> io::Result<()> {
    if FAIL_AT.with(|f| f.get()) == Some(step) {
        return Err(io::Error::other(format!("injected failure at {step:?}")));
    }
    Ok(())
}

#[cfg(not(test))]
macro_rules! fail_point {
    ($step:ident) => {
        Ok::<(), io::Error>(())
    };
}
#[cfg(test)]
macro_rules! fail_point {
    ($step:ident) => {
        fail_point(Step::$step)
    };
}

/// Atomically replaces `target` with `bytes`. `verify` receives the bytes read back from the
/// temp file and must return an error if they are not what was meant to be written.
pub fn write_atomic(
    target: &Path,
    bytes: &[u8],
    verify: impl Fn(&[u8]) -> Result<()>,
) -> Result<()> {
    let tmp = temp_path(target);
    let result = write_and_swap(&tmp, target, bytes, verify);
    if result.is_err() {
        let _ = fs::remove_file(&tmp);
    }
    result
}

fn write_and_swap(
    tmp: &Path,
    target: &Path,
    bytes: &[u8],
    verify: impl Fn(&[u8]) -> Result<()>,
) -> Result<()> {
    fail_point!(Create)?;
    let mut f = OpenOptions::new().write(true).create_new(true).open(tmp)?;
    fail_point!(Write)?;
    f.write_all(bytes)?;
    f.flush()?;
    fail_point!(Sync)?;
    f.sync_all()?;
    drop(f);
    fail_point!(Verify)?;
    let back = fs::read(tmp)?;
    if back != bytes {
        return Err(io::Error::other("read-back mismatch after write").into());
    }
    verify(&back)?;
    fail_point!(Rename)?;
    rename_with_retry(tmp, target)?;
    sync_parent_dir(target)?;
    Ok(())
}

/// `.<name>.tmp-<random>` in the target's own directory, so the rename stays on one filesystem
/// and sync clients ignore it (leading dot).
fn temp_path(target: &Path) -> PathBuf {
    let name = target
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_default();
    let rand: [u8; 4] = crate::crypto::random_bytes();
    target.with_file_name(format!(
        ".{name}.tmp-{}",
        data_encoding::HEXLOWER.encode(&rand)
    ))
}

/// On Windows, rename fails with "access denied" while another process (a sync client,
/// an antivirus) briefly holds the target open. Retry a few times before giving up.
fn rename_with_retry(from: &Path, to: &Path) -> io::Result<()> {
    let mut delay = std::time::Duration::from_millis(50);
    for attempt in 0..5 {
        match fs::rename(from, to) {
            Err(e) if e.kind() == io::ErrorKind::PermissionDenied && attempt < 4 => {
                std::thread::sleep(delay);
                delay *= 2;
            }
            other => return other,
        }
    }
    unreachable!("loop returns on the last attempt")
}

#[cfg(unix)]
fn sync_parent_dir(target: &Path) -> io::Result<()> {
    match target.parent() {
        Some(dir) if !dir.as_os_str().is_empty() => fs::File::open(dir)?.sync_all(),
        _ => Ok(()),
    }
}

/// Windows has no portable way to fsync a directory; NTFS journals the rename itself.
#[cfg(not(unix))]
fn sync_parent_dir(_target: &Path) -> io::Result<()> {
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::Error;

    fn leftovers(dir: &Path) -> Vec<String> {
        fs::read_dir(dir)
            .unwrap()
            .map(|e| e.unwrap().file_name().to_string_lossy().into_owned())
            .filter(|n| n.contains(".tmp-"))
            .collect()
    }

    #[test]
    fn replaces_file_contents() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("v.rvault");
        fs::write(&p, b"old").unwrap();
        write_atomic(&p, b"new", |_| Ok(())).unwrap();
        assert_eq!(fs::read(&p).unwrap(), b"new");
        assert!(leftovers(dir.path()).is_empty());
    }

    /// Inject a failure at every step: the original must be intact and no temp file left.
    #[test]
    fn failure_at_any_step_keeps_original_and_cleans_up() {
        for step in [
            Step::Create,
            Step::Write,
            Step::Sync,
            Step::Verify,
            Step::Rename,
        ] {
            let dir = tempfile::tempdir().unwrap();
            let p = dir.path().join("v.rvault");
            fs::write(&p, b"original").unwrap();
            FAIL_AT.with(|f| f.set(Some(step)));
            let r = write_atomic(&p, b"new", |_| Ok(()));
            FAIL_AT.with(|f| f.set(None));
            assert!(r.is_err(), "{step:?}");
            assert_eq!(fs::read(&p).unwrap(), b"original", "{step:?}");
            assert!(leftovers(dir.path()).is_empty(), "{step:?}");
        }
    }

    #[test]
    fn failed_verification_keeps_original() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("v.rvault");
        fs::write(&p, b"original").unwrap();
        let r = write_atomic(&p, b"new", |_| Err(Error::WrongPasswordOrCorrupted));
        assert!(matches!(r, Err(Error::WrongPasswordOrCorrupted)));
        assert_eq!(fs::read(&p).unwrap(), b"original");
        assert!(leftovers(dir.path()).is_empty());
    }
}
