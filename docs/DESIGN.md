# rvault — Thiết kế & Đặc tả

> Trình quản lý mật khẩu cá nhân: lõi Rust dùng chung cho CLI (máy tính) và app Flutter (Android/iOS).
> Tài liệu này là nguồn sự thật (source of truth) cho việc triển khai. Tên `rvault` là tạm, có thể đổi.

---

## 0. Ghi chú cho người/agent triển khai

- Làm theo **thứ tự milestone** ở mục 12. Không bắt đầu milestone sau khi milestone trước chưa có test xanh.
- **Không tự chế mật mã.** Chỉ dùng các crate liệt kê ở mục 3. Không đổi thuật toán/tham số mặc định nếu chưa cập nhật tài liệu này.
- `vault-core` phải có `#![forbid(unsafe_code)]`.
- Mọi thay đổi định dạng file ⇒ tăng `format_version` + viết migration + cập nhật mục 4.
- Ưu tiên an toàn dữ liệu (không mất vault) **ngang bằng** với bảo mật.
- Rust edition 2024, stable toolchain. `cargo clippy -- -D warnings` và `cargo fmt --check` phải sạch.

---

## 1. Mục tiêu & Phi mục tiêu

### Mục tiêu
1. Lưu mật khẩu, username, URL, ghi chú, TOTP, trường tuỳ chỉnh — mã hoá toàn bộ trong **một file vault**.
2. Dùng hằng ngày trên máy tính (CLI) và điện thoại (Flutter app).
3. Đồng bộ qua thư mục cloud bất kỳ (Google Drive, Dropbox, iCloud Drive, Syncthing…) — **không có server riêng**.
4. Sửa trên nhiều thiết bị **không bao giờ mất dữ liệu** (merge tự động).
5. Mở khoá bằng sinh trắc học trên điện thoại.
6. Tự điền (autofill) trên Android & iOS (milestone sau).

### Phi mục tiêu (ít nhất ở v1)
- Server đồng bộ riêng, tài khoản online, chia sẻ vault giữa nhiều người.
- Browser extension (có thể cân nhắc sau qua native messaging tới CLI).
- Tương thích định dạng KeePass (đã quyết định dùng định dạng riêng).

---

## 2. Kiến trúc

Cargo workspace:

```
rvault/
├── Cargo.toml              # [workspace]
├── crates/
│   ├── vault-core/         # định dạng file, crypto, model, merge, generator, TOTP. Thuần Rust, không I/O UI.
│   ├── vault-cli/          # binary `rvault`
│   ├── vault-bridge/       # API cho flutter_rust_bridge v2
│   └── vault-ffi/          # (M5) API UniFFI cho Kotlin/Swift (autofill native)
├── app/                    # Flutter app
├── docs/
│   └── DESIGN.md           # tài liệu này
└── test-vectors/           # file vault mẫu + kết quả mong đợi (golden tests)
```

Nguyên tắc:
- Mọi logic nghiệp vụ nằm trong `vault-core`. `vault-cli`, `vault-bridge`, `vault-ffi` chỉ là lớp mỏng.
- `vault-bridge` và `vault-ffi` bọc **cùng một** API public của `vault-core`.

---

## 3. Crate phụ thuộc chính

| Mục đích | Crate |
|---|---|
| KDF | `argon2` (Argon2id) |
| AEAD | `chacha20poly1305` (`XChaCha20Poly1305`) |
| Ngẫu nhiên | `rand` + `rand::rngs::OsRng` (hoặc `getrandom`) |
| Bí mật trong RAM | `zeroize`, `secrecy` (thực tế: chỉ `zeroize`, xem A.7) |
| Serialize | `serde`, `serde_json` |
| UUID | `uuid` (v4) |
| Lỗi | `thiserror` (core), `anyhow` (cli) |
| Khoá file | `fd-lock` |
| TOTP | `totp-rs` (hoặc tự cài HMAC theo RFC 6238 dùng `hmac` + `sha1`/`sha2`) |
| Base32 | `data-encoding` |
| CLI | `clap` (derive), `rpassword`, `arboard`, `directories`, `toml`, `zxcvbn` (độ mạnh master password) |
| Test | `proptest`, `tempfile`, `cargo-fuzz`, `assert_cmd` + `predicates` (test CLI) |

---

## 4. Định dạng file vault (`.rvault`)

### 4.1 Phân cấp khoá

```
master password ──Argon2id(salt, params)──► KEK (32 byte)
                                              │
                              XChaCha20-Poly1305 wrap
                                              ▼
                     Vault Key (VK, 32 byte ngẫu nhiên, sinh 1 lần khi tạo vault)
                                              │
                              XChaCha20-Poly1305
                                              ▼
                                   payload (JSON của Vault)
```

Lý do có VK riêng:
- Đổi master password chỉ cần wrap lại VK, không đổi phần còn lại.
- App điện thoại lưu **VK** trong Keychain/Keystore (yêu cầu sinh trắc học) ⇒ mở khoá không cần chạy Argon2 (quan trọng cho autofill extension iOS bị giới hạn RAM).

### 4.2 Bố cục nhị phân (little-endian)

