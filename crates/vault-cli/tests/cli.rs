//! End-to-end tests: run the real `rvault` binary in temp folders, passwords via --password-stdin.
#![allow(clippy::unwrap_used)] // panicking on failure is the point of a test

use std::path::{Path, PathBuf};

use assert_cmd::Command;
use predicates::prelude::*;

const PW: &str = "tabby-mortal-cradle-ostrich-unworn-salad";

struct Env {
    dir: tempfile::TempDir,
}

impl Env {
    fn new() -> Self {
        Self {
            dir: tempfile::tempdir().unwrap(),
        }
    }

    fn vault(&self) -> PathBuf {
        self.dir.path().join("sync").join("vault.rvault")
    }

    /// `rvault` isolated from the real profile; no --vault (uses config) unless `with_vault`.
    fn bare(&self) -> Command {
        let mut c = Command::cargo_bin("rvault").unwrap();
        c.env("RVAULT_CONFIG_DIR", self.dir.path().join("config"))
            .env("RVAULT_DATA_DIR", self.dir.path().join("data"))
            .env_remove("RVAULT_PATH")
            .arg("--password-stdin");
        c
    }

    fn rv(&self, args: &[&str]) -> Command {
        let mut c = self.bare();
        c.arg("--vault").arg(self.vault()).args(args);
        c
    }

    /// Runs with the master password (plus extra stdin lines) and expects success.
    fn ok(&self, args: &[&str], extra_stdin: &str) -> String {
        let out = self
            .rv(args)
            .write_stdin(format!("{PW}\n{extra_stdin}"))
            .assert()
            .success();
        String::from_utf8(out.get_output().stdout.clone()).unwrap()
    }

    fn init(&self) {
        self.rv(&["init", "--kdf-m", "19456", "--kdf-t", "1"])
            .write_stdin(format!("{PW}\n"))
            .assert()
            .success();
    }
}

fn add(env: &Env, title: &str, extra: &[&str]) {
    let mut args = vec!["add", "--title", title];
    args.extend_from_slice(extra);
    env.ok(&args, "");
}

#[test]
fn init_add_get_roundtrip() {
    let env = Env::new();
    env.init();
    add(
        &env,
        "GitHub",
        &[
            "--user",
            "alice",
            "--url",
            "https://github.com",
            "--gen",
            "--tag",
            "work",
        ],
    );
    let pw = env.ok(&["get", "github", "--field", "password"], "");
    assert_eq!(pw.trim().chars().count(), 20);
    assert_eq!(
        env.ok(&["get", "github", "--field", "username"], "").trim(),
        "alice"
    );
    let json = env.ok(&["get", "github", "--field", "url", "--json"], "");
    let v: serde_json::Value = serde_json::from_str(&json).unwrap();
    assert_eq!(v["value"], "https://github.com");
}

#[test]
fn ls_and_search_never_print_secrets() {
    let env = Env::new();
    env.init();
    add(&env, "Bank", &["--user", "alice", "--gen"]);
    let pw = env.ok(&["get", "bank", "--show"], "");
    let ls = env.ok(&["ls"], "");
    assert!(ls.contains("Bank") && ls.contains("(alice)"));
    let json = env.ok(&["ls", "--json"], "");
    let search = env.ok(&["search", "ban"], "");
    for out in [&ls, &json, &search] {
        assert!(!out.contains(pw.trim()), "secret leaked: {out}");
        assert!(!out.contains(PW));
    }
    let parsed: serde_json::Value = serde_json::from_str(&json).unwrap();
    assert_eq!(parsed[0]["title"], "Bank");
    assert_eq!(parsed[0]["has_password"], true);
}

#[test]
fn weak_master_password_is_refused_without_allow_weak() {
    let env = Env::new();
    env.rv(&["init"])
        .write_stdin("password123\n")
        .assert()
        .code(1)
        .stderr(predicate::str::contains("weak"));
    assert!(!env.vault().exists());
    env.rv(&["init", "--allow-weak", "--kdf-m", "19456", "--kdf-t", "1"])
        .write_stdin("password123\n")
        .assert()
        .success();
}

