# rvault

Personal password manager: one encrypted file, synced through any cloud folder, merged automatically
when several devices edit it. Rust core shared by a CLI and a Flutter app. Full spec: [docs/DESIGN.md](docs/DESIGN.md).

Status: **M1** (`crates/vault-core`) and **M2** (`crates/vault-cli`, the `rvault` command) done. App (M3) not started.

## Build & test

```sh
cargo test --workspace            # unit, property, sync-scenario and golden tests
cargo clippy --workspace --all-targets -- -D warnings
cargo fmt --all --check
```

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

## Third-party data

`crates/vault-core/src/wordlist/eff_large.txt` is the EFF Large Wordlist for passphrases by the
Electronic Frontier Foundation (https://www.eff.org/dice), licensed under
[CC BY 3.0 US](https://creativecommons.org/licenses/by/3.0/us/). Unmodified.
SHA-256 `addd35536511597a02fa0a9ff1e5284677b8883b83e986e43f15a3db996b903e`.