| Offset | Kích thước | Trường | Ghi chú |
|---|---|---|---|
| 0 | 8 | `magic` | ASCII `RVAULT\0\x01` |
| 8 | 2 | `format_version` | u16, hiện tại = `1` |
| 10 | 1 | `kdf_id` | `1` = Argon2id v0x13 |
| 11 | 4 | `kdf_m_cost_kib` | u32 |
| 15 | 4 | `kdf_t_cost` | u32 |
| 19 | 1 | `kdf_p_cost` | u8 |
| 20 | 32 | `kdf_salt` | ngẫu nhiên |
| 52 | 1 | `aead_id` | `1` = XChaCha20-Poly1305 |
| 53 | 24 | `wrap_nonce` | nonce khi wrap VK |
| 77 | 48 | `wrapped_vk` | 32 byte VK + 16 byte tag |
| 125 | 24 | `body_nonce` | **mới mỗi lần lưu** |
| 149 | 8 | `body_len` | u64, độ dài ciphertext (gồm tag) |
| 157 | `body_len` | `body_ciphertext` | |

- **Header** = byte `[0, 157)`.
- AAD khi wrap VK = `header[0..53]` (magic → aead_id).
- AAD khi mã hoá body = `header[0..157]` (toàn bộ header, gồm cả wrapped_vk & body_nonce).
  ⇒ sửa bất kỳ byte nào của header đều làm giải mã thất bại.
- Không có byte thừa sau body; có ⇒ lỗi `InvalidFormat`.

### 4.3 Tham số Argon2id

- Mặc định: `m = 65536 KiB (64 MiB)`, `t = 3`, `p = 1`.
- Khi **đọc**, từ chối nếu ngoài khoảng: `m ∈ [19456, 1048576]`, `t ∈ [1, 20]`, `p ∈ [1, 8]` (chống DoS và chống hạ cấp).
- CLI có lệnh `rvault kdf --m … --t … --p …` để đổi (rewrap VK).

### 4.4 Quy tắc nonce

- `wrap_nonce`: sinh mới mỗi lần wrap (tạo vault / đổi mật khẩu / đổi KDF).
- `body_nonce`: sinh mới bằng `OsRng` **mỗi lần ghi file**. Không bao giờ dùng lại.
- Nonce 24 byte ngẫu nhiên của XChaCha là đủ an toàn, không cần counter.

### 4.5 Lỗi khi mở

- Sai mật khẩu và file bị sửa **không phân biệt được** (AEAD fail) ⇒ một lỗi duy nhất `WrongPasswordOrCorrupted`.
- `format_version` > hỗ trợ ⇒ `UnsupportedVersion { found, max }`.

---

## 5. Mô hình dữ liệu (payload plaintext, JSON)

Mọi timestamp: `i64` milliseconds Unix UTC.

```rust
struct Vault {
    schema_version: u32,              // = 1, độc lập với format_version
    vault_id: Uuid,                   // cố định từ lúc tạo; merge chỉ cho phép cùng vault_id
    entries: BTreeMap<Uuid, Entry>,
    tombstones: BTreeMap<Uuid, Tombstone>,
    settings: VaultSettings,
}

struct Entry {
    id: Uuid,
    kind: EntryKind,                  // Login | SecureNote | Card | Identity (v1: Login, SecureNote)
    title: String,
    username: Option<String>,
    password: Option<Secret>,         // Secret = String bọc zeroize khi drop
    urls: Vec<String>,
    notes: Option<Secret>,
    totp: Option<TotpConfig>,         // secret base32, digits, period, algorithm
    tags: Vec<String>,
    favorite: bool,
    custom_fields: Vec<CustomField>,  // { name, value: Secret, hidden: bool }
    password_history: Vec<PasswordHistoryItem>, // { password, replaced_at }, tối đa 20, mới nhất trước
    created_at: i64,
    modified_at: i64,
    modified_by: DeviceId,            // String ngắn, sinh ngẫu nhiên per-device, lưu ở config local
}

struct Tombstone { id: Uuid, deleted_at: i64, deleted_by: DeviceId }

struct VaultSettings {
    tombstone_retention_days: u32,    // mặc định 365
    settings_modified_at: i64,
}
```

- `Debug` của `Secret`, `Entry`, `Vault` **phải redact** (in `***`).
- Thêm trường mới: dùng `#[serde(default)]` để file cũ vẫn đọc được; trường lạ phải được **giữ nguyên** khi ghi lại (dùng `#[serde(flatten)] extra: serde_json::Map` ở `Entry` và `Vault`) để app cũ không xoá dữ liệu của app mới.

### 5.1 Đồng hồ

`modified_at` khi sửa = `max(now_ms, previous.modified_at + 1)` ⇒ đơn điệu tăng trên cùng entry kể cả khi đồng hồ máy lệch lùi.

---

## 6. Đồng bộ & Merge

### 6.1 Mô hình

- File vault nằm trong thư mục do người dùng chọn (thường là thư mục cloud). Ứng dụng không biết dịch vụ sync là gì.
- Hai nguồn xung đột:
  1. File trên đĩa thay đổi giữa lúc mở và lúc lưu (thiết bị khác đã sync về).
  2. Dịch vụ sync tạo file “conflicted copy” (vd `vault (conflicted copy 2026-12-04).rvault`, `vault.sync-conflict-*.rvault`).

### 6.2 Thuật toán `merge(a, b) -> Vault`

Yêu cầu: **giao hoán, kết hợp, luỹ đẳng** (`merge(a,b) == merge(b,a)`, `merge(a,merge(b,c)) == merge(merge(a,b),c)`, `merge(a,a) == a`).

Với mỗi `id` xuất hiện ở bất kỳ đâu:

1. **Entry ở cả hai bên** → chọn bản thắng theo khoá `(modified_at, modified_by)` lớn hơn (so sánh từ điển).
   - Nếu `password` của bản thua khác bản thắng và chưa có trong `password_history` của bản thắng ⇒ thêm vào history với `replaced_at = loser.modified_at`.
   - `password_history` = hợp hai bên, khử trùng theo `(password, replaced_at)`, sắp xếp giảm dần, cắt còn 20.
   - Lưu ý tính giao hoán: kết quả không phụ thuộc thứ tự đối số.
