#![allow(clippy::unwrap_used)]

use crate::api::types::*;
use crate::api::vault::*;

const PW: &str = "tabby-mortal-cradle-ostrich-unworn-salad";

fn paths(dir: &tempfile::TempDir, device: &str) -> LocalPaths {
    let local = dir.path().join(device);
    std::fs::create_dir_all(&local).unwrap();
    LocalPaths {
        vault_path: local.join("vault.rvault").display().to_string(),
        data_dir: local.join("data").display().to_string(),
        device_id: device.into(),
    }
}

fn fast() -> Option<KdfSettings> {
    Some(KdfSettings {
        m_cost_kib: 19_456,
        t_cost: 1,
        p_cost: 1,
    })
}

fn login(title: &str) -> NewEntry {
    NewEntry {
        is_secure_note: false,
        title: title.into(),
        username: "alice".into(),
        password: "s3cret-pw".into(),
        urls: vec!["https://example.com".into()],
        tags: vec!["work".into()],
        notes: "private note".into(),
        totp_uri: "otpauth://totp/x?secret=JBSWY3DPEHPK3PXP".into(),
        favorite: false,
    }
}

fn kind<T>(r: Result<T, BridgeError>) -> ErrorKind {
    match r {
        Ok(_) => panic!("expected an error"),
        Err(e) => e.kind,
    }
}

#[test]
fn detail_carries_flags_and_reveal_returns_the_secrets() {
    let dir = tempfile::tempdir().unwrap();
    let mut v = create_vault(paths(&dir, "phone"), PW.into(), fast()).unwrap();
    let id = v.add_entry(login("Mail")).unwrap();
    let d = v.detail(id.clone()).unwrap();
    assert!(d.has_password && d.has_notes && d.has_totp);
    assert_eq!(d.item.username.as_deref(), Some("alice"));
    assert_eq!(v.reveal_password(id.clone()).unwrap(), "s3cret-pw");
    assert_eq!(v.reveal_notes(id.clone()).unwrap(), "private note");
    let totp = v.totp_now(id).unwrap();
    assert_eq!((totp.code.len(), totp.period), (6, 30));
    assert!((1..=30).contains(&totp.seconds_left));
}

#[test]
fn empty_fields_are_stored_as_absent() {
    let dir = tempfile::tempdir().unwrap();
    let mut v = create_vault(paths(&dir, "phone"), PW.into(), fast()).unwrap();
    let id = v
        .add_entry(NewEntry {
            username: String::new(),
            password: String::new(),
            notes: String::new(),
            totp_uri: String::new(),
            ..login("Bare")
        })
        .unwrap();
    let d = v.detail(id.clone()).unwrap();
    assert!(!d.has_password && !d.has_notes && !d.has_totp && d.item.username.is_none());
    assert!(matches!(kind(v.reveal_password(id)), ErrorKind::NotFound));
}

#[test]
fn saved_vault_reopens_with_password_or_key() {
    let dir = tempfile::tempdir().unwrap();
    let mut v = create_vault(paths(&dir, "phone"), PW.into(), fast()).unwrap();
    v.add_entry(login("Mail")).unwrap();
    v.save().unwrap();
    let key = v.vault_key();
    let by_key = open_with_key(paths(&dir, "phone"), key).unwrap();
    assert_eq!(by_key.list(None, None, false).len(), 1);
    let by_pw = open_with_password(paths(&dir, "phone"), PW.into()).unwrap();
    assert_eq!(
        by_pw
            .list(Some("mai".into()), Some("work".into()), false)
            .len(),
        1
    );
}

#[test]
fn errors_tell_dart_what_happened() {
    let dir = tempfile::tempdir().unwrap();
    let mut v = create_vault(paths(&dir, "phone"), PW.into(), fast()).unwrap();
    assert!(matches!(
        kind(open_with_password(paths(&dir, "phone"), "nope".into())),
        ErrorKind::WrongPasswordOrCorrupted
    ));
    assert!(matches!(
        kind(open_with_key(paths(&dir, "phone"), vec![1, 2, 3])),
        ErrorKind::InvalidInput
    ));
    assert!(matches!(
        kind(v.detail("not-a-uuid".into())),
        ErrorKind::NotFound
    ));
    assert!(matches!(
        kind(v.delete_entry(uuid::Uuid::new_v4().to_string())),
        ErrorKind::NotFound
    ));
    assert!(matches!(
        kind(open_with_password(paths(&dir, "empty"), PW.into())),
        ErrorKind::Io
    ));
}