#[test]
fn init_never_overwrites() {
    let env = Env::new();
    env.init();
    env.rv(&["init"])
        .write_stdin(format!("{PW}\n"))
        .assert()
        .failure()
        .stderr(predicate::str::contains("already exists"));
}

#[test]
fn wrong_password_exits_3_and_does_not_echo_it() {
    let env = Env::new();
    env.init();
    env.rv(&["ls"])
        .write_stdin("not-the-password\n")
        .assert()
        .code(3)
        .stderr(
            predicate::str::contains("wrong password")
                .and(predicate::str::contains("not-the-password").not()),
        );
}

#[test]
fn init_sets_default_vault_in_config() {
    let env = Env::new();
    let path = env.vault();
    env.bare()
        .args(["init", "--kdf-m", "19456", "--kdf-t", "1", "--path"])
        .arg(&path)
        .write_stdin(format!("{PW}\n"))
        .assert()
        .success();
    env.bare()
        .args(["add", "--title", "X"])
        .write_stdin(format!("{PW}\n"))
        .assert()
        .success();
    env.bare()
        .arg("ls")
        .write_stdin(format!("{PW}\n"))
        .assert()
        .success()
        .stdout(predicate::str::contains("X"));
}

#[test]
fn missing_vault_configuration_is_explained() {
    let env = Env::new();
    env.bare()
        .arg("ls")
        .write_stdin(format!("{PW}\n"))
        .assert()
        .code(1)
        .stderr(predicate::str::contains("rvault init"));
}

#[test]
fn unknown_query_exits_5_and_ambiguous_lists_candidates() {
    let env = Env::new();
    env.init();
    add(&env, "Bank A", &[]);
    add(&env, "Bank B", &[]);
    env.rv(&["get", "zzz", "--show"])
        .write_stdin(format!("{PW}\n"))
        .assert()
        .code(5);
    env.rv(&["rm", "bank", "--yes"])
        .write_stdin(format!("{PW}\n"))
        .assert()
        .code(5)
        .stderr(predicate::str::contains("Bank A").and(predicate::str::contains("Bank B")));
    assert_eq!(env.ok(&["ls"], "").lines().count(), 2, "nothing deleted");
}

#[test]
fn edit_with_set_and_refusal_of_secrets() {
    let env = Env::new();
    env.init();
    add(&env, "Mail", &["--user", "a"]);
    env.ok(
        &[
            "edit",
            "mail",
            "--set",
            "title=Webmail",
            "--set",
            "tags=x, y",
        ],
        "",
    );
    assert!(env.ok(&["ls", "--tag", "y"], "").contains("Webmail"));
    env.rv(&["edit", "webmail", "--set", "password=hunter2"])
        .write_stdin(format!("{PW}\n"))
        .assert()
        .code(1)
        .stderr(predicate::str::contains("shell history"));
}

/// Interactive edit answered line by line on stdin: title, username, urls, tags, favorite,
/// password choice, notes choice, totp choice.
#[test]
fn interactive_edit_field_by_field() {
    let env = Env::new();
    env.init();
    add(&env, "Shop", &["--user", "old", "--gen"]);
    let old_pw = env.ok(&["get", "shop", "--field", "password"], "");
    env.ok(
        &["edit", "shop"],
        "\nnew-user\nhttps://shop.example\n\ny\ng\nk\nk\n",
    );
    assert_eq!(
        env.ok(&["get", "shop", "--field", "username"], "").trim(),
        "new-user"
    );
    assert_eq!(
        env.ok(&["get", "shop", "--field", "url"], "").trim(),
        "https://shop.example"
    );
    assert_ne!(env.ok(&["get", "shop", "--field", "password"], ""), old_pw);
    assert!(env.ok(&["ls", "--favorites"], "").contains("Shop"));
    let hist = env.ok(&["history", "shop", "--show"], "");
    assert!(hist.contains(old_pw.trim()), "{hist}");
}

