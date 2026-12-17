use std::path::PathBuf;

use uuid::Uuid;
use vault_core::model::{CustomField, Entry, EntryKind};
use vault_core::{
    Credential, DeviceId, EntryDraft, EntryPatch, EntrySummary, Error, Filter, KdfParams, Options,
    Secret, UnlockedVault, VaultKey, backup, clock, totp,
};

use super::types::*;

pub struct VaultSession {
    vault: UnlockedVault,
}

impl From<Error> for BridgeError {
    fn from(e: Error) -> Self {
        let kind = match e {
            Error::WrongPasswordOrCorrupted => ErrorKind::WrongPasswordOrCorrupted,
            Error::UnsupportedVersion { .. } => ErrorKind::UnsupportedVersion,
            Error::Locked => ErrorKind::Locked,
            Error::EntryNotFound => ErrorKind::NotFound,
            Error::VaultMismatch => ErrorKind::VaultMismatch,
            Error::InvalidFormat(_) | Error::InvalidInput(_) | Error::KdfParamsOutOfRange => {
                ErrorKind::InvalidInput
            }
            Error::Io(_) | Error::Serde(_) => ErrorKind::Io,
        };
        Self {
            kind,
            message: e.to_string(),
        }
    }
}

fn not_found(what: &str) -> BridgeError {
    BridgeError {
        kind: ErrorKind::NotFound,
        message: format!("{what} not found"),
    }
}

fn split(paths: LocalPaths) -> (PathBuf, DeviceId, Options) {
    let data = PathBuf::from(paths.data_dir);
    let options = Options {
        backup_root: Some(data.join("backups")),
        mirror_root: Some(data.join("mirror")),
        ..Options::default()
    };
    (
        PathBuf::from(paths.vault_path),
        DeviceId(paths.device_id),
        options,
    )
}

pub fn create_vault(
    paths: LocalPaths,
    password: String,
    kdf: Option<KdfSettings>,
) -> Result<VaultSession, BridgeError> {
    let (path, device, options) = split(paths);
    let kdf = kdf.map_or_else(KdfParams::default, |k| KdfParams {
        m_cost_kib: k.m_cost_kib,
        t_cost: k.t_cost,
        p_cost: k.p_cost,
    });
    let vault = UnlockedVault::create(&path, &Secret::new(password), kdf, device, options)?;
    Ok(VaultSession { vault })
}

pub fn open_with_password(
    paths: LocalPaths,
    password: String,
) -> Result<VaultSession, BridgeError> {
    let (path, device, options) = split(paths);
    let password = Secret::new(password);
    let vault = UnlockedVault::open(&path, Credential::Password(&password), device, options)?;
    Ok(VaultSession { vault })
}

pub fn open_with_key(paths: LocalPaths, key: Vec<u8>) -> Result<VaultSession, BridgeError> {
    let (path, device, options) = split(paths);
    let key = VaultKey::from_bytes(key.try_into().map_err(|_| BridgeError {
        kind: ErrorKind::InvalidInput,
        message: "the vault key must be 32 bytes".into(),
    })?);
    let vault = UnlockedVault::open(&path, Credential::Key(&key), device, options)?;
    Ok(VaultSession { vault })
}

fn item(s: EntrySummary) -> EntryItem {
    EntryItem {
        id: s.id.to_string(),
        title: s.title,
        username: s.username,
        urls: s.urls,
        tags: s.tags,
        favorite: s.favorite,
        is_secure_note: s.kind == EntryKind::SecureNote,
    }
}

fn parse_id(id: &str) -> Result<Uuid, BridgeError> {
    Uuid::parse_str(id).map_err(|_| not_found("entry"))
}

fn present(s: String) -> Option<String> {
    Some(s).filter(|s| !s.is_empty())
}