#[test]
fn delete_removes_the_entry() {
    let dir = tempfile::tempdir().unwrap();
    let mut v = create_vault(paths(&dir, "phone"), PW.into(), fast()).unwrap();
    let id = v.add_entry(login("Old")).unwrap();
    v.delete_entry(id).unwrap();
    assert!(v.list(None, None, false).is_empty());
}

#[test]
fn phone_pulls_saves_and_uploads() {
    let dir = tempfile::tempdir().unwrap();
    let laptop_paths = paths(&dir, "laptop");
    let mut laptop = create_vault(paths(&dir, "laptop"), PW.into(), fast()).unwrap();
    let phone_paths = paths(&dir, "phone");
    std::fs::copy(&laptop_paths.vault_path, &phone_paths.vault_path).unwrap();
    laptop.add_entry(login("From laptop")).unwrap();
    laptop.save().unwrap();

    let mut phone = open_with_password(phone_paths, PW.into()).unwrap();
    assert_eq!(phone.pull(laptop.file_bytes().unwrap()).unwrap(), 1);
    phone.add_entry(login("From phone")).unwrap();
    phone.save().unwrap();
    let upload = phone.file_bytes().unwrap();
    phone.verify_upload(upload.clone()).unwrap();
    assert_eq!(laptop.pull(upload).unwrap(), 1);
    assert_eq!(laptop.list(None, None, false).len(), 2);
}

#[test]
fn restoring_a_backup_goes_back() {
    let dir = tempfile::tempdir().unwrap();
    let mut v = create_vault(paths(&dir, "phone"), PW.into(), fast()).unwrap();
    v.add_entry(login("Keep")).unwrap();
    v.save().unwrap();
    v.add_entry(login("Undo")).unwrap();
    v.save().unwrap();
    let newest = v.list_backups().unwrap().remove(0);
    v.restore_backup(newest.path).unwrap();
    assert_eq!(v.list(None, None, false).len(), 1);
}

#[test]
fn generators_honour_their_options() {
    use crate::api::tools::*;
    let pw = generate_password(24, false).unwrap();
    assert_eq!(pw.value.len(), 24);
    assert!(pw.value.chars().all(|c| c.is_ascii_alphanumeric()));
    let phrase = generate_passphrase(6).unwrap();
    assert!(phrase.entropy_bits > 77.0);
    assert!(matches!(
        kind(generate_password(0, true)),
        ErrorKind::InvalidInput
    ));
}

#[test]
fn strength_matches_the_cli_policy() {
    use crate::api::tools::*;
    assert!(matches!(
        assess_strength("password123".into()).verdict,
        StrengthVerdict::TooWeak
    ));
    assert!(matches!(
        assess_strength(PW.into()).verdict,
        StrengthVerdict::Strong
    ));
}

#[test]
fn device_ids_are_distinct() {
    use crate::api::tools::*;
    assert_ne!(new_device_id(), new_device_id());
}

fn same_as_login(title: &str) -> EntryEdit {
    EntryEdit {
        title: title.into(),
        username: "alice".into(),
        urls: vec!["https://example.com".into()],
        tags: vec!["work".into()],
        favorite: false,
        password: None,
        notes: None,
        totp_uri: None,
    }
}

#[test]
fn edit_keeps_secrets_unless_told_otherwise() {
    let dir = tempfile::tempdir().unwrap();
    let mut v = create_vault(paths(&dir, "phone"), PW.into(), fast()).unwrap();
    let id = v.add_entry(login("Mail")).unwrap();
    assert!(
        v.update_entry(id.clone(), same_as_login("Webmail"))
            .unwrap()
    );
    assert_eq!(v.reveal_password(id.clone()).unwrap(), "s3cret-pw");
    assert_eq!(v.reveal_notes(id.clone()).unwrap(), "private note");

    let change = EntryEdit {
        password: Some("new-pw".into()),
        notes: Some(String::new()),
        ..same_as_login("Webmail")
    };
    assert!(v.update_entry(id.clone(), change).unwrap());
    let d = v.detail(id.clone()).unwrap();
    assert!(!d.has_notes && d.has_totp);
    assert_eq!(v.reveal_password(id.clone()).unwrap(), "new-pw");
    assert_eq!(v.password_history(id).unwrap()[0].password, "s3cret-pw");
}

