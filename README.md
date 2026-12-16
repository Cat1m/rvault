# rvault

Personal password manager: one encrypted file, synced through any cloud folder, merged automatically
when several devices edit it. Rust core shared by a CLI and a Flutter app. Full spec: [docs/DESIGN.md](docs/DESIGN.md).

> **Unaudited personal project.** Nothing cryptographic is home-made: it uses reviewed RustCrypto primitives
> (Argon2id, XChaCha20-Poly1305), but rvault itself has not been audited. Use it for real secrets at your own risk,
> and keep your own backups. Files under `test-vectors/` and `crates/vault-bridge/fixtures/` are test data with a
> public test password: never use them for real.

Status: **M1** (`crates/vault-core`), **M2** (`crates/vault-cli`, the `rvault` command) and **M3** (`app/`, the
Android app) done. iOS, import/export and autofill are not started.

## Build & test

```sh
cargo test --workspace            # unit, property, sync-scenario and golden tests
cargo clippy --workspace --all-targets -- -D warnings
cargo fmt --all --check
```

Flutter app (from `app/`): `flutter analyze` and `flutter test`. Device tests need a phone:
`flutter test integration_test/session_test.dart -d <ip:port>`. After changing `crates/vault-bridge/src/api/`, run
`flutter_rust_bridge_codegen generate` in `app/`, then `cargo fmt --all`.

Fuzzing needs nightly and Linux/WSL: `cd crates/vault-core && cargo +nightly fuzz run parse_header`.

## Using the CLI

```sh
cargo install --path crates/vault-cli          # installs `rvault`
rvault init --path ~/Dropbox/vault.rvault      # becomes the default vault
rvault add --title GitHub --user alice --url https://github.com --gen
rvault get github                              # copies the password, clears it after 20 s
rvault get github --field username             # or url, notes, totp, password, <custom field>
rvault ls --json | jq '.[].title'
rvault edit github                             # field by field; Enter keeps a value
rvault edit github --set tags=work,code        # non-secret fields only
rvault rm github
rvault gen --passphrase -w 6
rvault verify                                  # integrity, KDF cost, conflict copies, backups
```

- The master password is only ever read from the console, or from stdin with `--password-stdin`
  (one secret per line, for scripts). No flag takes it, so it never lands in shell history.
- **Git Bash / mintty on Windows** has no real console for hidden input: use PowerShell or Windows
  Terminal, run `winpty rvault …`, or pass `--password-stdin`.
- Copied passwords are kept out of Windows clipboard history and cloud sync, marked concealed on macOS,
  and hinted to KDE's history on Linux. A small background `rvault` process clears the clipboard
  after `clipboard_clear_secs`, only if it still holds what was copied.
- Vault selection: `--vault` > `RVAULT_PATH` > `vault_path` in `config.toml`
  (`RVAULT_CONFIG_DIR` / `RVAULT_DATA_DIR` move the config and local data, e.g. for tests).
- Exit codes: 0 ok, 1 error, 2 usage, 3 wrong password or corrupted file, 4 vault locked, 5 no or ambiguous match.

### Manual check on a new machine

1. `rvault init`, then `rvault add --title Test --gen`.
2. `rvault get test`, paste somewhere: it works. Wait 20 s, paste again: nothing.
3. Windows: Win+V shows no entry for the password.
4. Copy something else within 20 s of `get`: it is **not** cleared.

## Phone app (Android)

Needs Flutter (stable), the Android SDK and a Rust toolchain with the Android targets
(`rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android`, plus
`i686-linux-android` for debug builds).

```sh
cd app
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Setup on the phone (Google Drive, Android 8+):

1. **New vault:** "Create a new vault", choose a folder in Drive, set a master password.
   **Existing vault** (for example made by the CLI): "Choose an existing vault file", pick the `.rvault` file in Drive.
2. Unlock with the master password; accept the fingerprint offer if you want it. The master password is asked again
   every 14 days (changeable in Settings).
3. Edits are saved at once: the app merges the Drive file, saves on the phone, uploads and reads the upload back.
   If Drive cannot be reached, the edit stays on the phone and is retried at the next unlock or when you return to the app.

Things to know:

- **The master password cannot be recovered.** There is no reset.
- Drive gives the app one file, not a folder, so conflict copies are not found automatically:
  Settings has "Merge from another file".
- Keyboards keep their own clipboard history that the app cannot clear. Turn it off in your keyboard's settings.
- Changing the master password needs Drive to be reachable, and the other devices then need the new password.
- Details and known limits: [docs/DESIGN.md](docs/DESIGN.md), Appendix D.

### Manual check, phone and PC with Google Drive

Use a test vault and a test password only.

1. A vault made by the CLI on the PC (`rvault init --path <Drive folder>`, then `rvault add ...`) opens on the phone.
2. A phone edit shows up in `rvault ls` once Drive has synced (point `--vault` at the synced file).
3. PC and phone edit different entries while one is offline, then both sync: both edits survive.
4. Fingerprint unlock works. After adding a new fingerprint in Android settings, the app asks for the master password.
5. The screenshot and the recent-apps preview are blank.
6. A copied password is gone from the clipboard after the configured time, also with the app in the background.
7. Airplane mode: edit an entry, close the app completely, go back online, unlock: the edit reaches Drive.
8. Return to the app after a PC edit: the new entry appears with the "merged from Drive" notice.
9. Settings: change the timers and the language, merge a copy made by the CLI, restore a backup.

## What it protects against, and what it does not

- A stolen vault file is only as strong as the master password (Argon2id, 64 MiB, t=3).
- **Malware on a device while the vault is unlocked is out of scope.** Nothing can stop it.
- A device that has not synced for longer than `tombstone_retention_days` (default 365) can bring
  entries deleted elsewhere back to life when it next saves.
- The `<vault>.rvault.lock` file next to the vault is an OS file lock for this machine only. Sync clients
  may upload it; that is harmless. Concurrent edits from different machines are handled by merge, not the lock.
- Backups are kept locally (`directories` data dir, outside the sync folder): the 10 newest, plus the
  newest of each day for 30 days.
- Each device also keeps a **mirror**: its own last written copy of the vault, next to the backups. If the
  sync service ever overwrites the shared file with a stale copy, the next `rvault` command restores this
  device's changes from the mirror, saves them back and says so. Replacing the vault with an older file by
  hand therefore does not make devices forget newer entries; use `rvault backup restore` for that.

## License

Licensed under either of [Apache License, Version 2.0](LICENSE-APACHE) or [MIT license](LICENSE-MIT), at your option.
The EFF wordlist keeps its own license, see below.

## Third-party data

`crates/vault-core/src/wordlist/eff_large.txt` is the EFF Large Wordlist for passphrases by the
Electronic Frontier Foundation (https://www.eff.org/dice), licensed under
[CC BY 3.0 US](https://creativecommons.org/licenses/by/3.0/us/). Unmodified.
SHA-256 `addd35536511597a02fa0a9ff1e5284677b8883b83e986e43f15a3db996b903e`.
