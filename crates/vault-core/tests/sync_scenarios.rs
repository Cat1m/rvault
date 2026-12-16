//! Two "devices" sharing one vault file through a sync folder (DESIGN.md §6, §13).
#![allow(clippy::unwrap_used)] // panicking on failure is the point of a test

use std::fs;
use std::path::{Path, PathBuf};
use std::time::Duration;

use vault_core::{
    Credential, DeviceId, EntryDraft, EntryPatch, Error, Filter, KdfParams, Options, Secret,
    UnlockedVault,
};

struct Folder {
    dir: tempfile::TempDir,
    vault: PathBuf,
    opts: Options,
}

fn folder() -> Folder {
    let dir = tempfile::tempdir().unwrap();
    // Template for devices not opened through `open()`; each named device gets its own mirror there.
    let opts = Options {
        backup_root: Some(dir.path().join("local-backups")),
        mirror_root: Some(dir.path().join("devices").join("other").join("mirror")),
        lock_timeout: Duration::ZERO,
        ..Default::default()
    };
    let vault = dir.path().join("sync").join("vault.rvault");
    fs::create_dir_all(vault.parent().unwrap()).unwrap();
    Folder { dir, vault, opts }
}

impl Folder {
    fn root(&self) -> &Path {
        self.dir.path()
    }
}

fn pw() -> Secret {
    Secret::new("correct horse battery staple")
}

/// Opens as `device`, with that device's own mirror: devices never share local data.
fn open(f: &Folder, device: &str) -> UnlockedVault {
    let mut opts = f.opts.clone();
    opts.mirror_root = Some(f.root().join("devices").join(device).join("mirror"));
    UnlockedVault::open(
        &f.vault,
        Credential::Password(&pw()),
        DeviceId(device.into()),
        opts,
    )
    .unwrap()
}

fn titles(v: &UnlockedVault) -> Vec<String> {
    v.list(&Filter::default())
        .into_iter()
        .map(|s| s.title)
        .collect()
}

fn draft(title: &str) -> EntryDraft {
    EntryDraft {
        title: title.into(),
        password: Some("p".into()),
        ..Default::default()
    }
}

/// Lets the millisecond clock move on so "later" edits really are later.
fn tick() {
    std::thread::sleep(Duration::from_millis(3));
}

fn setup_with_x_and_y() -> (Folder, uuid::Uuid, uuid::Uuid) {
    let f = folder();
    let mut v = UnlockedVault::create(
        &f.vault,
        &pw(),
        KdfParams::MIN,
        DeviceId("init".into()),
        f.opts.clone(),
    )
    .unwrap();
    let x = v.add(draft("X"));
    let y = v.add(draft("Y"));
    v.save().unwrap();
    (f, x, y)
}

#[test]
fn two_devices_edit_different_entries_both_survive() {
    let (f, x, y) = setup_with_x_and_y();
    let mut phone = open(&f, "phone");
    let mut laptop = open(&f, "laptop");

    laptop
        .update(
            x,
            EntryPatch {
                title: Some("X by laptop".into()),
                ..Default::default()
            },
        )
        .unwrap();
    assert!(!laptop.save().unwrap().merged_from_disk);

    phone
        .update(
            y,
            EntryPatch {
                title: Some("Y by phone".into()),
                ..Default::default()
            },
        )
        .unwrap();
    let report = phone.save().unwrap();
    assert!(report.merged_from_disk);
    assert_eq!(report.entries_changed, 1);

    assert_eq!(titles(&open(&f, "check")), ["X by laptop", "Y by phone"]);
}

#[test]
fn concurrent_edits_of_same_entry_later_wins_and_keeps_password_history() {
    let (f, x, _) = setup_with_x_and_y();
    let mut phone = open(&f, "phone");
    let mut laptop = open(&f, "laptop");
    let set = |p: &str| EntryPatch {
        password: Some(Some(p.into())),
        ..Default::default()
    };

    laptop.update(x, set("from-laptop")).unwrap();
    tick();
    phone.update(x, set("from-phone")).unwrap();
    phone.save().unwrap();
    laptop.save().unwrap();

    let v = open(&f, "check");
    let e = v.get(x).unwrap();
    assert_eq!(e.password.as_ref().unwrap().expose(), "from-phone");
    assert!(
        e.password_history
            .iter()
            .any(|h| h.password.expose() == "from-laptop")
    );
}