#[test]
fn unchanged_edit_is_not_a_modification() {
    let dir = tempfile::tempdir().unwrap();
    let mut v = create_vault(paths(&dir, "phone"), PW.into(), fast()).unwrap();
    let id = v.add_entry(login("Mail")).unwrap();
    let before = v.detail(id.clone()).unwrap().modified_at;
    assert!(!v.update_entry(id.clone(), same_as_login("Mail")).unwrap());
    assert_eq!(v.detail(id).unwrap().modified_at, before);
}

#[test]
fn new_password_from_another_device_keeps_phone_edits() {
    let dir = tempfile::tempdir().unwrap();
    let phone = paths(&dir, "phone");
    let laptop = paths(&dir, "laptop");
    let mut v = create_vault(paths(&dir, "phone"), PW.into(), fast()).unwrap();
    std::fs::copy(&phone.vault_path, &laptop.vault_path).unwrap();
    v.add_entry(login("Only on the phone")).unwrap();
    v.save().unwrap();

    let new_pw = "walnut-orbit-kettle-sunday-marble";
    let mut other = open_with_password(paths(&dir, "laptop"), PW.into()).unwrap();
    other.change_password(new_pw.into()).unwrap();
    std::fs::copy(&laptop.vault_path, &phone.vault_path).unwrap();

    let reopened = open_with_password(paths(&dir, "phone"), new_pw.into()).unwrap();
    assert_eq!(reopened.list(None, None, false).len(), 1);
}

#[test]
fn merge_copy_takes_new_entries_and_keeps_our_password() {
    let dir = tempfile::tempdir().unwrap();
    let mut phone = create_vault(paths(&dir, "phone"), PW.into(), fast()).unwrap();
    std::fs::copy(
        paths(&dir, "phone").vault_path,
        paths(&dir, "laptop").vault_path,
    )
    .unwrap();
    let mut laptop = open_with_password(paths(&dir, "laptop"), PW.into()).unwrap();
    laptop.add_entry(login("From the laptop")).unwrap();
    laptop.save().unwrap();
    let copy = std::fs::read(paths(&dir, "laptop").vault_path).unwrap();

    let new_pw = "walnut-orbit-kettle-sunday-marble";
    phone.change_password(new_pw.into()).unwrap();
    assert_eq!(phone.merge_copy(copy).unwrap(), 1);
    phone.save().unwrap();

    let reopened = open_with_password(paths(&dir, "phone"), new_pw.into()).unwrap();
    assert_eq!(reopened.list(None, None, false).len(), 1);
}

#[test]
fn merge_copy_of_another_vault_is_refused() {
    let dir = tempfile::tempdir().unwrap();
    let mut mine = create_vault(paths(&dir, "mine"), PW.into(), fast()).unwrap();
    let other = create_vault(paths(&dir, "other"), PW.into(), fast()).unwrap();
    let copy = std::fs::read(paths(&dir, "other").vault_path).unwrap();
    drop(other);

    assert!(mine.merge_copy(copy).is_err());
}

const CLI_BASE: &[u8] = include_bytes!("../fixtures/cli-base.rvault");
const CLI_COPY: &[u8] = include_bytes!("../fixtures/cli-copy.rvault");

#[test]
fn a_copy_made_by_the_cli_merges_one_entry_and_a_second_merge_brings_nothing() {
    let dir = tempfile::tempdir().unwrap();
    let phone = paths(&dir, "phone");
    std::fs::write(&phone.vault_path, CLI_BASE).unwrap();
    let mut v = open_with_password(phone, PW.into()).unwrap();
    assert_eq!(v.list(None, None, false).len(), 2);

    assert_eq!(v.merge_copy(CLI_COPY.to_vec()).unwrap(), 1);

    let titles: Vec<_> = v
        .list(None, None, false)
        .into_iter()
        .map(|e| e.title)
        .collect();
    assert!(titles.contains(&"Test-merge".to_string()), "{titles:?}");
    assert_eq!(v.merge_copy(CLI_COPY.to_vec()).unwrap(), 0);
}
