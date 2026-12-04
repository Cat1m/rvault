//! Golden test vectors (DESIGN.md §13): files written by older versions must stay readable forever.
//! Vectors use the smallest KDF parameters a *release* build accepts, so they test the real format.
#![allow(clippy::unwrap_used)] // panicking on failure is the point of a test

use std::fs;
use std::path::PathBuf;

use vault_core::header::Header;
use vault_core::{Credential, DeviceId, KdfParams, Options, Secret, UnlockedVault, Vault};

fn dir() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../test-vectors/v1")
}

const RELEASE_MIN: KdfParams = KdfParams {
    m_cost_kib: 19_456,
    t_cost: 1,
    p_cost: 1,
};

#[test]
fn golden_vectors_open_and_match_expected_json() {
    let mut n = 0;
    for entry in fs::read_dir(dir()).unwrap() {
        let path = entry.unwrap().path();
        if path.extension().is_none_or(|e| e != "rvault") {
            continue;
        }
        n += 1;
        let password = fs::read_to_string(path.with_extension("password.txt")).unwrap();
        let expected: serde_json::Value = serde_json::from_str(
            &fs::read_to_string(path.with_extension("expected.json")).unwrap(),
        )
        .unwrap();

        let bytes = fs::read(&path).unwrap();
        let (header, _) = Header::parse(&bytes).unwrap();
        assert!(
            header.kdf.m_cost_kib >= RELEASE_MIN.m_cost_kib,
            "{} is below the release KDF floor",
            path.display()
        );

        // Fresh local dirs: a mirror left over from another run must not change what we read.
        let local = tempfile::tempdir().unwrap();
        let opts = Options {
            backup_root: Some(local.path().join("backups")),
            mirror_root: Some(local.path().join("mirror")),
            ..Default::default()
        };
        let v = UnlockedVault::open(
            &path,
            Credential::Password(&Secret::new(password.trim_end())),
            DeviceId("g".into()),
            opts,
        )
        .unwrap_or_else(|e| panic!("{}: {e}", path.display()));
        assert_eq!(
            serde_json::to_value(v.vault()).unwrap(),
            expected,
            "{}",
            path.display()
        );
    }
    assert!(n > 0, "no vectors found in {}", dir().display());
}

/// Regenerates the vectors. Run once by hand, never in CI:
/// `cargo test -p vault-core --test golden -- --ignored generate`
#[test]
#[ignore]
fn generate() {
    use vault_core::model::{CustomField, EntryKind, TotpAlgorithm, TotpConfig};
    use vault_core::{EntryDraft, EntryPatch};

    fs::create_dir_all(dir()).unwrap();
    let path = dir().join("basic.rvault");
    let _ = fs::remove_file(&path);
    let password = "golden-vector-password";
    let local = tempfile::tempdir().unwrap();
    let opts = Options {
        backup_root: Some(local.path().join("backups")),
        mirror_root: Some(local.path().join("mirror")),
        ..Default::default()
    };
    let mut v = UnlockedVault::create(
        &path,
        &Secret::new(password),
        RELEASE_MIN,
        DeviceId("golden".into()),
        opts,
    )
    .unwrap();
    let id = v.add(EntryDraft {
        kind: EntryKind::Login,
        title: "Example Mail".into(),
        username: Some("alice@example.com".into()),
        password: Some("first-password".into()),
        urls: vec!["https://mail.example.com".into()],
        notes: Some("multi\nline – unicode ✓".into()),
        totp: Some(TotpConfig {
            secret: "JBSWY3DPEHPK3PXP".into(),
            digits: 6,
            period: 30,
            algorithm: TotpAlgorithm::Sha1,
        }),
        tags: vec!["work".into()],
        favorite: true,
        custom_fields: vec![CustomField {
            name: "PIN".into(),
            value: "1234".into(),
            hidden: true,
        }],
    });
    v.update(
        id,
        EntryPatch {
            password: Some(Some("second-password".into())),
            ..Default::default()
        },
    )
    .unwrap();
    let gone = v.add(EntryDraft {
        kind: EntryKind::SecureNote,
        title: "Deleted".into(),
        ..Default::default()
    });
    v.delete(gone).unwrap();
    v.save().unwrap();

    let json: Vault = v.vault().clone();
    fs::write(path.with_extension("password.txt"), password).unwrap();
    fs::write(
        path.with_extension("expected.json"),
        serde_json::to_string_pretty(&json).unwrap(),
    )
    .unwrap();
}