#[test]
fn delete_on_one_device_propagates() {
    let (f, x, _) = setup_with_x_and_y();
    let mut phone = open(&f, "phone");
    let mut laptop = open(&f, "laptop");
    tick();
    laptop.delete(x).unwrap();
    laptop.save().unwrap();
    phone.add(draft("Z"));
    phone.save().unwrap();
    assert_eq!(titles(&open(&f, "check")), ["Y", "Z"]);
}

#[test]
fn password_changed_on_other_device_is_not_reverted() {
    let (f, _, _) = setup_with_x_and_y();
    let mut phone = open(&f, "phone");
    let mut laptop = open(&f, "laptop");

    laptop
        .change_password(&Secret::new("new password"), None)
        .unwrap();
    phone.add(draft("Z"));
    phone.save().unwrap();

    let new = Secret::new("new password");
    let v = UnlockedVault::open(
        &f.vault,
        Credential::Password(&new),
        DeviceId("c".into()),
        f.opts.clone(),
    )
    .unwrap();
    assert_eq!(titles(&v), ["X", "Y", "Z"]);
    let old = UnlockedVault::open(
        &f.vault,
        Credential::Password(&pw()),
        DeviceId("c".into()),
        f.opts.clone(),
    );
    assert!(matches!(old, Err(Error::WrongPasswordOrCorrupted)));
}

#[test]
fn open_with_key_needs_no_password() {
    let (f, _, _) = setup_with_x_and_y();
    let key = open(&f, "phone").vault_key().clone();
    let v = UnlockedVault::open(
        &f.vault,
        Credential::Key(&key),
        DeviceId("bio".into()),
        f.opts.clone(),
    )
    .unwrap();
    assert_eq!(titles(&v), ["X", "Y"]);
}

#[test]
fn reload_picks_up_other_device_without_writing() {
    let (f, _, _) = setup_with_x_and_y();
    let mut phone = open(&f, "phone");
    let mut laptop = open(&f, "laptop");
    laptop.add(draft("Z"));
    laptop.save().unwrap();
    let before = fs::read(&f.vault).unwrap();
    phone.reload().unwrap();
    assert_eq!(titles(&phone), ["X", "Y", "Z"]);
    assert_eq!(fs::read(&f.vault).unwrap(), before);
    assert!(
        !phone.save().unwrap().merged_from_disk,
        "already merged by reload"
    );
}

fn copy_as(f: &Folder, name: &str) -> PathBuf {
    let p = f.vault.with_file_name(name);
    fs::copy(&f.vault, &p).unwrap();
    p
}

#[test]
fn conflict_copy_is_found_merged_and_left_in_place() {
    let (f, _, _) = setup_with_x_and_y();
    // Simulate Dropbox: the phone's version arrives as a conflicted copy.
    let mut phone = open(&f, "phone");
    phone.add(draft("only in conflict copy"));
    phone.save().unwrap();
    let conflict = copy_as(&f, "vault (phone's conflicted copy 2026-12-04).rvault");
    // Meanwhile the main file is restored to a version without that entry, edited by the laptop.
    let mut laptop = open(&f, "laptop");
    laptop
        .delete(
            laptop.list(&Filter {
                query: Some("only in".into()),
                ..Default::default()
            })[0]
                .id,
        )
        .ok();
    laptop.save().unwrap();
    // An unrelated vault with a matching name must be ignored.
    let other = folder();
    UnlockedVault::create(
        &other.vault,
        &pw(),
        KdfParams::MIN,
        DeviceId("o".into()),
        other.opts.clone(),
    )
    .unwrap();
    fs::copy(&other.vault, f.vault.with_file_name("vault (1).rvault")).unwrap();

    let mut v = open(&f, "laptop");
    assert_eq!(
        v.find_conflict_copies().unwrap(),
        std::slice::from_ref(&conflict)
    );
    let report = v
        .merge_file(&conflict, Credential::Key(&v.vault_key().clone()))
        .unwrap();
    // The laptop deleted the entry after the conflict copy was made, so the deletion wins.
    assert_eq!(report.entries_changed, 0);
    v.save().unwrap();
    assert!(
        Path::new(&conflict).exists(),
        "conflict copies are never deleted automatically"
    );
}

