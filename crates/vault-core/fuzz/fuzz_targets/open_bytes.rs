#![no_main]
//! Opens arbitrary bytes with a fixed key. Uses the key path (no Argon2) so a fuzzed header
//! with a huge but in-range memory cost cannot stall the fuzzer.
use libfuzzer_sys::fuzz_target;

fuzz_target!(|data: &[u8]| {
    let _ = vault_core::crypto::open_with_key(data, &vault_core::VaultKey::from_bytes([7; 32]));
});