#[test]
fn edit_without_changes_does_not_save() {
    let env = Env::new();
    env.init();
    add(&env, "Same", &[]);
    let before = std::fs::read(env.vault()).unwrap();
    env.rv(&["edit", "same"])
        .write_stdin(format!("{PW}\n\n\n\n\n\nk\nk\nk\n"))
        .assert()
        .success()
        .stderr(predicate::str::contains("No changes"));
    assert_eq!(std::fs::read(env.vault()).unwrap(), before);
}

#[test]
fn rm_asks_and_respects_no() {
    let env = Env::new();
    env.init();
    add(&env, "Old", &[]);
    env.rv(&["rm", "old"])
        .write_stdin(format!("{PW}\nn\n"))
        .assert()
        .code(1)
        .stderr(predicate::str::contains("aborted"));
    assert!(env.ok(&["ls"], "").contains("Old"));
    env.ok(&["rm", "old"], "y\n");
    assert!(!env.ok(&["ls"], "").contains("Old"));
}

#[test]
fn totp_from_otpauth_uri() {
    let env = Env::new();
    env.init();
    add(
        &env,
        "2FA",
        &["--totp", "otpauth://totp/x?secret=JBSWY3DPEHPK3PXP"],
    );
    let code = env.ok(&["get", "2fa", "--field", "totp"], "");
    assert!(
        code.trim().len() == 6 && code.trim().chars().all(|c| c.is_ascii_digit()),
        "{code}"
    );
}

#[test]
fn conflict_copy_is_reported_and_merged() {
    let env = Env::new();
    env.init();
    add(&env, "Base", &[]);
    let copy = env
        .vault()
        .with_file_name("vault (laptop's conflicted copy).rvault");
    std::fs::copy(env.vault(), &copy).unwrap();
    // The copy is edited on *another* device: its own config and local data (backups, mirror).
    Command::cargo_bin("rvault")
        .unwrap()
        .env("RVAULT_CONFIG_DIR", env.dir.path().join("laptop-config"))
        .env("RVAULT_DATA_DIR", env.dir.path().join("laptop-data"))
        .args(["--password-stdin", "--vault"])
        .arg(&copy)
        .args(["add", "--title", "Only in copy"])
        .write_stdin(format!("{PW}\n"))
        .assert()
        .success();
    env.rv(&["ls"])
        .write_stdin(format!("{PW}\n"))
        .assert()
        .success()
        .stderr(predicate::str::contains("conflicted copy"));
    let out = env
        .rv(&["merge"])
        .arg(&copy)
        .write_stdin(format!("{PW}\n"))
        .assert()
        .success();
    assert!(String::from_utf8_lossy(&out.get_output().stdout).contains("1 entry changed"));
    assert!(env.ok(&["ls"], "").contains("Only in copy"));
    assert!(copy.exists(), "merge never deletes the other file");
}

#[test]
fn passwd_changes_master_password() {
    let env = Env::new();
    env.init();
    add(&env, "Keep", &[]);
    let new = "plaza-velvet-gravity-unwind-coastal-fiber";
    env.ok(&["passwd"], &format!("{new}\n"));
    env.rv(&["ls"])
        .write_stdin(format!("{PW}\n"))
        .assert()
        .code(3);
    env.rv(&["ls"])
        .write_stdin(format!("{new}\n"))
        .assert()
        .success()
        .stdout(predicate::str::contains("Keep"));
}

#[test]
fn kdf_change_is_visible_in_verify() {
    let env = Env::new();
    env.init();
    env.ok(&["kdf", "--t", "2"], "");
    let out = env.ok(&["verify"], "");
    assert!(out.contains("t=2") && out.contains("OK"), "{out}");
    env.rv(&["kdf", "--m", "1024"])
        .write_stdin(format!("{PW}\n"))
        .assert()
        .code(1)
        .stderr(predicate::str::contains("out of range"));
}