#[test]
fn a_copy_from_before_a_password_change_merges_and_keeps_the_new_password() {
    let (f, _, _) = setup_with_x_and_y();
    let original = fs::read(&f.vault).unwrap();
    let mut laptop = open(&f, "laptop");
    laptop.add(draft("V"));
    laptop.save().unwrap();
    let copy = fs::read(&f.vault).unwrap();
    fs::write(&f.vault, original).unwrap();

    let mut phone = open(&f, "phone");
    let new = Secret::new("new password");
    phone.change_password(&new, None).unwrap();
    let report = phone.merge_copy(&copy).unwrap();
    phone.save().unwrap();

    assert_eq!(report.entries_changed, 1);
    let reopened = UnlockedVault::open(
        &f.vault,
        Credential::Password(&new),
        DeviceId("c".into()),
        f.opts.clone(),
    )
    .unwrap();
    assert_eq!(titles(&reopened), ["V", "X", "Y"]);
}

#[test]
fn a_copy_of_another_vault_is_refused_and_changes_nothing() {
    let (f, _, _) = setup_with_x_and_y();
    let other = folder();
    UnlockedVault::create(
        &other.vault,
        &pw(),
        KdfParams::MIN,
        DeviceId("o".into()),
        other.opts.clone(),
    )
    .unwrap();
    let mut v = open(&f, "laptop");

    assert!(v.merge_copy(&fs::read(&other.vault).unwrap()).is_err());
    assert_eq!(titles(&v), ["X", "Y"]);
}

#[test]
fn merging_a_different_vault_is_refused() {
    let (f, _, _) = setup_with_x_and_y();
    let other = folder();
    UnlockedVault::create(
        &other.vault,
        &pw(),
        KdfParams::MIN,
        DeviceId("o".into()),
        other.opts.clone(),
    )
    .unwrap();
    let mut v = open(&f, "laptop");
    assert!(matches!(
        v.merge_file(&other.vault, Credential::Password(&pw())),
        Err(Error::VaultMismatch)
    ));
}

#[test]
fn every_save_backs_up_the_previous_file() {
    let (f, _, _) = setup_with_x_and_y();
    let mut v = open(&f, "laptop");
    let before = fs::read(&f.vault).unwrap();
    v.add(draft("Z"));
    v.save().unwrap();
    let backups = vault_core::backup::list(&v.backup_dir().unwrap()).unwrap();
    assert_eq!(fs::read(&backups[0].path).unwrap(), before);

    v.restore_backup(&backups[0].path).unwrap();
    assert_eq!(titles(&open(&f, "check")), ["X", "Y"]);
}

#[test]
fn file_locked_by_another_process_reports_locked() {
    let (f, _, _) = setup_with_x_and_y();
    let lock_path = f.vault.with_file_name("vault.rvault.lock");
    let mut lock = fd_lock_holder(&lock_path);
    let _held = lock.try_write().unwrap();
    let mut v = open(&f, "laptop");
    assert!(matches!(v.save(), Err(Error::Locked)));
}

fn fd_lock_holder(p: &Path) -> fd_lock::RwLock<fs::File> {
    fd_lock::RwLock::new(
        fs::OpenOptions::new()
            .create(true)
            .truncate(false)
            .write(true)
            .open(p)
            .unwrap(),
    )
}

#[test]
fn create_refuses_to_overwrite() {
    let (f, _, _) = setup_with_x_and_y();
    let r = UnlockedVault::create(
        &f.vault,
        &pw(),
        KdfParams::MIN,
        DeviceId("x".into()),
        f.opts.clone(),
    );
    assert!(r.is_err());
    assert_eq!(titles(&open(&f, "check")), ["X", "Y"]);
}

#[test]
fn file_contains_magic_and_no_plaintext() {
    let (f, _, _) = setup_with_x_and_y();
    let bytes = fs::read(&f.vault).unwrap();
    assert_eq!(&bytes[..8], b"RVAULT\0\x01");
    let text = String::from_utf8_lossy(&bytes);
    assert!(!text.contains("\"title\"") && !text.contains("init"));
}