2. **Entry vs Tombstone** (bất kể bên nào):
   - `tombstone.deleted_at >= entry.modified_at` ⇒ entry bị xoá, giữ tombstone.
   - Ngược lại ⇒ giữ entry, bỏ tombstone (entry được sửa sau khi bị xoá ở máy khác).
3. **Tombstone ở cả hai** → giữ cái có `deleted_at` lớn hơn.
4. **Chỉ một bên có** → giữ nguyên.
5. `settings`: bản có `settings_modified_at` lớn hơn thắng.
6. `vault_id` khác nhau ⇒ lỗi `VaultMismatch`, không merge.

### 6.3 Dọn tombstone

Khi lưu, xoá tombstone cũ hơn `tombstone_retention_days`. Ghi rõ trong README: thiết bị không đồng bộ quá thời hạn này có thể làm entry đã xoá “sống lại”.

### 6.4 Quy trình lưu (bắt buộc)

```
save():
  1. Lấy khoá file độc quyền (fd-lock) trên `<vault>.lock`.
  2. Nếu file trên đĩa tồn tại và hash(nội dung) != hash lúc load gần nhất:
        đọc + giải mã bằng VK hiện có → merge vào bản trong RAM.
  3. Dọn tombstone hết hạn.
  4. Tạo backup bản trên đĩa hiện tại (mục 7.2).
  5. Ghi atomic (mục 7.1) với body_nonce mới.
  6. Cập nhật hash đã biết. Nhả khoá.
  → trả về SaveReport { merged_from_disk: bool, entries_changed: usize }
```

### 6.5 Phát hiện conflicted copy

- Khi mở vault, quét cùng thư mục tìm file khớp pattern (cấu hình được) có cùng `vault_id`.
- CLI: in cảnh báo + gợi ý `rvault merge <file>`. App: hiện banner “Có bản xung đột — gộp?”.
- Sau khi merge thành công, **không tự xoá** file conflict; hỏi người dùng (hoặc chuyển vào thư mục backup).

---

## 7. An toàn dữ liệu

### 7.1 Ghi atomic

1. Ghi vào `<dir>/.<name>.tmp-<random>` cùng thư mục.
2. `flush` + `sync_all()` file tạm.
3. Đọc lại file tạm, giải mã thử bằng VK ⇒ phải ra đúng payload (verify-after-write).
4. `rename` đè file đích.
5. `sync_all()` thư mục cha (trên Unix).
6. Lỗi ở bất kỳ bước nào ⇒ xoá file tạm, file gốc giữ nguyên.

### 7.2 Backup

- Thư mục backup **local, không nằm trong thư mục sync** (mặc định: data dir của app theo `directories`, ví dụ `~/.local/share/rvault/backups/<vault_id>/`).
- Tên: `<timestamp>.rvault`. Giữ: 10 bản gần nhất + 1 bản/ngày trong 30 ngày (cấu hình được).
- Backup là bản sao byte-for-byte của file đã mã hoá ⇒ không lộ gì thêm.
- CLI: `rvault backup list`, `rvault backup restore <file>`.

---

## 8. API public của `vault-core`

Phác thảo (có thể chỉnh chi tiết, giữ tinh thần):

```rust
pub struct KdfParams { pub m_cost_kib: u32, pub t_cost: u32, pub p_cost: u8 }
pub struct VaultKey(/* SecretBox<[u8; 32]> */);

pub struct UnlockedVault { /* path, vault, vk, header, known_hash, device_id */ }

impl UnlockedVault {
    pub fn create(path: &Path, password: &SecretString, kdf: KdfParams, device: DeviceId) -> Result<Self>;
    pub fn open(path: &Path, password: &SecretString, device: DeviceId) -> Result<Self>;
    pub fn open_with_key(path: &Path, vk: &VaultKey, device: DeviceId) -> Result<Self>;
    pub fn vault_key(&self) -> &VaultKey;          // để app lưu vào Keychain/Keystore

    pub fn list(&self, filter: &Filter) -> Vec<EntrySummary>; // KHÔNG chứa password/notes
    pub fn get(&self, id: Uuid) -> Option<&Entry>;
    pub fn add(&mut self, draft: EntryDraft) -> Uuid;
    pub fn update(&mut self, id: Uuid, patch: EntryPatch) -> Result<()>;
    pub fn delete(&mut self, id: Uuid) -> Result<()>; // tạo tombstone

    pub fn save(&mut self) -> Result<SaveReport>;
    pub fn reload(&mut self) -> Result<()>;           // merge từ đĩa không ghi
    pub fn merge_file(&mut self, other: &Path, password_or_key: Credential) -> Result<MergeReport>;
    pub fn find_conflict_copies(&self) -> Result<Vec<PathBuf>>;

    pub fn change_password(&mut self, new: &SecretString, kdf: Option<KdfParams>) -> Result<()>;
}

pub fn merge(a: &Vault, b: &Vault) -> Result<Vault>;  // hàm thuần, dễ property-test

pub mod generator {
    pub struct PasswordOpts { length, lowercase, uppercase, digits, symbols, exclude_ambiguous, min_each_class }
    pub fn password(opts: &PasswordOpts) -> SecretString;   // OsRng, rejection sampling không bias
    pub struct PassphraseOpts { words, separator, capitalize, add_digit }
    pub fn passphrase(opts: &PassphraseOpts) -> SecretString; // EFF large wordlist nhúng sẵn
    pub fn entropy_bits(...) -> f64;
}

pub mod totp {
    pub fn code(cfg: &TotpConfig, unix_secs: u64) -> (String, u32 /* giây còn lại */);
    pub fn parse_otpauth_uri(uri: &str) -> Result<TotpConfig>;
}

pub mod search { /* fuzzy match title/username/url/tags */ }
pub mod import { /* M4: Bitwarden JSON, 1Password 1PUX/CSV, generic CSV */ }
```

