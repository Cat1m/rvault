//! Device mirror and byte-level sync (DESIGN.md appendix C): a device never loses what it wrote,
//! even when a cloud provider serves a stale copy to another device that then overwrites the file.
#![allow(clippy::unwrap_used)] // panicking on failure is the point of a test

use std::fs;
use std::path::{Path, PathBuf};
use std::time::Duration;

use vault_core::{
    Credential, DeviceId, EntryDraft, Error, Filter, KdfParams, Options, Secret, UnlockedVault,
};

/// One temp root holding the shared sync folder and a private folder per device.
struct World {
    dir: tempfile::TempDir,
}

impl World {
    fn new() -> Self {
        let w = Self {
            dir: tempfile::tempdir().unwrap(),
        };
        fs::create_dir_all(w.synced().parent().unwrap()).unwrap();
        w
    }

    /// The file the sync service shares (Drive for desktop folder / the Drive document).
    fn synced(&self) -> PathBuf {
        self.dir.path().join("sync").join("vault.rvault")
    }

    /// Device-private local data: backups and mirror. Never shared between devices.
    fn opts(&self, device: &str) -> Options {
        let local = self.dir.path().join("devices").join(device);
        Options {
            backup_root: Some(local.join("backups")),
            mirror_root: Some(local.join("mirror")),
            lock_timeout: Duration::ZERO,
            ..Default::default()
        }
    }

    /// The phone's working copy (app-private storage); the Drive document is only reached by bytes.
    fn phone_local(&self) -> PathBuf {
        self.dir
            .path()
            .join("devices")
            .join("phone")
            .join("vault.rvault")
    }

    fn open(&self, path: &Path, device: &str, pw: &Secret) -> UnlockedVault {
        UnlockedVault::open(
            path,
            Credential::Password(pw),
            DeviceId(device.into()),
            self.opts(device),
        )
        .unwrap()
    }
}

fn pw() -> Secret {
    Secret::new("correct horse battery staple")
}

fn titles(v: &UnlockedVault) -> Vec<String> {
    v.list(&Filter::default())
        .into_iter()
        .map(|s| s.title)
        .collect()
}

fn add(v: &mut UnlockedVault, title: &str) {
    v.add(EntryDraft {
        title: title.into(),
        ..Default::default()
    });
    v.save().unwrap();
}

fn create(w: &World, device: &str) -> UnlockedVault {
    UnlockedVault::create(
        &w.synced(),
        &pw(),
        KdfParams::MIN,
        DeviceId(device.into()),
        w.opts(device),
    )
    .unwrap()
}

/// The scenario from the M3 plan: Drive serves the phone a stale copy, the phone's upload drops
/// the laptop's entry X from the shared file, and the laptop's mirror brings it back.
#[test]
fn stale_remote_overwrite_heals_on_next_open() {
    let w = World::new();
    let mut laptop = create(&w, "laptop");
    add(&mut laptop, "Base");
    let stale = fs::read(w.synced()).unwrap(); // what Drive has cached on the phone
    add(&mut laptop, "X");
    drop(laptop);

    // Phone works from the stale copy and uploads over the shared file.
    fs::create_dir_all(w.phone_local().parent().unwrap()).unwrap();
    fs::write(w.phone_local(), &stale).unwrap();
    let mut phone = w.open(&w.phone_local(), "phone", &pw());
    add(&mut phone, "Y");
    fs::write(w.synced(), phone.file_bytes().unwrap()).unwrap();
    assert!(
        !titles(&w.open(&w.synced(), "observer", &pw())).contains(&"X".to_owned()),
        "precondition: X lost"
    );

    // Laptop opens again: its mirror restores X; its next save writes everything back.
    let mut laptop = w.open(&w.synced(), "laptop", &pw());
    assert_eq!(titles(&laptop), ["Base", "X", "Y"]);
    laptop.save().unwrap();
    assert_eq!(
        titles(&w.open(&w.synced(), "observer", &pw())),
        ["Base", "X", "Y"]
    );
}

/// Phone flow: edit, save locally, upload fails. Nothing is lost; the next session uploads it.
#[test]
fn upload_failure_keeps_edit_in_mirror() {
    let w = World::new();
    let mut laptop = create(&w, "laptop");
    add(&mut laptop, "Base");
    drop(laptop);
    fs::create_dir_all(w.phone_local().parent().unwrap()).unwrap();
    fs::copy(w.synced(), w.phone_local()).unwrap();

    let mut phone = w.open(&w.phone_local(), "phone", &pw());
    phone.pull(&fs::read(w.synced()).unwrap()).unwrap();
    add(&mut phone, "Made offline");
    drop(phone); // upload never happened

    let mut phone = w.open(&w.phone_local(), "phone", &pw());
    phone.pull(&fs::read(w.synced()).unwrap()).unwrap();
    phone.save().unwrap();
    let bytes = phone.file_bytes().unwrap();
    fs::write(w.synced(), &bytes).unwrap();
    phone.verify_upload(&fs::read(w.synced()).unwrap()).unwrap();
    assert_eq!(
        titles(&w.open(&w.synced(), "laptop", &pw())),
        ["Base", "Made offline"]
    );
}

