//! Parser robustness: arbitrary bytes must never panic (stable-toolchain stand-in for cargo-fuzz).
#![allow(clippy::unwrap_used)] // panicking on failure is the point of a test

use proptest::prelude::*;
use vault_core::VaultKey;
use vault_core::crypto::open_with_key;
use vault_core::header::{HEADER_LEN, Header, MAGIC};

proptest! {
    #![proptest_config(ProptestConfig::with_cases(4096))]

    #[test]
    fn random_bytes_never_panic(bytes in prop::collection::vec(any::<u8>(), 0..400)) {
        let _ = Header::parse(&bytes);
        let _ = open_with_key(&bytes, &VaultKey::from_bytes([0; 32]));
    }

    /// Same, but past the magic check so the deeper parsing paths get exercised.
    #[test]
    fn random_bytes_after_valid_magic_never_panic(rest in prop::collection::vec(any::<u8>(), 0..400)) {
        let mut bytes = MAGIC.to_vec();
        bytes.extend_from_slice(&[1, 0, 1]);
        bytes.extend_from_slice(&rest);
        let _ = Header::parse(&bytes);
        let _ = open_with_key(&bytes, &VaultKey::from_bytes([0; 32]));
        prop_assert!(bytes.len() >= HEADER_LEN || Header::parse(&bytes).is_err());
    }
}

/// Integration tests link the library like any other user does, so they must see the real
/// floor. A test-only lower floor must never leak into other crates (e.g. the `rvault` binary
/// built during `cargo test --workspace`).
#[test]
fn release_kdf_floor_applies_outside_unit_tests() {
    use vault_core::KdfParams;
    assert_eq!(KdfParams::MIN_M_COST_KIB, 19_456);
    let tiny = KdfParams {
        m_cost_kib: 8,
        t_cost: 1,
        p_cost: 1,
    };
    assert!(tiny.validate().is_err());
}