`Error` (thiserror): `WrongPasswordOrCorrupted`, `UnsupportedVersion`, `InvalidFormat(String)`, `KdfParamsOutOfRange`, `VaultMismatch`, `EntryNotFound`, `Locked` (không lấy được file lock), `Io(std::io::Error)`, `Serde(..)`.

---

## 9. CLI (`rvault`)

### 9.1 Cấu hình

- File: `<config_dir>/rvault/config.toml` — `vault_path`, `device_id` (sinh lần đầu), `clipboard_clear_secs = 20`, `backup` policy, `conflict_patterns`.
- Biến môi trường `RVAULT_PATH` ghi đè `vault_path`. Cờ `--vault <path>` ghi đè tất cả.

### 9.2 Lệnh

```
rvault init [--path P]                      tạo vault mới (nhập mật khẩu 2 lần, cảnh báo nếu yếu)
rvault add [--title T] [--user U] [--url X]… [--gen | --prompt-password] [--note] [--totp URI]
rvault get <query> [--show] [--field F] [--totp]   mặc định copy password vào clipboard rồi tự xoá
rvault edit <query>                         sửa tương tác (hoặc --set field=value)
rvault rm <query> [--yes]
rvault ls [--tag T] [--json]                không in bí mật
rvault search <text>
rvault history <query>                      lịch sử mật khẩu
rvault gen [-l 20] [--no-symbols] [--passphrase -w 6] [--copy]
rvault merge <file>
rvault passwd                               đổi master password
rvault kdf [--m] [--t] [--p]
rvault backup list | restore <file>
rvault import <format> <file>               (M4)
rvault export --plaintext <file>            (M4, bắt gõ xác nhận, cảnh báo đỏ)
rvault verify                               mở + kiểm tra toàn vẹn, liệt kê conflict copy
rvault shell                                (tuỳ chọn) REPL mở khoá 1 lần, tự khoá sau N phút idle
```

Quy tắc:
- **Không bao giờ** nhận master password qua tham số dòng lệnh. Chỉ `rpassword` hoặc stdin khi có `--password-stdin` (cho script).
- `<query>` khớp UUID, tiền tố UUID, hoặc fuzzy title; nhiều kết quả ⇒ cho chọn.
- Clipboard: sau `clipboard_clear_secs`, chỉ xoá nếu nội dung vẫn là thứ ta đã copy. Process con nền (detached) đảm nhiệm việc xoá.
- Output máy đọc được: `--json` cho `ls`, `search`, `get --field`.

---

## 10. App Flutter

### 10.1 Bridge (`vault-bridge`, flutter_rust_bridge v2)

- `UnlockedVault` được giữ phía Rust dưới dạng opaque handle; Dart chỉ giữ handle.
- `list()` trả `EntrySummary` (không bí mật). Mật khẩu chỉ lấy qua `reveal_password(id)` / `copy_password(id)` khi người dùng thao tác.
- Hạn chế đã biết: String phía Dart không xoá được khỏi RAM ⇒ giảm thiểu thời gian & số lần bí mật đi qua Dart.
- Argon2 chạy trên isolate/thread nền, có loading indicator.

### 10.2 Màn hình (v1)

1. Onboarding: tạo vault mới **hoặc** chọn file vault có sẵn (qua file picker / SAF trên Android, document picker trên iOS; giữ quyền truy cập lâu dài).
2. Mở khoá: master password; bật tuỳ chọn sinh trắc học.
3. Danh sách: tìm kiếm, lọc tag, favorite.
4. Chi tiết entry: copy username/password/TOTP (đếm ngược), hiện/ẩn, mở URL.
5. Thêm/sửa entry + trình sinh mật khẩu.
6. Cài đặt: auto-lock, thời gian xoá clipboard, đổi master password, xem backup, xử lý conflict.

### 10.3 Bảo mật app

