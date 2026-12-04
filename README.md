# rvault

Personal password manager: one encrypted file, synced through any cloud folder, merged automatically
when several devices edit it. Rust core shared by a CLI and a Flutter app. Full spec: [docs/DESIGN.md](docs/DESIGN.md).

Status: **M1** (`crates/vault-core`) done. CLI (M2) and app (M3) not started.

## Build & test

```sh
cargo test --workspace            # unit, property, sync-scenario and golden tests
cargo clippy --workspace --all-targets -- -D warnings
cargo fmt --all --check
```

Fuzzing needs nightly and Linux/WSL: `cd crates/vault-core && cargo +nightly fuzz run parse_header`.

## What it protects against, and what it does not

- A stolen vault file is only as strong as the master password (Argon2id, 64 MiB, t=3).
- **Malware on a device while the vault is unlocked is out of scope.** Nothing can stop it.
- A device that has not synced for longer than `tombstone_retention_days` (default 365) can bring
  entries deleted elsewhere back to life when it next saves.
- The `<vault>.rvault.lock` file next to the vault is an OS file lock for this machine only. Sync clients
  may upload it; that is harmless. Concurrent edits from different machines are handled by merge, not the lock.
- Backups are kept locally (`directories` data dir, outside the sync folder): the 10 newest, plus the
  newest of each day for 30 days.

## Third-party data

`crates/vault-core/src/wordlist/eff_large.txt` is the EFF Large Wordlist for passphrases by the
Electronic Frontier Foundation (https://www.eff.org/dice), licensed under
[CC BY 3.0 US](https://creativecommons.org/licenses/by/3.0/us/). Unmodified.
SHA-256 `addd35536511597a02fa0a9ff1e5284677b8883b83e986e43f15a3db996b903e`.