fn custom_fields(inputs: Vec<CustomFieldInput>) -> Result<Vec<CustomField>, BridgeError> {
    let mut fields: Vec<CustomField> = Vec::with_capacity(inputs.len());
    for input in inputs {
        let name = input.name.trim().to_owned();
        if name.is_empty() || fields.iter().any(|f| f.name == name) {
            return Err(BridgeError {
                kind: ErrorKind::InvalidInput,
                message: "custom field names must be unique and not empty".into(),
            });
        }
        fields.push(CustomField {
            name,
            value: Secret::new(input.value),
            hidden: input.hidden,
        });
    }
    Ok(fields)
}

impl VaultSession {
    fn entry(&self, id: &str) -> Result<&Entry, BridgeError> {
        self.vault
            .get(parse_id(id)?)
            .ok_or_else(|| not_found("entry"))
    }

    pub fn vault_key(&self) -> Vec<u8> {
        self.vault.vault_key().as_bytes().to_vec()
    }

    pub fn list(
        &self,
        query: Option<String>,
        tag: Option<String>,
        favorites_only: bool,
    ) -> Vec<EntryItem> {
        let filter = Filter {
            query,
            tag,
            favorites_only,
        };
        self.vault.list(&filter).into_iter().map(item).collect()
    }

    pub fn detail(&self, id: String) -> Result<EntryDetail, BridgeError> {
        let e = self.entry(&id)?;
        Ok(EntryDetail {
            item: item(e.into()),
            has_password: e.password.is_some(),
            has_notes: e.notes.is_some(),
            has_totp: e.totp.is_some(),
            custom_fields: e
                .custom_fields
                .iter()
                .map(|f| CustomFieldInfo {
                    name: f.name.clone(),
                    hidden: f.hidden,
                })
                .collect(),
            history_count: e.password_history.len() as u32,
            modified_at: e.modified_at,
        })
    }

    pub fn reveal_password(&self, id: String) -> Result<String, BridgeError> {
        let password = self
            .entry(&id)?
            .password
            .as_ref()
            .ok_or_else(|| not_found("password"))?;
        Ok(password.expose().to_owned())
    }

    pub fn reveal_notes(&self, id: String) -> Result<String, BridgeError> {
        let notes = self
            .entry(&id)?
            .notes
            .as_ref()
            .ok_or_else(|| not_found("notes"))?;
        Ok(notes.expose().to_owned())
    }

    pub fn reveal_custom_field(&self, id: String, name: String) -> Result<String, BridgeError> {
        let field = self
            .entry(&id)?
            .custom_fields
            .iter()
            .find(|f| f.name == name);
        Ok(field
            .ok_or_else(|| not_found("field"))?
            .value
            .expose()
            .to_owned())
    }

    pub fn reveal_custom_fields(&self, id: String) -> Result<Vec<CustomFieldInput>, BridgeError> {
        Ok(self
            .entry(&id)?
            .custom_fields
            .iter()
            .map(|f| CustomFieldInput {
                name: f.name.clone(),
                value: f.value.expose().to_owned(),
                hidden: f.hidden,
            })
            .collect())
    }

    pub fn check_password(&self, password: String) -> Result<bool, BridgeError> {
        Ok(self.vault.check_password(&Secret::new(password))?)
    }

    pub fn password_history(&self, id: String) -> Result<Vec<HistoryItem>, BridgeError> {
        let history = &self.entry(&id)?.password_history;
        Ok(history
            .iter()
            .map(|h| HistoryItem {
                password: h.password.expose().to_owned(),
                replaced_at: h.replaced_at,
            })
            .collect())
    }

    pub fn totp_now(&self, id: String) -> Result<TotpNow, BridgeError> {
        let cfg = self
            .entry(&id)?
            .totp
            .as_ref()
            .ok_or_else(|| not_found("TOTP"))?;
        let (code, seconds_left) = totp::code(cfg, (clock::now_ms() / 1000) as u64)?;
        Ok(TotpNow {
            code,
            seconds_left,
            period: cfg.period as u32,
        })
    }