- **Sinh trắc học:** lưu VK trong
  - Android: Keystore, khoá yêu cầu `setUserAuthenticationRequired(true)` + BiometricPrompt (ví dụ qua `flutter_secure_storage` có biometric hoặc plugin chuyên dụng). Khoá bị vô hiệu khi thêm vân tay mới ⇒ yêu cầu nhập lại master password.
  - iOS: Keychain với `kSecAccessControlBiometryCurrentSet`, `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.
  - Bắt buộc nhập master password lại mỗi N ngày (mặc định 14) để người dùng không quên.
- Auto-lock khi vào nền > X giây (mặc định 30s) và sau idle Y phút. Khoá = drop handle Rust (zeroize).
- Android: `FLAG_SECURE` (chặn chụp màn hình/app switcher). iOS: che màn hình khi `inactive`.
- Clipboard: Android 13+ đặt `ClipDescription.EXTRA_IS_SENSITIVE`; iOS dùng `UIPasteboard` với `localOnly` + `expirationDate`. Tự xoá sau thời gian cấu hình.
- Không log bí mật; tắt log ở release.

### 10.4 Đồng bộ trên điện thoại

- Đọc/ghi file vault qua quyền truy cập file người dùng đã cấp (Android SAF URI, iOS security-scoped bookmark). Lưu ý: một số provider (Google Drive qua SAF) không hỗ trợ rename atomic ⇒ fallback: ghi đè trực tiếp **sau khi** đã có backup local + verify-after-write; tài liệu hoá rủi ro.
- Kiểm tra thay đổi trên đĩa khi app trở lại foreground và trước mỗi lần lưu (mục 6.4).

---

## 11. Autofill native (M5)

- Tạo `vault-ffi` bằng **UniFFI**, bọc cùng API `vault-core` (chỉ phần cần: `open_with_key`, `search_by_url/package`, `get credential`).
- **Android:** `AutofillService` (Kotlin) trong cùng app. Gọi Rust qua UniFFI. Mở khoá bằng BiometricPrompt → VK từ Keystore. Khớp theo package name / web domain.
- **iOS:** `ASCredentialProviderViewController` extension (Swift). Dùng **App Group** để truy cập bản sao/bookmark file vault và **Keychain access group** để lấy VK. Extension có giới hạn RAM chặt ⇒ **không chạy Argon2, không nhúng Flutter** trong extension; chỉ dùng `open_with_key`. Đồng bộ `ASCredentialIdentityStore` (chỉ chứa domain + username, không chứa mật khẩu) mỗi khi vault thay đổi.
- Hỗ trợ passkey: ngoài phạm vi v1.

---

## 12. Milestones

| # | Nội dung | Điều kiện xong |
|---|---|---|
| **M1** | `vault-core`: định dạng file, crypto, model, merge, atomic write, backup, generator, TOTP | Toàn bộ test mục 13 xanh; có test vectors |
| **M2** | `vault-cli` đầy đủ mục 9 (trừ import/export) | Dùng được hằng ngày trên macOS/Linux/Windows |
| **M3** | App Flutter v1 (mục 10), xong cho Android: xem Phụ lục D | Mở/sửa/lưu cùng file với CLI; merge hoạt động qua Drive/Syncthing |
| **M4** | Import (Bitwarden JSON, 1Password, CSV), export, health check (mật khẩu yếu/trùng), TOTP UI | |
| **M5** | Autofill Android + iOS (mục 11) | |

---

## 13. Kiểm thử & chất lượng

- **Unit:** tạo/mở vault; sai mật khẩu; sửa 1 byte bất kỳ ở header/body ⇒ `WrongPasswordOrCorrupted`; byte thừa ⇒ lỗi; tham số KDF ngoài khoảng ⇒ lỗi; đổi mật khẩu rồi mở lại; mỗi lần lưu `body_nonce` khác nhau.
- **Property test (proptest) cho `merge`:** giao hoán, kết hợp, luỹ đẳng; không mất entry nào trừ khi có tombstone mới hơn; password bản thua luôn nằm trong history.
- **Kịch bản sync:** 2 “thiết bị” cùng mở 1 file, mỗi bên sửa/xoá khác nhau, lưu lần lượt ⇒ kết quả = merge kỳ vọng.
- **Atomic write:** mô phỏng lỗi giữa chừng (inject lỗi ở từng bước) ⇒ file gốc nguyên vẹn.
- **Golden test vectors:** `test-vectors/v1/*.rvault` + password + JSON kỳ vọng; giữ vĩnh viễn để đảm bảo phiên bản mới đọc được file cũ. (Tham số KDF cho test: xem phụ lục A.9.)
- **Fuzz (`cargo-fuzz`):** parser header và hàm open với input ngẫu nhiên — không panic.
- **Generator:** kiểm tra phân phối không bias (chi-square thô), luôn thoả `min_each_class`.
- **TOTP:** test vector RFC 6238.
- **CI:** `fmt`, `clippy -D warnings`, `test`, `cargo audit`, `cargo deny` (license + advisories).

---

## 14. Mô hình mối đe doạ (tóm tắt)

| Mối đe doạ | Biện pháp |
|---|---|
| Kẻ lấy được file vault (cloud bị lộ) | Argon2id + AEAD; độ mạnh phụ thuộc master password ⇒ cảnh báo mật khẩu yếu khi `init` |
| Sửa file / hạ cấp tham số | Header nằm trong AAD; giới hạn tham số khi đọc |
| Mất dữ liệu do sync/ghi lỗi | Merge CRDT-like, atomic write, verify-after-write, backup local |
| Bí mật rò qua RAM/log/clipboard/screenshot | zeroize, redact Debug, tự xoá clipboard, FLAG_SECURE, auto-lock |
| Malware trên máy đang mở khoá | **Ngoài phạm vi** — không chống được, ghi rõ trong README |

---

## 15. Câu hỏi mở

1. Tên chính thức của dự án?
2. Có cần hỗ trợ nhiều vault cùng lúc ở app/CLI không?
3. Có làm app desktop bằng Flutter (thay/bổ sung CLI) không?
4. ~~Có cần keyfile làm yếu tố thứ hai?~~ **Đã quyết định (2026-12-04): không có keyfile ở v1.** Định dạng giữ nguyên mục 4.2; nếu thêm sau ⇒ `format_version = 2` + migration.
5. Danh sách pattern tên file conflict của các dịch vụ sync bạn thực sự dùng. (Tạm dùng mặc định ở phụ lục A.6.)

---

## Phụ lục A — Làm rõ khi triển khai M1 (2026-12-04)

Các điểm dưới đây lấp chỗ trống hoặc sửa chỗ mâu thuẫn mà test phát hiện; phần trên giữ nguyên để đối chiếu.

**A.1 Tie-break khi merge.** Hai phiên bản entry có cùng `(modified_at, modified_by)` nhưng nội dung khác ⇒ so tiếp bytes JSON chính tắc (bỏ `password_history`). Tombstone cùng `deleted_at` ⇒ so `deleted_by`. Nếu không, `merge` mất tính giao hoán.

**A.2 Password history là map `password → replaced_at mới nhất`** (sửa §6.2 ý 1). Khử trùng theo mật khẩu, không theo cặp `(password, replaced_at)`; bỏ mật khẩu hiện tại khỏi history **ở cuối** phép merge, không phải ở bước giữa. Lý do: luật "thêm nếu chưa có trong history" xét ở bước trung gian làm `merge` mất tính kết hợp khi gộp 3 bản (bản thắng tạm thời khác bản thắng cuối). Hệ quả: dùng lại một mật khẩu cũ thì nó biến khỏi history.

**A.3 Không cắt history còn 20 bên trong `merge`.** Proptest tìm được phản ví dụ: cắt top-20 xen kẽ với việc bỏ mật khẩu hiện tại làm kết quả phụ thuộc thứ tự gộp. Việc cắt chuyển sang `Vault::compact()`, chạy trong `save()` cùng với dọn tombstone. `update()` cục bộ vẫn cắt ngay.

**A.4 Tính kết hợp khi có tombstone ở giữa.** Nếu một tombstone thắng ở bước trung gian rồi lại thua một bản sửa mới hơn, history của phiên bản bị xoá không được mang theo (xoá là xoá cả bí mật). Vì vậy với tombstone, test kiểm tra kết hợp trên **kết quả quan sát được** (id nào sống/chết, phiên bản nào thắng, settings), còn bằng nhau tuyệt đối (gồm history) được kiểm khi không có tombstone. Trong lịch sử sửa thực tế (bản sau kế thừa bản trước) hai cách hiểu cho cùng kết quả.

**A.5 Đổi mật khẩu ở thiết bị khác.** Khi `save()` merge từ đĩa mà thiết bị này *chưa* tự đổi mật khẩu, lấy luôn header trên đĩa (wrapped VK theo mật khẩu mới). Không làm vậy thì thiết bị mở bằng mật khẩu cũ sẽ ghi đè header cũ lên và âm thầm hoàn tác việc đổi mật khẩu.

**A.6 Pattern conflict mặc định** (`{stem}` = tên file không đuôi, `*` = chuỗi bất kỳ, không phân biệt hoa thường): `{stem} *.rvault` (Dropbox, Google Drive, iCloud), `{stem}.sync-conflict-*.rvault` (Syncthing), `{stem}-*.rvault` (OneDrive). Ứng viên chỉ được nhận khi giải mã được bằng VK và có cùng `vault_id`.

**A.7 Crate.** Không dùng `rand`/`secrecy`: ngẫu nhiên lấy thẳng từ `getrandom` (rejection sampling tự viết, có test), bí mật dùng `Secret` bọc `zeroize::Zeroizing`. TOTP tự cài bằng `hmac` + `sha1`/`sha2` (đúng lựa chọn thứ hai ở mục 3). Thêm `sha2` để băm file cho `known_hash`.

**A.8 API.** `create`/`open` nhận thêm `Options` (thư mục backup, chính sách backup, pattern conflict, thời gian chờ lock) và `open` nhận `Credential::{Password, Key}` thay cho hai hàm `open`/`open_with_key`. Thêm lỗi `InvalidInput(String)` cho tham số người dùng sai (generator, otpauth URI). `change_password` lưu luôn và trả `SaveReport`. Có thêm `restore_backup`.

**A.9 Tham số KDF cho test (sửa 2026-12-04, M2).** Golden vectors và integration test dùng `KdfParams::MIN` (`m=19456, t=1, p=1`), tham số nhỏ nhất bản release chấp nhận. Sàn thấp hơn (8 KiB) chỉ có trong unit test của chính `vault-core` qua `cfg(test)`. Feature `test-params` ban đầu (bật bằng self-dev-dependency) đã bị **bỏ**: khi chạy `cargo test --workspace`, cargo hợp nhất feature nên binary `rvault` bản debug cũng nhận tham số KDF siêu rẻ. Test `release_kdf_floor_applies_outside_unit_tests` giữ quy tắc này. Argon2 được build với `opt-level = 3` ngay cả ở profile dev để test vẫn nhanh.

**A.10 MSRV = Rust 1.88** (code dùng let-chains). Trước đó khai báo nhầm 1.85, khiến resolver không chịu nâng `time` lên bản vá RUSTSEC-2026-0009.

## Phụ lục B — Làm rõ khi triển khai M2 (CLI, 2026-12-04)

**B.1 Độ mạnh master password** (`init`, `passwd`) dùng zxcvbn: điểm 0–1 bị từ chối trừ khi `--allow-weak`; điểm 2 hỏi xác nhận; 3–4 chấp nhận. Tên file vault được coi là từ dễ đoán.

**B.2 Không bí mật nào đi qua argv.** `edit --set` chỉ nhận `title, username, urls, tags, favorite`; `password`, `notes`, `totp` bị từ chối (sẽ nằm trong shell history). `add` có thêm `--totp-prompt` bên cạnh `--totp URI` của spec vì URI chứa secret TOTP.

**B.3 `edit` tương tác** hỏi từng trường theo thứ tự title, username, urls, tags, favorite, password (keep/generate/type/remove), notes (keep/replace/clear), totp (keep/set/remove). Enter giữ giá trị. Không đổi gì ⇒ không lưu. Trường tuỳ chỉnh chưa sửa được ở M2.

**B.4 Nhập liệu khi stdin không phải terminal:** mọi câu trả lời là dòng tiếp theo của stdin; với `--password-stdin` mỗi bí mật cũng là một dòng. Menu chọn khi query mơ hồ không bao giờ tự trả lời ⇒ lỗi kèm danh sách (exit 5).

**B.5 Clipboard:** process con `rvault __clip --secs N` (ẩn) nhận bí mật qua stdin, tự đặt clipboard (giữ quyền sở hữu trên Linux), báo `ok`, chờ N giây rồi xoá nếu nội dung vẫn là bí mật. Windows: `DETACHED_PROCESS | CREATE_NEW_PROCESS_GROUP`; Unix: process group riêng.

**B.6 Exit code:** 0 ok, 1 lỗi khác, 2 sai cú pháp, 3 `WrongPasswordOrCorrupted`, 4 `Locked`, 5 không tìm thấy hoặc mơ hồ.

**B.7 `add` không có `--gen`/`--prompt-password`** ⇒ entry không có mật khẩu (dùng cho ghi chú). Khi `--gen` và stdout là terminal, mật khẩu vừa sinh được copy luôn.

**B.8 Windows PowerShell 5.1** với `$OutputEncoding` UTF-8 chèn BOM vào đầu dữ liệu pipe ⇒ CLI bỏ U+FEFF ở đầu mỗi dòng đọc từ stdin. **Không có console** (không terminal nào, hoặc mintty) ⇒ báo lỗi ngay thay vì để `rpassword` chờ mãi.

**B.9 `rvault shell`** hoãn lại (quyết định 2026-12-04). `import`/`export` thuộc M4.

## Phụ lục C — Bản sao thiết bị (device mirror) và đồng bộ theo byte (M3, 2026-12-04)

**C.1 Vấn đề.** Dịch vụ sync (đặc biệt Google Drive trên Android) có thể đưa cho một thiết bị **bản cache cũ**. Thiết bị đó sửa, merge với bản cũ rồi ghi đè ⇒ entry mà thiết bị khác vừa thêm biến mất khỏi file chung. Merge không cứu được vì nó không bao giờ thấy bản mới hơn. Không có tín hiệu tin cậy nào cho biết bản cache đã cũ.

**C.2 Cách làm.** Mỗi thiết bị giữ bản file *chính nó* ghi gần nhất ở `<data_local>/rvault/mirror/<vault_id>.rvault` (cục bộ, ngoài thư mục sync, đã mã hoá như file vault):
- ghi sau mỗi lần `save()` thành công, sau `create` và `restore_backup` (để restore không bị mirror hoàn tác);
- merge vào bộ nhớ khi `open` và trước mỗi `save` (trường hợp process khác cùng máy vừa lưu); **không** lấy header của mirror (mirror có thể có trước một lần đổi mật khẩu ở máy khác);
- merge là luỹ đẳng nên merge lại bản của chính mình luôn an toàn; nó chỉ đưa lại dữ liệu chính thiết bị này đã ghi. Tombstone mới hơn ở nơi khác vẫn thắng.
- Mirror hỏng hoặc không ghi được **không chặn** việc mở/lưu vault; lỗi được ghi lại (`mirror_problem()`), CLI in cảnh báo.
- `healed_from_mirror()` cho biết số thay đổi được khôi phục khi mở; CLI lưu lại ngay (kể cả với lệnh chỉ đọc như `ls`) và báo cho người dùng.

**C.3 Đồng bộ theo byte** (cho app: Android SAF chỉ đưa URI, không có đường dẫn). File làm việc của app là bản cục bộ trong bộ nhớ riêng của app; file trên Drive chỉ được đọc/ghi nguyên khối:
- `pull(bytes)`: merge một bản từ xa; lấy header của bản đó trừ khi thiết bị này vừa đổi mật khẩu (giống merge từ đĩa trong `save`).
- `file_bytes()`: byte của file đã lưu để upload; lỗi nếu file cục bộ bị thay đổi từ lần lưu cuối.
- `verify_upload(bytes)`: đọc lại sau khi upload phải **trùng từng byte**; bắt được provider bỏ qua truncate (còn đuôi byte cũ) hoặc upload bị cắt.

**C.4 Đánh đổi đã chấp nhận.** Thay file vault bằng một bản cũ hơn (khôi phục revision trên Drive, chép đè bằng tay) không làm các thiết bị "quên": mirror của chúng đưa dữ liệu mới hơn trở lại. Muốn quay lại bản cũ thì dùng `rvault backup restore` (cập nhật cả mirror của thiết bị đó).

**C.5 `strength`** (zxcvbn) chuyển từ CLI vào `vault-core` để app và CLI dùng chung chính sách.


## Phụ lục D — App Android (M3, 2026-12-16)

**D.1 Phạm vi.** Chỉ Android (iOS chờ có máy Mac). Đồng bộ qua **Google Drive** bằng SAF: Drive chỉ đưa *một file* qua URI, không có thư mục nên app không quét conflict copy; thay vào đó có "Gộp từ file khác". Lớp Kotlin tự viết (MethodChannel `rvault/native`) cho SAF, khoá sinh trắc học, clipboard, `FLAG_SECURE`; không dùng plugin cho các việc này. Stack: flutter_bloc (Cubit), get_it, freezed, go_router, flutter_rust_bridge 2.11.1. Giao diện mặc định tiếng Việt, có sẵn bản tiếng Anh (chọn trong Cài đặt).

**D.2 Mở khoá.** File làm việc là bản cục bộ trong bộ nhớ riêng của app, không phải file trên Drive.
1. Đọc file Drive (nếu được). Chưa có bản cục bộ thì chép từ Drive.
2. Mở bản cục bộ bằng master password. Sai password mà Drive có bản khác ⇒ thử bản Drive (mật khẩu có thể đã đổi ở máy khác); sai nữa thì trả lại bản cục bộ như cũ.
3. `pull` bản Drive vào. Có thay đổi hoặc có việc chờ đẩy thì lưu.
Không đọc được Drive vẫn mở được bản cục bộ và báo cho người dùng.

**D.3 Lưu (sau mỗi thêm/sửa/xoá).** `pull` Drive → `save` cục bộ (có backup + mirror) → ghi lên Drive → đọc lại, `verify_upload`. **Không bao giờ upload** nếu không đọc được hoặc không merge được file Drive hiện tại: upload lúc đó sẽ ghi đè thay đổi mà thiết bị chưa từng thấy (kịch bản mất dữ liệu ở C.1).

**D.4 Hàng chờ upload (outbox).** Lõi không cho biết "máy này có gì chưa lên Drive", nên app giữ cờ bền `pendingUpload` (SharedPreferences): bật **trước** khi lưu cục bộ, chỉ tắt **sau** khi upload đọc lại đúng. Nhờ vậy upload hỏng (offline, Drive lỗi, app bị kill) được thử lại ở lần mở khoá hoặc lần quay lại app kế tiếp. Cờ cũng bật khi mirror chữa lại entry lúc mở, và khi tạo vault (file Drive rỗng ⇒ điền từ bản cục bộ). Quay lại app mà chưa bị khoá thì `sync`: có thay đổi từ Drive ⇒ lưu cục bộ và tải lại danh sách; có cờ ⇒ upload.

**D.5 Đổi master password.**
- Hộp thoại hỏi master password hiện tại trước (`check_password` mở lại khoá VK trong header đang giữ trong RAM bằng Argon2, nên mất khoảng 1–1.5 s trên máy yếu). Sai thì dừng ngay, chưa bật cờ `pendingHeader` nào. Kiểm tra này chặn người cầm máy đang mở khoá, không chặn người đã có file và password cũ.
- Chỉ bọc lại VK bằng khoá mới; **VK không đổi** ⇒ vân tay đã đăng ký vẫn dùng được (plan ghi sai là phải đăng ký lại). Hệ quả bảo mật: ai đã biết password cũ và giữ file cũ vẫn lấy được VK và đọc cả file mới. Đổi password không phải là xoay khoá; xoay VK (re-key) chưa có.
- Header không có số phiên bản; khi merge, header của Drive thắng nếu máy này không có thay đổi header "chưa lưu". Nếu đổi password lúc không upload được rồi `pull` bản Drive cũ, password sẽ âm thầm quay về cũ (không mất dữ liệu). Cách giảm thiểu: app **từ chối đổi khi không đọc được Drive**; sau khi đổi chỉ upload, không `pull` lại; nếu upload lỗi thì cờ `pendingHeader` bật và mọi lần thử lại dùng `merge_copy` (chỉ lấy nội dung, giữ header). Khe hở còn lại hẹp: máy khác sửa header cùng lúc. Sửa tận gốc cần bộ đếm thế hệ trong header (đổi format ⇒ tăng `format_version` + migration), chưa làm.

**D.6 Gộp từ file khác.** `UnlockedVault::merge_copy(bytes)` mở bản sao bằng VK (bất kể bản đó tạo dưới password nào) và chỉ merge nội dung, không lấy header. File của vault khác bị từ chối (không giải mã được). Không dùng `pull` cho việc này vì `pull` lấy header của file kia.

**D.7 Giới hạn đã biết.**
- **Lịch sử clipboard của bàn phím** (Gboard, bàn phím hãng) giữ bản sao riêng mà app không xoá được. `EXTRA_IS_SENSITIVE` chỉ khiến bàn phím che chữ. Nên tắt lịch sử clipboard của bàn phím. Lối thoát: autofill (M5).
- Clipboard xoá **thẳng** khi hết giờ (không kiểm tra nội dung), kể cả lúc app ở nền, vì để password nằm lại nguy hiểm hơn xoá nhầm. Process bị Android kill trước giờ hẹn thì không xoá được.
- Chuỗi Dart không xoá khỏi RAM được (10.1); app chỉ giữ bí mật trong state khi người dùng bấm hiện.
- Chỉ đồng bộ lúc mở khoá, lúc quay lại app và lúc lưu; chưa đồng bộ khi app đóng (cần WorkManager) hay định kỳ khi app mở lâu.
- Xoá password/TOTP của entry có sẵn bằng nút xoá cạnh field (để trống vẫn là giữ nguyên); password bị xoá vào lịch sử. Lịch sử password xem ở trang chi tiết. Custom field xem và sửa được (tên không rỗng, không trùng; field ẩn che chữ). Chưa có: sắp xếp lại custom field, TOTP ở dạng nhập tay (chỉ nhận link otpauth).
- Quyền SAF dạng persistable có hạn mức hệ thống; mỗi file chọn thêm (gộp file khác) tốn một chỗ.
- Mất quyền file (xoá dữ liệu Drive, đăng xuất) ⇒ banner và nút chọn lại file; dữ liệu vẫn còn trong bản cục bộ.

**D.8 Đã kiểm trên thiết bị thật (Pixel 7a, Android 17).** SAF ghi đè "wt", vân tay lưu/mở, `FLAG_SECURE` (ảnh chụp đen), tạo/chọn vault trên Drive, mở khoá, auto-lock (nền, idle), TOTP khớp app authenticator, xoá clipboard, link, thêm/sửa/xoá, gộp file khác, backup, đổi password. **Chưa kiểm:** Android 8/8.1; vân tay mới được thêm sau khi bật (`keyInvalidated`).
