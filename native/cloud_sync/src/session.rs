use crate::{FieldValue, ReplicaStore, SyncField, SyncResource, SyncValues};
use anyhow::{Result, bail, ensure};
use oxideterm_sync_core::{SyncConflict, content_digest};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::collections::{BTreeMap, BTreeSet};

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub struct Endpoint {
    pub host: String,
    pub port: u16,
    pub username: String,
    pub auth_type: String,
    pub empty_password: bool,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct LocalHost {
    id: String,
    name: String,
    group: Option<String>,
    target: Endpoint,
    hops: Vec<Endpoint>,
    #[serde(default)]
    invalid: bool,
}
#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub struct ForwardView {
    pub owner_connection_id: String,
    pub forward_type: String,
    pub bind_address: String,
    pub bind_port: u16,
    pub target_host: String,
    pub target_port: u16,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct LocalForward {
    id: String,
    host_id: String,
    forward_type: String,
    name: String,
    bind_address: String,
    bind_port: u16,
    target_host: String,
    target_port: u16,
}
#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub struct CommandView {
    pub body: String,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct LocalQuickCommand {
    id: String,
    name: String,
    body: String,
}

fn check(e: &Endpoint) -> Result<()> {
    ensure!(
        !e.host.is_empty()
            && e.port > 0
            && !e.username.is_empty()
            && matches!(
                e.auth_type.as_str(),
                "key" | "password" | "keyboard_interactive"
            ),
        "Invalid SSH endpoint"
    );
    Ok(())
}
fn portable(v: &Value) -> Result<Endpoint> {
    let auth = v["auth_type"]
        .as_str()
        .ok_or_else(|| anyhow::anyhow!("Missing authentication"))?;
    let ep = Endpoint {
        host: v["host"].as_str().unwrap_or_default().into(),
        port: v["port"]
            .as_u64()
            .and_then(|n| n.try_into().ok())
            .unwrap_or(0),
        username: v["username"].as_str().unwrap_or_default().into(),
        auth_type: if auth == "managed_key" { "key" } else { auth }.into(),
        empty_password: auth == "password" && v["empty_password"] == true,
    };
    check(&ep)?;
    ensure!(
        v["gssapi_authentication"] != true
            && v["legacy_ssh_compatibility"] != true
            && v["agent_forwarding"] != true
            && v["ssh_algorithms"]
                .as_object()
                .is_none_or(|m| m.values().all(|x| x.as_array().is_some_and(Vec::is_empty))),
        "Unsupported SSH configuration"
    );
    Ok(ep)
}
fn chain(config: &Value) -> Result<Vec<Value>> {
    match config.get("proxy_chain") {
        None => Ok(vec![]),
        Some(Value::Array(a)) => Ok(a.clone()),
        _ => bail!("Invalid SSH path"),
    }
}
fn configuration_view(config: &Value) -> Result<Value> {
    ensure!(
        matches!(
            config["upstream_proxy"]["mode"].as_str(),
            None | Some("direct" | "use_global")
        ) && config["proxy_command"].is_null()
            && config["options"]["proxy_command"].is_null(),
        "Unsupported proxy"
    );
    Ok(
        json!({"target":portable(config)?, "hops":chain(config)?.iter().map(portable).collect::<Result<Vec<_>>>()?}),
    )
}
fn endpoint(base: Option<&Value>, e: &Endpoint) -> Result<Value> {
    check(e)?;
    let mut out = base
        .cloned()
        .unwrap_or_else(|| json!({"agent_forwarding":false,"legacy_ssh_compatibility":false}));
    let old = base.map(portable).transpose()?;
    if old.as_ref().is_some_and(|o| o == e) {
        return Ok(out);
    }
    // Desktop key references are never copied from phone data. Changing the
    // network principal must not silently authorize a desktop credential there.
    if let Some(o) = &old {
        if (o.host.as_str(), o.port, o.username.as_str())
            != (e.host.as_str(), e.port, e.username.as_str())
            && [
                "key_path",
                "cert_path",
                "managed_key_id",
                "totp_credential_id",
            ]
            .iter()
            .any(|k| !out[k].is_null())
        {
            bail!("Rebind desktop credentials before changing this endpoint");
        }
    }
    out["host"] = json!(e.host);
    out["port"] = json!(e.port);
    out["username"] = json!(e.username);
    if old.as_ref().is_none_or(|v| v.auth_type != e.auth_type) {
        out["auth_type"] = json!(e.auth_type);
    }
    if e.empty_password {
        ensure!(e.auth_type == "password", "Invalid empty password");
        out["empty_password"] = json!(true);
    } else {
        out.as_object_mut().unwrap().remove("empty_password");
    }
    Ok(out)
}
fn config(base: Option<&Value>, host: &LocalHost, created: &str) -> Result<Value> {
    if let Some(base) = base {
        configuration_view(base)?;
    }
    let mut out = endpoint(base, &host.target)?;
    if base.is_none() {
        out["created_at"] = json!(created);
        out["options"] = json!({});
        out["upstream_proxy"] = json!({"mode":"use_global"});
    }
    let hops = chain(&out)?;
    let old = hops.iter().map(portable).collect::<Result<Vec<_>>>()?;
    if base.is_none() || old != host.hops {
        let same = |a: &Endpoint, b: &Endpoint| {
            a.host == b.host && a.port == b.port && a.username == b.username
        };
        if host.hops.iter().any(|h| !old.iter().any(|o| same(o, h))) {
            for (i, _) in old
                .iter()
                .enumerate()
                .filter(|(_, o)| !host.hops.iter().any(|h| same(o, h)))
            {
                // Mobile jump snapshots have no portable hop ID. Do not transfer
                // or erase opaque data when an edit could also be a replacement.
                ensure!(
                    hops[i]
                        .as_object()
                        .is_some_and(|m| m.iter().all(|(k, v)| matches!(
                            k.as_str(),
                            "host" | "port" | "username" | "auth_type" | "empty_password"
                        ) || v.is_null()
                            || v.as_bool() == Some(false)
                            || v.as_array().is_some_and(Vec::is_empty))),
                    "Ambiguous desktop jump configuration"
                );
            }
        }
        let mut mapped = Vec::new();
        for e in &host.hops {
            let mut found = old
                .iter()
                .enumerate()
                .filter(|(_, o)| o.host == e.host && o.port == e.port && o.username == e.username);
            let i = found.next().map(|(i, _)| i);
            ensure!(found.next().is_none(), "Ambiguous jump host identity");
            mapped.push(endpoint(i.map(|i| &hops[i]), e)?);
        }
        out["proxy_chain"] = json!(mapped);
    }
    Ok(out)
}

fn is_loopback(addr: &str) -> bool {
    let trimmed = addr.trim();
    let host = trimmed
        .strip_prefix('[')
        .and_then(|s| s.strip_suffix(']'))
        .unwrap_or(trimmed);
    host == "localhost"
        || host
            .parse::<std::net::IpAddr>()
            .is_ok_and(|ip| ip.is_loopback())
}
fn valid_bind_address(addr: &str) -> bool {
    let trimmed = addr.trim();
    if trimmed.is_empty() {
        return false;
    }
    let host = trimmed
        .strip_prefix('[')
        .and_then(|s| s.strip_suffix(']'))
        .unwrap_or(trimmed);
    host == "localhost" || host.parse::<std::net::IpAddr>().is_ok()
}
fn forward_view(config: &Value) -> Result<ForwardView> {
    let forward_type = config["forwardType"]
        .as_str()
        .ok_or_else(|| anyhow::anyhow!("Missing forward type"))?;
    ensure!(
        matches!(forward_type, "local" | "remote" | "dynamic"),
        "Unsupported forward type"
    );
    let owner_connection_id = config["ownerConnectionId"]
        .as_str()
        .unwrap_or_default()
        .trim()
        .to_string();
    ensure!(!owner_connection_id.is_empty(), "Missing forward owner");
    let bind_address = config["bindAddress"]
        .as_str()
        .unwrap_or_default()
        .trim()
        .to_string();
    ensure!(
        valid_bind_address(&bind_address),
        "Invalid forward bind address"
    );
    let bind_port: u16 = config["bindPort"]
        .as_u64()
        .and_then(|n| n.try_into().ok())
        .unwrap_or(0);
    ensure!(bind_port > 0, "Invalid forward bind port");
    let target_host = config["targetHost"]
        .as_str()
        .unwrap_or_default()
        .trim()
        .to_string();
    let target_port: u16 = config["targetPort"]
        .as_u64()
        .and_then(|n| n.try_into().ok())
        .unwrap_or(0);
    if forward_type == "dynamic" {
        ensure!(
            is_loopback(&bind_address),
            "Unsupported non-loopback SOCKS5 bind address"
        );
    } else {
        ensure!(
            !target_host.is_empty() && target_port > 0,
            "Invalid forward target"
        );
    }
    ensure!(
        config["createdAt"]
            .as_str()
            .is_some_and(|ts| !ts.trim().is_empty()),
        "Missing forward timestamp"
    );
    Ok(ForwardView {
        owner_connection_id,
        forward_type: forward_type.into(),
        bind_address,
        bind_port,
        target_host,
        target_port,
    })
}
fn forward_config(base: Option<&Value>, f: &LocalForward, created: &str) -> Result<Value> {
    ensure!(
        matches!(f.forward_type.as_str(), "local" | "remote" | "dynamic")
            && !f.host_id.trim().is_empty()
            && valid_bind_address(&f.bind_address)
            && f.bind_port > 0
            && if f.forward_type == "dynamic" {
                is_loopback(&f.bind_address)
            } else {
                !f.target_host.trim().is_empty() && f.target_port > 0
            },
        "Invalid forward rule"
    );
    let wanted = ForwardView {
        owner_connection_id: f.host_id.clone(),
        forward_type: f.forward_type.clone(),
        bind_address: f.bind_address.clone(),
        bind_port: f.bind_port,
        target_host: f.target_host.clone(),
        target_port: f.target_port,
    };
    if let Some(prev) = base {
        if let Ok(old) = forward_view(prev) {
            if old == wanted {
                return Ok(prev.clone());
            }
        }
    }
    let mut out = base.cloned().unwrap_or_else(|| {
        json!({
            "sessionId": "",
            "autoStart": false,
            "createdAt": created,
        })
    });
    if !out["sessionId"].is_string() {
        out["sessionId"] = json!("");
    }
    if !out["autoStart"].is_boolean() {
        out["autoStart"] = json!(false);
    }
    if !out["createdAt"].is_string() {
        out["createdAt"] = json!(created);
    }
    out["ownerConnectionId"] = json!(f.host_id);
    out["forwardType"] = json!(f.forward_type);
    out["bindAddress"] = json!(f.bind_address);
    out["bindPort"] = json!(f.bind_port);
    out["targetHost"] = json!(f.target_host);
    out["targetPort"] = json!(f.target_port);
    Ok(out)
}
fn can_insert_command(body: &str) -> bool {
    !body.trim().is_empty()
        && !body.chars().any(|c| {
            let u = c as u32;
            u < 0x20 || (0x7f..=0x9f).contains(&u) || u == 0x2028 || u == 0x2029
        })
}
fn command_view(config: &Value) -> Result<CommandView> {
    let body = config["body"]
        .as_str()
        .ok_or_else(|| anyhow::anyhow!("Missing quick command body"))?;
    ensure!(can_insert_command(body), "Unsupported quick command text");
    if let Some(protocols) = config["availability"]["protocols"].as_array() {
        if !protocols.is_empty() && !protocols.iter().any(|p| p.as_str() == Some("ssh")) {
            bail!("Unsupported quick command protocol");
        }
    }
    ensure!(
        config["collectionId"].is_string()
            && config["sortOrder"].is_i64()
            && config["createdAt"].is_u64(),
        "Invalid quick command configuration"
    );
    Ok(CommandView { body: body.into() })
}
fn command_config(base: Option<&Value>, c: &LocalQuickCommand, created_ms: u64) -> Result<Value> {
    ensure!(
        !c.name.trim().is_empty() && can_insert_command(&c.body),
        "Invalid quick command"
    );
    if let Some(prev) = base {
        if let Ok(old) = command_view(prev) {
            if old.body == c.body {
                return Ok(prev.clone());
            }
        }
    }
    let mut out = base.cloned().unwrap_or_else(|| {
        json!({
            "collectionId": "custom",
            "sortOrder": 0,
            "createdAt": created_ms,
        })
    });
    if !out["collectionId"].is_string() {
        out["collectionId"] = json!("custom");
    }
    if !out["sortOrder"].is_i64() {
        out["sortOrder"] = json!(0);
    }
    if !out["createdAt"].is_u64() {
        out["createdAt"] = json!(created_ms);
    }
    out["body"] = json!(c.body);
    Ok(out)
}

fn resource_of(kind: &str, id: &str) -> SyncResource {
    SyncResource {
        kind: kind.into(),
        id: id.into(),
    }
}
fn field(id: &str, group: &str) -> SyncField {
    field_of("connection", id, group)
}
fn field_of(kind: &str, id: &str, group: &str) -> SyncField {
    SyncField {
        resource: resource_of(kind, id),
        group: group.into(),
    }
}
fn is_synced_kind(kind: &str) -> bool {
    matches!(kind, "connection" | "forward" | "quick_command")
}
fn owned(f: &SyncField) -> bool {
    match f.resource.kind.as_str() {
        "connection" => matches!(
            f.group.as_str(),
            "$present" | "name" | "group" | "configuration"
        ),
        "forward" => matches!(
            f.group.as_str(),
            "$present" | "description" | "configuration"
        ),
        "quick_command" => matches!(f.group.as_str(), "$present" | "name" | "configuration"),
        _ => false,
    }
}
fn display(kind: &str, group: &str, v: Option<&FieldValue>) -> Result<Value> {
    let Some(v) = v else { return Ok(Value::Null) };
    let raw = v.decode::<Value>()?;
    if group != "configuration" {
        return Ok(raw);
    }
    match kind {
        "connection" => configuration_view(&raw),
        "forward" => Ok(serde_json::to_value(forward_view(&raw)?)?),
        "quick_command" => Ok(serde_json::to_value(command_view(&raw)?)?),
        _ => Ok(raw),
    }
}
fn projection(kind: &str, values: &SyncValues) -> Result<Value> {
    let mut rows = BTreeMap::<String, BTreeMap<String, Value>>::new();
    for (f, v) in values
        .iter()
        .filter(|(f, _)| f.resource.kind == kind && owned(f))
    {
        rows.entry(f.resource.id.clone())
            .or_default()
            .insert(f.group.clone(), display(kind, &f.group, Some(v))?);
    }
    Ok(json!(rows))
}

pub struct Session {
    pub store: ReplicaStore,
    incoming: oxideterm_sync_core::SyncReplica,
    local: Option<SyncValues>,
    changed: BTreeSet<(String, String)>,
    excluded: BTreeSet<(String, String)>,
    resolved: bool,
}
impl Session {
    pub fn new(store: ReplicaStore) -> Self {
        Self {
            store,
            incoming: oxideterm_sync_core::SyncReplica::new(uuid::Uuid::nil()),
            local: None,
            changed: BTreeSet::new(),
            excluded: BTreeSet::new(),
            resolved: false,
        }
    }
    pub fn capture(
        &mut self,
        hosts: Vec<LocalHost>,
        forwards: Vec<LocalForward>,
        commands: Vec<LocalQuickCommand>,
        created: &str,
        created_ms: u64,
    ) -> Result<Value> {
        ensure!(self.local.is_none(), "Local changes already captured");
        self.verify_space()?;
        let base = self.store.effective().clone();
        let remote = self.incoming.materialize(
            &SyncValues::new(),
            &self
                .incoming
                .resources()?
                .into_iter()
                .filter(|r| is_synced_kind(&r.kind))
                .collect(),
        )?;
        for (f, v) in &remote {
            if f.group == "configuration"
                && display(&f.resource.kind, "configuration", Some(v)).is_err()
            {
                self.excluded
                    .insert((f.resource.kind.clone(), f.resource.id.clone()));
            }
        }
        for c in self.incoming.conflicts()? {
            if is_synced_kind(&c.field.resource.kind)
                && c.field.group == "configuration"
                && c.candidates.iter().any(|v| {
                    display(
                        &c.field.resource.kind,
                        "configuration",
                        self.incoming.candidate_value(v),
                    )
                    .is_err()
                })
            {
                self.excluded
                    .insert((c.field.resource.kind.clone(), c.field.resource.id.clone()));
            }
        }
        let mut current = SyncValues::new();
        let mut seen = BTreeSet::<(String, String)>::new();
        let mut valid_local_hosts = BTreeSet::<String>::new();
        for h in hosts {
            ensure!(
                !h.id.is_empty() && seen.insert(("connection".into(), h.id.clone())),
                "Duplicate SSH host"
            );
            let id = &h.id;
            let key = ("connection".into(), id.clone());
            if h.invalid || self.excluded.contains(&key) {
                self.excluded.insert(key);
                continue;
            }
            current.insert(field(id, "$present"), FieldValue::encode(&true)?);
            current.insert(field(id, "name"), FieldValue::encode(&h.name)?);
            if let Some(group) = &h.group {
                current.insert(field(id, "group"), FieldValue::encode(group)?);
            } else if base
                .get(&field(id, "group"))
                .is_some_and(|v| v.decode::<Value>().ok() == Some(Value::Null))
            {
                current.insert(field(id, "group"), FieldValue::encode(&Value::Null)?);
            }
            let prev = base
                .get(&field(id, "configuration"))
                .or_else(|| remote.get(&field(id, "configuration")))
                .map(FieldValue::decode::<Value>)
                .transpose()?;
            let configuration = match config(prev.as_ref(), &h, created) {
                Ok(v) => v,
                Err(_) if prev.is_some() => {
                    self.excluded.insert(key);
                    current.retain(|f, _| f.resource != resource_of("connection", id));
                    continue;
                }
                Err(e) => return Err(e),
            };
            current.insert(
                field(id, "configuration"),
                FieldValue::encode(&configuration)?,
            );
            if prev.is_none() {
                current.insert(
                    field(id, "tags"),
                    FieldValue::encode(&Vec::<String>::new())?,
                );
            }
            valid_local_hosts.insert(id.clone());
        }
        // Check remote forwards whose owner connection is excluded.
        for (f, v) in &remote {
            if f.resource.kind == "forward" && f.group == "configuration" {
                if let Ok(fv) = v.decode::<Value>().and_then(|val| forward_view(&val)) {
                    if self
                        .excluded
                        .contains(&("connection".into(), fv.owner_connection_id))
                    {
                        self.excluded
                            .insert(("forward".into(), f.resource.id.clone()));
                    }
                }
            }
        }
        for c in self.incoming.conflicts()? {
            if c.field.resource.kind == "forward" && c.field.group == "configuration" {
                if c.candidates.iter().any(|v| {
                    self.incoming
                        .candidate_value(v)
                        .and_then(|val| val.decode::<Value>().ok())
                        .and_then(|val| forward_view(&val).ok())
                        .is_some_and(|fv| {
                            self.excluded
                                .contains(&("connection".into(), fv.owner_connection_id))
                        })
                }) {
                    self.excluded
                        .insert(("forward".into(), c.field.resource.id.clone()));
                }
            }
        }
        for fwd in forwards {
            ensure!(
                !fwd.id.is_empty() && seen.insert(("forward".into(), fwd.id.clone())),
                "Duplicate forward rule"
            );
            let id = &fwd.id;
            let key = ("forward".into(), id.clone());
            if self.excluded.contains(&key) || !valid_local_hosts.contains(&fwd.host_id) {
                self.excluded.insert(key);
                continue;
            }
            let prev = base
                .get(&field_of("forward", id, "configuration"))
                .or_else(|| remote.get(&field_of("forward", id, "configuration")))
                .map(FieldValue::decode::<Value>)
                .transpose()?;
            let configuration = match forward_config(prev.as_ref(), &fwd, created) {
                Ok(v) => v,
                Err(_) if prev.is_some() => {
                    self.excluded.insert(key);
                    continue;
                }
                Err(e) => return Err(e),
            };
            current.insert(
                field_of("forward", id, "$present"),
                FieldValue::encode(&true)?,
            );
            if !fwd.name.trim().is_empty() {
                current.insert(
                    field_of("forward", id, "description"),
                    FieldValue::encode(&fwd.name)?,
                );
            } else if base.contains_key(&field_of("forward", id, "description")) {
                current.insert(
                    field_of("forward", id, "description"),
                    FieldValue::encode(&Value::Null)?,
                );
            }
            current.insert(
                field_of("forward", id, "configuration"),
                FieldValue::encode(&configuration)?,
            );
        }
        for cmd in commands {
            ensure!(
                !cmd.id.is_empty() && seen.insert(("quick_command".into(), cmd.id.clone())),
                "Duplicate quick command"
            );
            let id = &cmd.id;
            let key = ("quick_command".into(), id.clone());
            if self.excluded.contains(&key) {
                continue;
            }
            let prev = base
                .get(&field_of("quick_command", id, "configuration"))
                .or_else(|| remote.get(&field_of("quick_command", id, "configuration")))
                .map(FieldValue::decode::<Value>)
                .transpose()?;
            let configuration = match command_config(prev.as_ref(), &cmd, created_ms) {
                Ok(v) => v,
                Err(_) if prev.is_some() => {
                    self.excluded.insert(key);
                    continue;
                }
                Err(e) => return Err(e),
            };
            current.insert(
                field_of("quick_command", id, "$present"),
                FieldValue::encode(&true)?,
            );
            current.insert(
                field_of("quick_command", id, "name"),
                FieldValue::encode(&cmd.name)?,
            );
            current.insert(
                field_of("quick_command", id, "configuration"),
                FieldValue::encode(&configuration)?,
            );
        }
        let mut selected = BTreeSet::new();
        for (f, v) in &base {
            let key = (f.resource.kind.clone(), f.resource.id.clone());
            if self.excluded.contains(&key) || (seen.contains(&key) && !owned(f)) {
                current.insert(f.clone(), v.clone());
            }
        }
        for f in base.keys().chain(current.keys()) {
            if base.get(f) != current.get(f) {
                selected.insert(f.resource.clone());
            }
        }
        self.store
            .edit()?
            .replica_mut()
            .capture_local(&base, &current, &selected)?;
        self.store
            .edit()?
            .replica_mut()
            .merge(self.incoming.snapshot())?;
        self.changed = selected
            .iter()
            .map(|r| (r.kind.clone(), r.id.clone()))
            .collect();
        self.local = Some(current);
        Ok(json!(
            self.changed
                .iter()
                .filter(|(k, _)| k == "connection")
                .map(|(_, id)| id)
                .collect::<Vec<_>>()
        ))
    }
    pub fn merge(&mut self, path: &str, bytes: &[u8]) -> Result<(), i32> {
        if self.local.is_some() {
            return Err(1);
        }
        let snapshot = self.store.read_remote(path, bytes)?;
        self.incoming.merge(snapshot).map_err(|_| 1)
    }
    pub fn verify_space(&mut self) -> Result<()> {
        self.store.verify_space(&mut self.incoming)
    }
    fn materialized(&mut self) -> Result<SyncValues> {
        let local = self
            .local
            .as_ref()
            .ok_or_else(|| anyhow::anyhow!("Capture required"))?;
        let replica = self.store.edit()?.replica_mut();
        let scope = replica
            .resources()?
            .into_iter()
            .filter(|r| is_synced_kind(&r.kind))
            .collect();
        replica.materialize(local, &scope)
    }
    fn active_conflicts(&mut self) -> Result<Vec<SyncConflict>> {
        Ok(self
            .store
            .edit()?
            .replica_mut()
            .conflicts()?
            .into_iter()
            .filter(|c| {
                owned(&c.field)
                    && !self
                        .excluded
                        .contains(&(c.field.resource.kind.clone(), c.field.resource.id.clone()))
            })
            .collect())
    }
    fn deleted_ids(&mut self, kind: &str) -> Result<Vec<String>> {
        let replica = self.store.edit()?.replica_mut();
        let mut deleted = Vec::new();
        for r in replica.resources()?.into_iter().filter(|r| r.kind == kind) {
            if self.excluded.contains(&(kind.into(), r.id.clone())) {
                continue;
            }
            let presence = replica.field_values(&SyncField::presence(r.clone()))?;
            if let [Some(v)] = presence.as_slice() {
                if !v.decode::<bool>()? {
                    deleted.push(r.id);
                }
            }
        }
        Ok(deleted)
    }
    fn valid_active_hosts(&self, values: &SyncValues) -> BTreeSet<String> {
        let mut hosts = BTreeSet::new();
        for (f, v) in values {
            if f.resource.kind == "connection"
                && f.group == "configuration"
                && !self
                    .excluded
                    .contains(&("connection".into(), f.resource.id.clone()))
                && values
                    .get(&field(&f.resource.id, "$present"))
                    .and_then(|p| p.decode::<bool>().ok())
                    == Some(true)
                && display("connection", "configuration", Some(v)).is_ok()
            {
                hosts.insert(f.resource.id.clone());
            }
        }
        hosts
    }
    pub fn preview(&mut self) -> Result<Value> {
        let values = self.materialized()?;
        let conflicts = self.active_conflicts()?;
        let writer = self.store.writer().simple().to_string();
        let replica = self.store.edit()?.replica_mut();
        let mut choices = Vec::new();
        for c in conflicts {
            let mut candidates = Vec::new();
            for candidate in &c.candidates {
                let value = display(
                    &c.field.resource.kind,
                    &c.field.group,
                    replica.candidate_value(candidate),
                )?;
                candidates.push(json!({
                    "operation": candidate.operation,
                    "phone": candidate.operation.rsplit_once('@').is_some_and(|(_, actor)| actor == writer),
                    "value": value
                }));
            }
            choices.push(json!({
                "kind": c.field.resource.kind,
                "id": c.field.resource.id,
                "field": c.field.group,
                "token": content_digest(&serde_json::to_vec(&c)?),
                "candidates": candidates
            }));
        }
        let deleted_hosts = self.deleted_ids("connection")?;
        let deleted_forwards = self.deleted_ids("forward")?;
        let deleted_commands = self.deleted_ids("quick_command")?;
        let active_hosts = self.valid_active_hosts(&values);
        let mut supported = values.clone();
        supported.retain(|f, _| {
            let kind = f.resource.kind.as_str();
            let id = f.resource.id.as_str();
            if self.excluded.contains(&(kind.into(), id.into())) {
                return false;
            }
            match kind {
                "connection" => values
                    .get(&field(id, "configuration"))
                    .is_some_and(|v| display("connection", "configuration", Some(v)).is_ok()),
                "forward" => values
                    .get(&field_of("forward", id, "configuration"))
                    .and_then(|v| v.decode::<Value>().ok())
                    .and_then(|raw| forward_view(&raw).ok())
                    .is_some_and(|fv| active_hosts.contains(&fv.owner_connection_id)),
                "quick_command" => values
                    .get(&field_of("quick_command", id, "configuration"))
                    .is_some_and(|v| display("quick_command", "configuration", Some(v)).is_ok()),
                _ => false,
            }
        });
        let cloud_all = self.incoming.materialize(
            &SyncValues::new(),
            &self
                .incoming
                .resources()?
                .into_iter()
                .filter(|r| is_synced_kind(&r.kind))
                .collect(),
        )?;
        let cloud_hosts = self.valid_active_hosts(&cloud_all);
        let mut cloud = cloud_all.clone();
        cloud.retain(|f, _| {
            let kind = f.resource.kind.as_str();
            let id = f.resource.id.as_str();
            match kind {
                "connection" => cloud_all
                    .get(&field(id, "configuration"))
                    .is_some_and(|v| display("connection", "configuration", Some(v)).is_ok()),
                "forward" => cloud_all
                    .get(&field_of("forward", id, "configuration"))
                    .and_then(|v| v.decode::<Value>().ok())
                    .and_then(|raw| forward_view(&raw).ok())
                    .is_some_and(|fv| cloud_hosts.contains(&fv.owner_connection_id)),
                "quick_command" => cloud_all
                    .get(&field_of("quick_command", id, "configuration"))
                    .is_some_and(|v| display("quick_command", "configuration", Some(v)).is_ok()),
                _ => false,
            }
        });
        let local_values = self.local.as_ref().unwrap();
        let excluded_for = |kind: &str| -> Vec<&str> {
            self.excluded
                .iter()
                .filter(|(k, _)| k == kind)
                .map(|(_, id)| id.as_str())
                .collect()
        };
        let outgoing_for = |kind: &str| -> Vec<&str> {
            self.changed
                .iter()
                .filter(|(k, _)| k == kind)
                .map(|(_, id)| id.as_str())
                .collect()
        };
        Ok(json!({
            "excluded": excluded_for("connection"),
            "deleted": deleted_hosts,
            "cloud": projection("connection", &cloud)?,
            "local": projection("connection", local_values)?,
            "merged": projection("connection", &supported)?,
            "resolved": self.resolved,
            "outgoing": outgoing_for("connection"),
            "forwards": {
                "excluded": excluded_for("forward"),
                "deleted": deleted_forwards,
                "cloud": projection("forward", &cloud)?,
                "local": projection("forward", local_values)?,
                "merged": projection("forward", &supported)?,
                "outgoing": outgoing_for("forward"),
            },
            "quick_commands": {
                "excluded": excluded_for("quick_command"),
                "deleted": deleted_commands,
                "cloud": projection("quick_command", &cloud)?,
                "local": projection("quick_command", local_values)?,
                "merged": projection("quick_command", &supported)?,
                "outgoing": outgoing_for("quick_command"),
            },
            "conflicts": choices,
        }))
    }
    pub fn resolve(&mut self, token: &str, operation: &str) -> Result<()> {
        let conflicts = self.active_conflicts()?;
        let c = conflicts
            .iter()
            .find(|c| {
                serde_json::to_vec(c)
                    .ok()
                    .is_some_and(|v| content_digest(&v) == token)
            })
            .ok_or_else(|| anyhow::anyhow!("Refresh conflict"))?;
        let rep = self.store.edit()?.replica_mut();
        let candidate = c
            .candidates
            .iter()
            .find(|v| v.operation == operation)
            .ok_or_else(|| anyhow::anyhow!("Unknown candidate"))?;
        let mut choice = rep.candidate_value(candidate).cloned();
        if c.field.group == "configuration" {
            // Keep opaque remote options even if the user chooses a phone edit.
            let writer = self.store.writer().simple().to_string();
            if operation.rsplit_once('@').is_some_and(|(_, a)| a == writer) {
                let rep = self.store.edit()?.replica_mut();
                let others: BTreeSet<_> = c
                    .candidates
                    .iter()
                    .filter(|v| !v.operation.ends_with(&format!("@{writer}")))
                    .map(|v| v.value_digest.clone())
                    .collect();
                ensure!(
                    others.len() == 1,
                    "Resolve divergent desktop configurations on desktop"
                );
                let remote = c
                    .candidates
                    .iter()
                    .find(|v| !v.operation.ends_with(&format!("@{writer}")))
                    .unwrap();
                let raw = rep
                    .candidate_value(remote)
                    .ok_or_else(|| anyhow::anyhow!("Missing remote configuration"))?
                    .decode::<Value>()?;
                let local = choice
                    .as_ref()
                    .ok_or_else(|| anyhow::anyhow!("Missing local configuration"))?
                    .decode::<Value>()?;
                match c.field.resource.kind.as_str() {
                    "connection" => {
                        let base = self
                            .store
                            .effective()
                            .get(&c.field)
                            .map(FieldValue::decode::<Value>)
                            .transpose()?;
                        let mut target = portable(&raw)?;
                        let l = portable(&local)?;
                        let old = base.as_ref().map(portable).transpose()?;
                        if old.as_ref().is_none_or(|b| b.host != l.host) {
                            target.host = l.host;
                        }
                        if old.as_ref().is_none_or(|b| b.port != l.port) {
                            target.port = l.port;
                        }
                        if old.as_ref().is_none_or(|b| b.username != l.username) {
                            target.username = l.username;
                        }
                        if old.as_ref().is_none_or(|b| b.auth_type != l.auth_type) {
                            target.auth_type = l.auth_type;
                        }
                        if old
                            .as_ref()
                            .is_none_or(|b| b.empty_password != l.empty_password)
                        {
                            target.empty_password = l.empty_password;
                        }
                        let hops =
                            |v: &Value| chain(v)?.iter().map(portable).collect::<Result<Vec<_>>>();
                        let lh = hops(&local)?;
                        let selected = if base.as_ref().map(hops).transpose()?.as_ref() == Some(&lh)
                        {
                            hops(&raw)?
                        } else {
                            lh
                        };
                        choice = Some(FieldValue::encode(&config(
                            Some(&raw),
                            &LocalHost {
                                id: c.field.resource.id.clone(),
                                name: String::new(),
                                group: None,
                                target,
                                hops: selected,
                                invalid: false,
                            },
                            "",
                        )?)?);
                    }
                    "forward" => {
                        let l = forward_view(&local)?;
                        choice = Some(FieldValue::encode(&forward_config(
                            Some(&raw),
                            &LocalForward {
                                id: c.field.resource.id.clone(),
                                host_id: l.owner_connection_id,
                                forward_type: l.forward_type,
                                name: String::new(),
                                bind_address: l.bind_address,
                                bind_port: l.bind_port,
                                target_host: l.target_host,
                                target_port: l.target_port,
                            },
                            "",
                        )?)?);
                    }
                    "quick_command" => {
                        let l = command_view(&local)?;
                        choice = Some(FieldValue::encode(&command_config(
                            Some(&raw),
                            &LocalQuickCommand {
                                id: c.field.resource.id.clone(),
                                name: "cmd".into(),
                                body: l.body,
                            },
                            0,
                        )?)?);
                    }
                    _ => {}
                }
            }
        }
        self.store
            .edit()?
            .replica_mut()
            .resolve(c, choice.as_ref())?;
        self.resolved = true;
        Ok(())
    }
    pub fn commit(
        &mut self,
        applied: BTreeSet<String>,
        applied_forwards: BTreeSet<String>,
        applied_commands: BTreeSet<String>,
        now: i64,
        transaction: uuid::Uuid,
    ) -> Result<()> {
        ensure!(
            self.active_conflicts()?.is_empty(),
            "Unresolved sync conflicts"
        );
        let mut values = self.materialized()?;
        let active_hosts = self.valid_active_hosts(&values);
        let mut orphan_forwards = Vec::new();
        for (f, v) in &values {
            let key = (f.resource.kind.clone(), f.resource.id.clone());
            if f.resource.kind == "forward"
                && f.group == "configuration"
                && !self.excluded.contains(&key)
            {
                if let Ok(fv) = v.decode::<Value>().and_then(|raw| forward_view(&raw)) {
                    if !active_hosts.contains(&fv.owner_connection_id)
                        && !self
                            .excluded
                            .contains(&("connection".into(), fv.owner_connection_id))
                    {
                        orphan_forwards.push(f.resource.clone());
                    }
                }
            }
        }
        let mut tombstones_added = false;
        if !orphan_forwards.is_empty() {
            let base = values.clone();
            let mut next = values.clone();
            let mut selected = BTreeSet::new();
            for resource in orphan_forwards {
                next.retain(|f, _| f.resource != resource);
                next.insert(
                    SyncField::presence(resource.clone()),
                    FieldValue::encode(&false)?,
                );
                selected.insert(resource);
            }
            self.store
                .edit()?
                .replica_mut()
                .capture_local(&base, &next, &selected)?;
            values = self.materialized()?;
            tombstones_added = true;
        }
        values.retain(|f, _| match f.resource.kind.as_str() {
            "connection" => applied.contains(&f.resource.id),
            "forward" => applied_forwards.contains(&f.resource.id),
            "quick_command" => applied_commands.contains(&f.resource.id),
            _ => false,
        });
        values.retain(|f, _| {
            !self
                .excluded
                .contains(&(f.resource.kind.clone(), f.resource.id.clone()))
        });
        projection("connection", &values)?;
        projection("forward", &values)?;
        projection("quick_command", &values)?;
        for (f, v) in self.store.effective() {
            if self
                .excluded
                .contains(&(f.resource.kind.clone(), f.resource.id.clone()))
            {
                values.insert(f.clone(), v.clone());
            }
        }
        self.store.save_checkpoint(
            values,
            (!self.changed.is_empty() || self.resolved || tombstones_added).then_some(now),
            Some(transaction),
        )?;
        self.local = None;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::Reader;
    use oxideterm_sync_core::SyncReplica;
    use std::fs;
    use uuid::Uuid;

    fn test_field(kind: &str, id: &str, group: &str) -> SyncField {
        SyncField {
            resource: SyncResource {
                kind: kind.into(),
                id: id.into(),
            },
            group: group.into(),
        }
    }

    fn test_set(values: &mut SyncValues, kind: &str, id: &str, group: &str, value: Value) {
        values.insert(
            test_field(kind, id, group),
            FieldValue::encode(&value).unwrap(),
        );
    }

    #[test]
    fn forwards_and_quick_commands_sync_preserve_desktop_metadata_and_exclude_unsupported() {
        let dir = std::env::temp_dir().join(format!("oxide-fwd-cmd-{}", Uuid::new_v4()));
        fs::create_dir_all(&dir).unwrap();
        let pw = b"synthetic sync fixture password".to_vec();
        let key = [7u8; 32];

        let desktop_actor = Uuid::from_u128(10);
        let mut desktop = SyncReplica::new(desktop_actor);
        let scope = BTreeSet::from([
            SyncResource {
                kind: "connection".into(),
                id: "h1".into(),
            },
            SyncResource {
                kind: "connection".into(),
                id: "h_bad".into(),
            },
            SyncResource {
                kind: "forward".into(),
                id: "f1".into(),
            },
            SyncResource {
                kind: "forward".into(),
                id: "f_bad_socks".into(),
            },
            SyncResource {
                kind: "forward".into(),
                id: "f_bad_host".into(),
            },
            SyncResource {
                kind: "quick_command".into(),
                id: "c1".into(),
            },
            SyncResource {
                kind: "quick_command".into(),
                id: "c_multi".into(),
            },
            SyncResource {
                kind: "quick_command".into(),
                id: "c_local_only".into(),
            },
            SyncResource {
                kind: "quick_command_category".into(),
                id: "custom".into(),
            },
        ]);
        let mut initial = SyncValues::new();
        test_set(&mut initial, "connection", "h1", "$present", json!(true));
        test_set(&mut initial, "connection", "h1", "name", json!("Prod"));
        test_set(
            &mut initial,
            "connection",
            "h1",
            "configuration",
            json!({
                "host": "192.0.2.10", "port": 22, "username": "ops", "auth_type": "password"
            }),
        );
        test_set(&mut initial, "connection", "h_bad", "$present", json!(true));
        test_set(
            &mut initial,
            "connection",
            "h_bad",
            "name",
            json!("ProxyCmd"),
        );
        test_set(
            &mut initial,
            "connection",
            "h_bad",
            "configuration",
            json!({
                "host": "192.0.2.11", "port": 22, "username": "ops", "auth_type": "password",
                "proxy_command": "nc %h %p"
            }),
        );
        test_set(&mut initial, "forward", "f1", "$present", json!(true));
        test_set(
            &mut initial,
            "forward",
            "f1",
            "description",
            json!("Postgres"),
        );
        test_set(
            &mut initial,
            "forward",
            "f1",
            "configuration",
            json!({
                "sessionId": "s1",
                "ownerConnectionId": "h1",
                "ownerConnectionName": "Prod",
                "forwardType": "local",
                "bindAddress": "127.0.0.1",
                "bindPort": 5432,
                "targetHost": "127.0.0.1",
                "targetPort": 5432,
                "autoStart": true,
                "tunnel": { "name": "db", "group": "ops", "connectOnStartup": true },
                "createdAt": "2026-11-29T00:00:00Z"
            }),
        );
        test_set(
            &mut initial,
            "forward",
            "f_bad_socks",
            "$present",
            json!(true),
        );
        test_set(
            &mut initial,
            "forward",
            "f_bad_socks",
            "configuration",
            json!({
                "sessionId": "",
                "ownerConnectionId": "h1",
                "forwardType": "dynamic",
                "bindAddress": "0.0.0.0",
                "bindPort": 1080,
                "targetHost": "",
                "targetPort": 0,
                "autoStart": false,
                "createdAt": "2026-11-29T00:00:00Z"
            }),
        );
        test_set(
            &mut initial,
            "forward",
            "f_bad_host",
            "$present",
            json!(true),
        );
        test_set(
            &mut initial,
            "forward",
            "f_bad_host",
            "configuration",
            json!({
                "sessionId": "",
                "ownerConnectionId": "h_bad",
                "forwardType": "local",
                "bindAddress": "127.0.0.1",
                "bindPort": 8080,
                "targetHost": "127.0.0.1",
                "targetPort": 80,
                "autoStart": false,
                "createdAt": "2026-11-29T00:00:00Z"
            }),
        );
        test_set(&mut initial, "quick_command", "c1", "$present", json!(true));
        test_set(
            &mut initial,
            "quick_command",
            "c1",
            "name",
            json!("Restart API"),
        );
        test_set(
            &mut initial,
            "quick_command",
            "c1",
            "description",
            json!("Desktop notes"),
        );
        test_set(
            &mut initial,
            "quick_command",
            "c1",
            "configuration",
            json!({
                "body": "systemctl restart {{svc}}",
                "collectionId": "system",
                "parameters": [{ "name": "svc", "label": "Service", "kind": "text", "required": true }],
                "availability": { "protocols": ["ssh"], "hostPatterns": ["prod-*"], "matchField": "all" },
                "confirmation": "always",
                "sortOrder": 4,
                "createdAt": 1700000000000u64
            }),
        );
        test_set(
            &mut initial,
            "quick_command",
            "c_multi",
            "$present",
            json!(true),
        );
        test_set(
            &mut initial,
            "quick_command",
            "c_multi",
            "name",
            json!("Multiline"),
        );
        test_set(
            &mut initial,
            "quick_command",
            "c_multi",
            "configuration",
            json!({
                "body": "echo a\necho b",
                "collectionId": "custom",
                "sortOrder": 0,
                "createdAt": 1700000000001u64
            }),
        );
        test_set(
            &mut initial,
            "quick_command",
            "c_local_only",
            "$present",
            json!(true),
        );
        test_set(
            &mut initial,
            "quick_command",
            "c_local_only",
            "name",
            json!("Local only"),
        );
        test_set(
            &mut initial,
            "quick_command",
            "c_local_only",
            "configuration",
            json!({
                "body": "ls -la",
                "collectionId": "custom",
                "availability": { "protocols": ["local"] },
                "sortOrder": 0,
                "createdAt": 1700000000002u64
            }),
        );
        test_set(
            &mut initial,
            "quick_command_category",
            "custom",
            "$present",
            json!(true),
        );
        test_set(
            &mut initial,
            "quick_command_category",
            "custom",
            "name",
            json!("Custom"),
        );
        desktop
            .capture_local(&SyncValues::new(), &initial, &scope)
            .unwrap();

        let store = ReplicaStore::open(&dir.join("phone"), key.into(), pw.clone().into()).unwrap();
        let mut session = Session::new(store);
        let mut pub_reader =
            Reader::restore(pw.clone().into(), desktop_actor, desktop.snapshot()).unwrap();
        let (pub_path, pub_bytes) = pub_reader.publication(1, 1000).unwrap();
        session.merge(&pub_path, &pub_bytes).unwrap();
        session
            .capture(
                vec![],
                vec![],
                vec![],
                "2026-11-29T01:00:00Z",
                1700000001000,
            )
            .unwrap();
        let preview = session.preview().unwrap();
        assert!(preview["merged"]["h1"].is_object());
        assert_eq!(preview["excluded"], json!(["h_bad"]));
        assert_eq!(
            preview["forwards"]["excluded"],
            json!(["f_bad_host", "f_bad_socks"])
        );
        assert!(preview["forwards"]["merged"]["f1"].is_object());
        assert_eq!(
            preview["quick_commands"]["excluded"],
            json!(["c_local_only", "c_multi"])
        );
        assert!(preview["quick_commands"]["merged"]["c1"].is_object());
        assert_eq!(preview["conflicts"].as_array().unwrap().len(), 0);

        let txn1 = Uuid::new_v4();
        session
            .commit(
                BTreeSet::from(["h1".into()]),
                BTreeSet::from(["f1".into()]),
                BTreeSet::from(["c1".into()]),
                1000,
                txn1,
            )
            .unwrap();
        assert!(session.store.pending().is_none());
        drop(session);

        let mut desktop2 = SyncReplica::load(desktop.snapshot(), desktop_actor).unwrap();
        let mut next_desktop = initial.clone();
        test_set(
            &mut next_desktop,
            "forward",
            "f1",
            "configuration",
            json!({
                "sessionId": "s1",
                "ownerConnectionId": "h1",
                "ownerConnectionName": "Prod",
                "forwardType": "local",
                "bindAddress": "127.0.0.1",
                "bindPort": 15432,
                "targetHost": "127.0.0.1",
                "targetPort": 5432,
                "autoStart": true,
                "tunnel": { "name": "db", "group": "ops", "connectOnStartup": true },
                "createdAt": "2026-11-29T00:00:00Z"
            }),
        );
        test_set(
            &mut next_desktop,
            "quick_command",
            "c1",
            "configuration",
            json!({
                "body": "systemctl status {{svc}}",
                "collectionId": "system",
                "parameters": [{ "name": "svc", "label": "Service", "kind": "text", "required": true }],
                "availability": { "protocols": ["ssh"], "hostPatterns": ["prod-*"], "matchField": "all" },
                "confirmation": "always",
                "sortOrder": 4,
                "createdAt": 1700000000000u64
            }),
        );
        desktop2
            .capture_local(&initial, &next_desktop, &scope)
            .unwrap();
        let mut pub_reader2 =
            Reader::restore(pw.clone().into(), desktop_actor, desktop2.snapshot()).unwrap();
        let (pub_path2, pub_bytes2) = pub_reader2.publication(2, 2000).unwrap();

        let store2 = ReplicaStore::open_after_apply(
            &dir.join("phone"),
            key.into(),
            pw.clone().into(),
            Some(txn1),
        )
        .unwrap();
        let mut session2 = Session::new(store2);
        session2.merge(&pub_path2, &pub_bytes2).unwrap();
        session2
            .capture(
                vec![
                    serde_json::from_value(json!({
                        "id": "h1",
                        "name": "Prod",
                        "group": Value::Null,
                        "target": { "host": "192.0.2.10", "port": 22, "username": "ops", "auth_type": "password", "empty_password": false },
                        "hops": []
                    }))
                    .unwrap(),
                ],
                vec![
                    serde_json::from_value::<LocalForward>(json!({
                        "id": "f1",
                        "host_id": "h1",
                        "forward_type": "local",
                        "name": "Prod PG",
                        "bind_address": "127.0.0.1",
                        "bind_port": 25432,
                        "target_host": "127.0.0.1",
                        "target_port": 5432
                    }))
                    .unwrap(),
                ],
                vec![
                    serde_json::from_value::<LocalQuickCommand>(json!({
                        "id": "c1",
                        "name": "Restart API",
                        "body": "systemctl reload {{svc}}"
                    }))
                    .unwrap(),
                    serde_json::from_value::<LocalQuickCommand>(json!({
                        "id": "c_mobile",
                        "name": "Check Disk",
                        "body": "df -h"
                    }))
                    .unwrap(),
                ],
                "2026-11-29T02:00:00Z",
                1700000002000,
            )
            .unwrap();

        let preview2 = session2.preview().unwrap();
        let conflicts = preview2["conflicts"].as_array().unwrap();
        assert_eq!(conflicts.len(), 2);
        for c in conflicts {
            let phone = c["candidates"]
                .as_array()
                .unwrap()
                .iter()
                .find(|v| v["phone"] == true)
                .unwrap();
            session2
                .resolve(
                    c["token"].as_str().unwrap(),
                    phone["operation"].as_str().unwrap(),
                )
                .unwrap();
        }
        let txn2 = Uuid::new_v4();
        session2
            .commit(
                BTreeSet::from(["h1".into()]),
                BTreeSet::from(["f1".into()]),
                BTreeSet::from(["c1".into(), "c_mobile".into()]),
                2000,
                txn2,
            )
            .unwrap();
        drop(session2);
        let store3 = ReplicaStore::open_after_apply(
            &dir.join("phone"),
            key.into(),
            pw.clone().into(),
            Some(txn2),
        )
        .unwrap();
        let (upload_path, upload_bytes) = store3.pending().unwrap();
        let upload_path = upload_path.to_string();
        let upload_bytes = upload_bytes.to_vec();
        let mut verifier = Reader::for_device(pw.into(), Uuid::from_u128(99));
        let snap = verifier
            .decode_snapshot(&upload_path, &upload_bytes)
            .unwrap();
        let check_rep = SyncReplica::load(snap, Uuid::from_u128(99)).unwrap();
        let final_vals = check_rep
            .materialize(&SyncValues::new(), &check_rep.resources().unwrap())
            .unwrap();

        let f1_cfg: Value = final_vals[&test_field("forward", "f1", "configuration")]
            .decode()
            .unwrap();
        assert_eq!(f1_cfg["bindPort"], 25432);
        assert_eq!(f1_cfg["autoStart"], true);
        assert_eq!(f1_cfg["tunnel"]["name"], "db");

        let c1_cfg: Value = final_vals[&test_field("quick_command", "c1", "configuration")]
            .decode()
            .unwrap();
        assert_eq!(c1_cfg["body"], "systemctl reload {{svc}}");
        assert_eq!(c1_cfg["collectionId"], "system");
        assert_eq!(c1_cfg["sortOrder"], 4);
        assert_eq!(c1_cfg["confirmation"], "always");
        assert_eq!(c1_cfg["parameters"][0]["name"], "svc");
        assert_eq!(
            final_vals[&test_field("quick_command", "c1", "description")]
                .decode::<String>()
                .unwrap(),
            "Desktop notes"
        );

        let cm_cfg: Value = final_vals[&test_field("quick_command", "c_mobile", "configuration")]
            .decode()
            .unwrap();
        assert_eq!(cm_cfg["body"], "df -h");
        assert_eq!(cm_cfg["collectionId"], "custom");
        assert_eq!(cm_cfg["sortOrder"], 0);
        assert_eq!(cm_cfg["createdAt"], 1700000002000u64);
        assert!(final_vals.contains_key(&test_field("quick_command_category", "custom", "name")));

        drop(store3);
        fs::remove_dir_all(dir).unwrap();
    }
}