#[test]
fn pull_reports_what_changed() {
    let w = World::new();
    let mut laptop = create(&w, "laptop");
    add(&mut laptop, "Base");
    fs::create_dir_all(w.phone_local().parent().unwrap()).unwrap();
    fs::copy(w.synced(), w.phone_local()).unwrap();
    add(&mut laptop, "New on laptop");
    let mut phone = w.open(&w.phone_local(), "phone", &pw());
    let report = phone.pull(&fs::read(w.synced()).unwrap()).unwrap();
    assert_eq!(report.entries_changed, 1);
    assert_eq!(
        phone
            .pull(&fs::read(w.synced()).unwrap())
            .unwrap()
            .entries_changed,
        0,
        "idempotent"
    );
}

/// Some providers ignore truncation on write: old bytes stay at the end. Read-back must catch it.
#[test]
fn verify_upload_rejects_truncated_and_trailing_bytes() {
    let w = World::new();
    let mut v = create(&w, "laptop");
    add(&mut v, "Base");
    let good = v.file_bytes().unwrap();
    v.verify_upload(&good).unwrap();
    let mut trailing = good.clone();
    trailing.extend_from_slice(b"old tail");
    assert!(v.verify_upload(&trailing).is_err());
    assert!(v.verify_upload(&good[..good.len() - 1]).is_err());
    assert!(v.verify_upload(&[]).is_err());
}

/// The laptop changes the master password; the phone (opened with the old one) pulls and saves.
/// The new password must stay in force.
#[test]
fn pull_adopts_password_change_made_elsewhere() {
    let w = World::new();
    let mut laptop = create(&w, "laptop");
    add(&mut laptop, "Base");
    fs::create_dir_all(w.phone_local().parent().unwrap()).unwrap();
    fs::copy(w.synced(), w.phone_local()).unwrap();
    let new_pw = Secret::new("a brand new master password");
    laptop.change_password(&new_pw, None).unwrap();

    let mut phone = w.open(&w.phone_local(), "phone", &pw());
    phone.pull(&fs::read(w.synced()).unwrap()).unwrap();
    add(&mut phone, "Z");
    fs::write(w.synced(), phone.file_bytes().unwrap()).unwrap();

    assert_eq!(
        titles(&w.open(&w.synced(), "laptop", &new_pw)),
        ["Base", "Z"]
    );
    let old = UnlockedVault::open(
        &w.synced(),
        Credential::Password(&pw()),
        DeviceId("x".into()),
        w.opts("x"),
    );
    assert!(matches!(old, Err(Error::WrongPasswordOrCorrupted)));
}

#[test]
fn pulling_a_different_vault_is_refused() {
    let w = World::new();
    let mut v = create(&w, "laptop");
    let other = World::new();
    create(&other, "other");
    assert!(v.pull(&fs::read(other.synced()).unwrap()).is_err());
}

/// Restoring a backup on purpose must not be undone by the mirror on the next open.
#[test]
fn restore_is_not_undone_by_mirror() {
    let w = World::new();
    let mut v = create(&w, "laptop");
    add(&mut v, "Keep");
    add(&mut v, "Undo me");
    let backups = vault_core::backup::list(&v.backup_dir().unwrap()).unwrap();
    v.restore_backup(&backups[0].path).unwrap(); // newest backup = before "Undo me"
    drop(v);
    assert_eq!(titles(&w.open(&w.synced(), "laptop", &pw())), ["Keep"]);
}

#[test]
fn mirror_lives_in_device_storage_not_in_the_sync_folder() {
    let w = World::new();
    let mut v = create(&w, "laptop");
    add(&mut v, "Base");
    let mirror = w
        .dir
        .path()
        .join("devices/laptop/mirror")
        .join(format!("{}.rvault", v.vault().vault_id));
    assert_eq!(fs::read(&mirror).unwrap(), fs::read(w.synced()).unwrap());
    let in_sync: Vec<_> = fs::read_dir(w.synced().parent().unwrap())
        .unwrap()
        .map(|e| e.unwrap().file_name().to_string_lossy().into_owned())
        .collect();
    assert!(
        in_sync
            .iter()
            .all(|n| n == "vault.rvault" || n == "vault.rvault.lock"),
        "{in_sync:?}"
    );
}