#[test]
fn backups_are_listed_and_restorable() {
    let env = Env::new();
    env.init();
    add(&env, "First", &[]);
    add(&env, "Second", &[]);
    let list = env.ok(&["backup", "list"], "");
    assert!(list.lines().count() >= 2, "{list}");
    // Newest backup = the file as it was before "Second" was added.
    let newest = list
        .lines()
        .next()
        .unwrap()
        .split_whitespace()
        .last()
        .unwrap()
        .to_owned();
    env.ok(&["backup", "restore", &newest, "--yes"], "");
    let ls = env.ok(&["ls"], "");
    assert!(ls.contains("First") && !ls.contains("Second"), "{ls}");
    let backups_dir = env.dir.path().join("data").join("backups");
    assert!(
        backups_dir.exists()
            && !Path::new(&env.vault())
                .parent()
                .unwrap()
                .join("backups")
                .exists()
    );
}

#[test]
fn gen_password_and_passphrase_need_no_vault() {
    let env = Env::new();
    let out = env
        .bare()
        .args(["gen", "-l", "32", "--no-symbols"])
        .assert()
        .success();
    let pw = String::from_utf8_lossy(&out.get_output().stdout)
        .trim()
        .to_owned();
    assert_eq!(pw.len(), 32);
    assert!(pw.chars().all(char::is_alphanumeric));
    let out = env
        .bare()
        .args(["gen", "--passphrase", "-w", "5"])
        .assert()
        .success();
    let phrase = String::from_utf8_lossy(&out.get_output().stdout)
        .trim()
        .to_owned();
    assert_eq!(count_words(&phrase), 5, "{phrase}");
}

/// Counts EFF words in a '-'-separated passphrase. Four EFF words contain a hyphen themselves
/// (drop-down, felt-tip, t-shirt, yo-yo), so a plain split can over-count.
fn count_words(phrase: &str) -> usize {
    let list = vault_core::generator::wordlist();
    let parts: Vec<&str> = phrase.split('-').collect();
    let (mut i, mut n) = (0, 0);
    while i < parts.len() {
        let joined = parts.get(i + 1).map(|next| format!("{}-{next}", parts[i]));
        i += if joined.is_some_and(|j| list.contains(&j.as_str())) {
            2
        } else {
            1
        };
        n += 1;
    }
    n
}

#[test]
fn word_count_handles_hyphenated_eff_words() {
    assert_eq!(count_words("abacus-t-shirt-yo-yo-zoom"), 4);
    assert_eq!(count_words("drop-down"), 1);
}

#[test]
fn no_flag_accepts_a_master_password() {
    let env = Env::new();
    env.bare()
        .args(["init", "--password", "x"])
        .assert()
        .code(2);
}

/// Another device overwrote the shared file with a stale copy that lacks our entry X.
/// Even a read-only command restores X from this device's mirror and writes it back.
#[test]
fn stale_overwrite_is_healed_and_written_back() {
    let env = Env::new();
    env.init();
    add(&env, "Base", &[]);
    let stale = std::fs::read(env.vault()).unwrap();
    add(&env, "X", &[]);
    std::fs::write(env.vault(), &stale).unwrap(); // the sync service delivers the stale copy

    env.rv(&["ls"])
        .write_stdin(format!("{PW}\n"))
        .assert()
        .success()
        .stdout(predicate::str::contains("X"))
        .stderr(predicate::str::contains("Restored 1"));

    // Written back: a device without this mirror now sees X too.
    let other = Command::cargo_bin("rvault")
        .unwrap()
        .env("RVAULT_CONFIG_DIR", env.dir.path().join("other-config"))
        .env("RVAULT_DATA_DIR", env.dir.path().join("other-data"))
        .args(["--password-stdin", "--vault"])
        .arg(env.vault())
        .arg("ls")
        .write_stdin(format!("{PW}\n"))
        .assert()
        .success();
    assert!(String::from_utf8_lossy(&other.get_output().stdout).contains("X"));
}
