//! Only password-authenticated endpoints are eligible. Never enumerate the
//! desktop credential collection or expose it through a configuration preview.
use crate::{FieldValue, SyncField, SyncResource, SyncValues};
use anyhow::{Result, ensure};
use oxideterm_sync_core::{SyncReplica, content_digest};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::collections::{BTreeMap, BTreeSet};
use zeroize::Zeroizing;

#[derive(Serialize)]
struct Owner<'a> {
    r#type: &'a str,
    id: &'a str,
}

// The desktop uses the serialized CredentialTarget itself as the record ID.
// Struct field order matters, unlike the canonicalized field contents.
#[derive(Serialize)]
struct Target<'a> {
    owner: Owner<'a>,
    slot: Value,
    identity: String,
}

#[derive(Deserialize, Serialize)]
struct Secret {
    kind: String,
    id: String,
    secret: String,
}

impl Drop for Secret {
    fn drop(&mut self) {
        use zeroize::Zeroize;
        self.secret.zeroize();
    }
}

fn field(resource: &SyncResource, group: &str) -> SyncField {
    SyncField {
        resource: resource.clone(),
        group: group.into(),
    }
}

fn active(replica: &SyncReplica, resource: &SyncResource) -> Result<bool> {
    let values = replica.field_values(&SyncField::presence(resource.clone()))?;
    Ok(matches!(values.as_slice(), [Some(value)] if value.decode::<bool>()?))
}

fn target(replica: &SyncReplica, key: &str) -> Result<SyncResource> {
    let (kind, id, hop, host, port, username): (
        String,
        String,
        Option<usize>,
        String,
        u16,
        String,
    ) = serde_json::from_str(key)?;
    let owner = SyncResource { kind, id };
    ensure!(active(replica, &owner)?, "Unavailable owner");
    let values = replica.field_values(&field(&owner, "configuration"))?;
    let [Some(value)] = values.as_slice() else {
        anyhow::bail!("Unresolved endpoint")
    };
    let config = value.decode::<Value>()?;
    let (endpoint, port_field, auth, auth_field) = match owner.kind.as_str() {
        "connection" => {
            let ep = hop.map_or(&config, |i| &config["proxy_chain"][i]);
            (ep, "port", ep, "auth_type")
        }
        "mosh" if hop.is_none() => (&config, "ssh_port", &config["auth"], "type"),
        _ => anyhow::bail!("Unsupported owner"),
    };
    ensure!(
        endpoint["host"] == host
            && endpoint[port_field] == port
            && endpoint["username"] == username
            && auth[auth_field] == "password"
            && auth["empty_password"] != true
            && auth["shared_credential_id"].is_null()
            && auth["credential_id"].is_null(),
        "Password target changed"
    );
    let identity = content_digest(&serde_json::to_vec(&(
        host,
        port,
        username,
        json!({"type":"password"}),
    ))?);
    let id = serde_json::to_string(&Target {
        owner: Owner {
            r#type: &owner.kind,
            id: &owner.id,
        },
        slot: hop.map_or(json!("primary"), |i| json!({"hop":i})),
        identity,
    })?;
    Ok(SyncResource {
        kind: "credential".into(),
        id,
    })
}

fn lookup(replica: &SyncReplica, resource: &SyncResource) -> Result<Option<Secret>> {
    let presence = replica.field_values(&SyncField::presence(resource.clone()))?;
    if presence.is_empty() {
        return Ok(None);
    }
    ensure!(
        active(replica, resource)?,
        "Unresolved or removed credential"
    );
    let values = replica.field_values(&field(resource, "configuration"))?;
    let [Some(value)] = values.as_slice() else {
        anyhow::bail!("Unresolved credential")
    };
    let record = value.decode::<Secret>()?;
    ensure!(
        record.id == resource.id
            && matches!(
                (record.kind.as_str(), record.secret.is_empty()),
                ("profile_credential", false) | ("cleared_profile_credential", true)
            ),
        "Invalid credential"
    );
    Ok(Some(record))
}

pub fn read(replica: &SyncReplica, keys: &[String]) -> Value {
    let mut result = serde_json::Map::new();
    for key in keys {
        match target(replica, key).and_then(|r| lookup(replica, &r)) {
            Ok(None) => continue,
            Ok(Some(mut record)) => {
                result.insert(
                    key.clone(),
                    Value::String(std::mem::take(&mut record.secret)),
                );
            }
            // Distinguish conflicts from missing values so they cannot be overwritten.
            Err(_) => {
                result.insert(key.clone(), Value::Null);
            }
        }
    }
    Value::Object(result)
}

pub fn write(replica: &mut SyncReplica, passwords: BTreeMap<String, String>) -> Result<bool> {
    let mut next = SyncValues::new();
    let mut selected = BTreeSet::new();
    for (key, password) in passwords {
        let password = Zeroizing::new(password);
        ensure!(!password.is_empty(), "Empty password");
        let resource = target(replica, &key)?;
        if lookup(replica, &resource)?.is_some_and(|s| s.secret == *password) {
            continue;
        }
        let secret = Secret {
            kind: "profile_credential".into(),
            id: resource.id.clone(),
            secret: password.to_string(),
        };
        next.insert(
            SyncField::presence(resource.clone()),
            FieldValue::encode(&true)?,
        );
        next.insert(
            field(&resource, "configuration"),
            FieldValue::encode(&secret)?,
        );
        selected.insert(resource);
    }
    replica.capture_local(&SyncValues::new(), &next, &selected)
}
