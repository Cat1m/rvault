#[derive(Debug)]
pub enum ErrorKind {
    WrongPasswordOrCorrupted,
    UnsupportedVersion,
    Locked,
    NotFound,
    VaultMismatch,
    InvalidInput,
    Io,
}

#[derive(Debug)]
pub struct BridgeError {
    pub kind: ErrorKind,
    pub message: String,
}

pub struct LocalPaths {
    pub vault_path: String,
    pub data_dir: String,
    pub device_id: String,
}

pub struct KdfSettings {
    pub m_cost_kib: u32,
    pub t_cost: u32,
    pub p_cost: u8,
}

pub struct EntryItem {
    pub id: String,
    pub title: String,
    pub username: Option<String>,
    pub urls: Vec<String>,
    pub tags: Vec<String>,
    pub favorite: bool,
    pub is_secure_note: bool,
}

pub struct CustomFieldInfo {
    pub name: String,
    pub hidden: bool,
}

pub struct CustomFieldInput {
    pub name: String,
    pub value: String,
    pub hidden: bool,
}

pub struct EntryDetail {
    pub item: EntryItem,
    pub has_password: bool,
    pub has_notes: bool,
    pub has_totp: bool,
    pub custom_fields: Vec<CustomFieldInfo>,
    pub history_count: u32,
    pub modified_at: i64,
}

pub struct NewEntry {
    pub is_secure_note: bool,
    pub title: String,
    pub username: String,
    pub password: String,
    pub urls: Vec<String>,
    pub tags: Vec<String>,
    pub notes: String,
    pub totp_uri: String,
    pub favorite: bool,
    pub custom_fields: Vec<CustomFieldInput>,
}

pub struct HistoryItem {
    pub password: String,
    pub replaced_at: i64,
}

pub struct TotpNow {
    pub code: String,
    pub seconds_left: u32,
    pub period: u32,
}

pub struct SaveResult {
    pub merged_from_disk: bool,
    pub entries_changed: u32,
}

pub struct BackupItem {
    pub path: String,
    pub taken_at: i64,
    pub size: u64,
}

pub struct Generated {
    pub value: String,
    pub entropy_bits: f64,
}

pub enum StrengthVerdict {
    TooWeak,
    Weak,
    Strong,
}

pub struct Strength {
    pub score: u8,
    pub verdict: StrengthVerdict,
    pub hints: Vec<String>,
}

pub struct EntryEdit {
    pub title: String,
    pub username: String,
    pub urls: Vec<String>,
    pub tags: Vec<String>,
    pub favorite: bool,
    pub password: Option<String>,
    pub notes: Option<String>,
    pub totp_uri: Option<String>,
    pub custom_fields: Vec<CustomFieldInput>,
}