    pub fn add_entry(&mut self, entry: NewEntry) -> Result<String, BridgeError> {
        let custom_fields = custom_fields(entry.custom_fields)?;
        let totp = present(entry.totp_uri)
            .map(|uri| totp::parse_otpauth_uri(&uri))
            .transpose()?;
        let id = self.vault.add(EntryDraft {
            kind: if entry.is_secure_note {
                EntryKind::SecureNote
            } else {
                EntryKind::Login
            },
            title: entry.title,
            username: present(entry.username),
            password: present(entry.password).map(Secret::new),
            urls: entry.urls,
            tags: entry.tags,
            notes: present(entry.notes).map(Secret::new),
            totp,
            favorite: entry.favorite,
            custom_fields,
        });
        Ok(id.to_string())
    }

    pub fn update_entry(&mut self, id: String, edit: EntryEdit) -> Result<bool, BridgeError> {
        let custom_fields = custom_fields(edit.custom_fields)?;
        let totp = match edit.totp_uri {
            None => None,
            Some(uri) => Some(
                present(uri)
                    .map(|u| totp::parse_otpauth_uri(&u))
                    .transpose()?,
            ),
        };
        let patch = EntryPatch {
            title: Some(edit.title),
            username: Some(present(edit.username)),
            urls: Some(edit.urls),
            tags: Some(edit.tags),
            favorite: Some(edit.favorite),
            password: edit.password.map(|p| present(p).map(Secret::new)),
            notes: edit.notes.map(|n| present(n).map(Secret::new)),
            totp,
            custom_fields: Some(custom_fields),
            ..EntryPatch::default()
        };
        Ok(self.vault.update(parse_id(&id)?, patch)?)
    }

    pub fn delete_entry(&mut self, id: String) -> Result<(), BridgeError> {
        Ok(self.vault.delete(parse_id(&id)?)?)
    }

    pub fn save(&mut self) -> Result<SaveResult, BridgeError> {
        let report = self.vault.save()?;
        Ok(SaveResult {
            merged_from_disk: report.merged_from_disk,
            entries_changed: report.entries_changed as u32,
        })
    }

    pub fn pull(&mut self, remote: Vec<u8>) -> Result<u32, BridgeError> {
        Ok(self.vault.pull(&remote)?.entries_changed as u32)
    }

    pub fn merge_copy(&mut self, copy: Vec<u8>) -> Result<u32, BridgeError> {
        Ok(self.vault.merge_copy(&copy)?.entries_changed as u32)
    }

    pub fn file_bytes(&self) -> Result<Vec<u8>, BridgeError> {
        Ok(self.vault.file_bytes()?)
    }

    pub fn verify_upload(&self, uploaded: Vec<u8>) -> Result<(), BridgeError> {
        Ok(self.vault.verify_upload(&uploaded)?)
    }

    pub fn healed_from_mirror(&self) -> u32 {
        self.vault.healed_from_mirror() as u32
    }

    pub fn mirror_problem(&self) -> Option<String> {
        self.vault.mirror_problem().map(str::to_owned)
    }

    pub fn change_password(&mut self, new_password: String) -> Result<SaveResult, BridgeError> {
        let report = self
            .vault
            .change_password(&Secret::new(new_password), None)?;
        Ok(SaveResult {
            merged_from_disk: report.merged_from_disk,
            entries_changed: report.entries_changed as u32,
        })
    }

    pub fn list_backups(&self) -> Result<Vec<BackupItem>, BridgeError> {
        Ok(backup::list(&self.vault.backup_dir()?)?
            .into_iter()
            .map(|b| BackupItem {
                path: b.path.display().to_string(),
                taken_at: b.taken_at,
                size: b.size,
            })
            .collect())
    }

    pub fn restore_backup(&mut self, path: String) -> Result<(), BridgeError> {
        Ok(self.vault.restore_backup(std::path::Path::new(&path))?)
    }
}
