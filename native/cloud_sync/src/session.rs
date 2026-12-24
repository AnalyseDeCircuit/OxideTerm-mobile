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
#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub struct TelnetView {
    pub host: String,
    pub port: u16,
    pub input_line_ending: String,
    pub output_line_ending: String,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct LocalTelnet {
    id: String,
    name: String,
    group: Option<String>,
    host: String,
    port: u16,
    input_line_ending: String,
    output_line_ending: String,
}
#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub struct MoshView {
    pub host: String,
    pub ssh_port: u16,
    pub username: String,
    pub auth_type: String,
    pub empty_password: bool,
    pub server_executable: String,
    pub udp_host_override: Option<String>,
    pub udp_port: Value,
    pub ip_family: String,
    pub prediction: String,
    pub locale: Option<String>,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct LocalMosh {
    id: String,
    name: String,
    group: Option<String>,
    host: String,
    ssh_port: u16,
    username: String,
    auth_type: String,
    empty_password: bool,
    server_executable: String,
    udp_host_override: Option<String>,
    udp_port: Value,
    ip_family: String,
    prediction: String,
    locale: Option<String>,
}

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub struct BleView {
    pub device_mac: Option<String>,
    pub device_name: Option<String>,
    pub platform_identifier: Option<String>,
    pub service_uuid: String,
    pub encoding: String,
    pub backspace_sequence: String,
    pub delete_sequence: String,
    pub input_line_ending: String,
    pub output_line_ending: String,
    pub local_echo: bool,
    pub mtu: Option<u16>,
    pub write_without_response: bool,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct LocalBle {
    id: String,
    name: String,
    group: Option<String>,
    device_id: String,
    #[serde(default)]
    device_name: String,
    service_uuid: String,
    encoding: String,
    backspace_sequence: String,
    delete_sequence: String,
    input_line_ending: String,
    output_line_ending: String,
    local_echo: bool,
    #[serde(default)]
    mtu: Option<u16>,
    write_without_response: bool,
}

// Only send stable reasons to the UI, never raw configuration or error text.
#[derive(Clone, Copy, Debug, Serialize)]
#[serde(rename_all = "snake_case")]
enum Skip {
    Proxy,
    Authentication,
    SshOptions,
    Jump,
    MoshJump,
    Rebind,
    Owner,
    Socks,
    Command,
    PreConnect,
    BleDevice,
    UnsupportedMode,
    Invalid,
}
impl std::fmt::Display for Skip {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "{self:?}")
    }
}
impl Skip {
    fn from_error(error: &anyhow::Error) -> Self {
        error
            .downcast_ref::<Self>()
            .copied()
            .unwrap_or(Self::Invalid)
    }
}

fn check(e: &Endpoint) -> Result<()> {
    ensure!(
        !e.host.is_empty() && e.port > 0 && !e.username.is_empty(),
        "Invalid SSH endpoint"
    );
    ensure!(
        matches!(
            e.auth_type.as_str(),
            "key" | "password" | "keyboard_interactive"
        ),
        Skip::Authentication
    );
    Ok(())
}
fn portable(v: &Value) -> Result<Endpoint> {
    let auth = v["auth_type"]
        .as_str()
        .ok_or_else(|| anyhow::anyhow!("Missing authentication"))?;
    ensure!(v["gssapi_authentication"] != true, Skip::Authentication);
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
        v["legacy_ssh_compatibility"] != true
            && v["agent_forwarding"] != true
            && v["ssh_algorithms"]
                .as_object()
                .is_none_or(|m| m.values().all(|x| x.as_array().is_some_and(Vec::is_empty))),
        Skip::SshOptions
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
        Skip::Proxy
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
            bail!(Skip::Rebind);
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
                    Skip::Jump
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
            ensure!(found.next().is_none(), Skip::Jump);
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
        ensure!(is_loopback(&bind_address), Skip::Socks);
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
    ensure!(can_insert_command(body), Skip::Command);
    if let Some(protocols) = config["availability"]["protocols"].as_array() {
        if !protocols.is_empty() && !protocols.iter().any(|p| p.as_str() == Some("ssh")) {
            bail!(Skip::Command);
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

fn normalize_line_ending(value: Option<&str>) -> Result<String> {
    let ending = value.unwrap_or("none");
    ensure!(
        matches!(ending, "none" | "lf" | "crlf" | "cr"),
        "Invalid Telnet line ending"
    );
    Ok(ending.into())
}
fn telnet_view(config: &Value) -> Result<TelnetView> {
    ensure!(
        matches!(
            config["upstream_proxy"]["mode"].as_str(),
            None | Some("direct" | "use_global")
        ),
        Skip::Proxy
    );
    ensure!(
        config["pre_connect_command"]
            .as_str()
            .is_none_or(|s| s.trim().is_empty()),
        Skip::PreConnect
    );
    let host = config["host"].as_str().unwrap_or_default().trim();
    let port: u16 = config["port"]
        .as_u64()
        .and_then(|n| n.try_into().ok())
        .unwrap_or(0);
    ensure!(!host.is_empty() && port > 0, "Invalid Telnet endpoint");
    Ok(TelnetView {
        host: host.into(),
        port,
        input_line_ending: normalize_line_ending(config["input_line_ending"].as_str())?,
        output_line_ending: normalize_line_ending(config["output_line_ending"].as_str())?,
    })
}
fn telnet_config(base: Option<&Value>, t: &LocalTelnet, created: &str) -> Result<Value> {
    let view = TelnetView {
        host: t.host.trim().into(),
        port: t.port,
        input_line_ending: normalize_line_ending(Some(t.input_line_ending.as_str()))?,
        output_line_ending: normalize_line_ending(Some(t.output_line_ending.as_str()))?,
    };
    ensure!(
        !t.name.trim().is_empty() && !view.host.is_empty() && view.port > 0,
        "Invalid Telnet profile"
    );
    if let Some(prev) = base {
        if let Ok(old) = telnet_view(prev) {
            if old == view {
                return Ok(prev.clone());
            }
        }
    }
    let mut out = base.cloned().unwrap_or_else(|| {
        json!({
            "id": t.id,
            "created_at": created,
        })
    });
    out["host"] = json!(view.host);
    out["port"] = json!(view.port);
    out["input_line_ending"] = json!(view.input_line_ending);
    out["output_line_ending"] = json!(view.output_line_ending);
    if !out["created_at"].is_string() && !created.is_empty() {
        out["created_at"] = json!(created);
    }
    Ok(out)
}
fn normalize_optional_text(value: Option<&str>) -> Option<String> {
    value
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(ToOwned::to_owned)
}
fn normalize_mosh_udp_port(value: &Value) -> Result<Value> {
    if value.is_null() {
        return Ok(json!({"mode": "automatic"}));
    }
    match value["mode"].as_str() {
        Some("automatic") => Ok(json!({"mode": "automatic"})),
        Some("fixed") => {
            let port: u16 = value["port"]
                .as_u64()
                .and_then(|n| n.try_into().ok())
                .unwrap_or(0);
            ensure!(port > 0, "Invalid fixed Mosh UDP port");
            Ok(json!({"mode": "fixed", "port": port}))
        }
        Some("range") => {
            let start: u16 = value["start"]
                .as_u64()
                .and_then(|n| n.try_into().ok())
                .unwrap_or(0);
            let end: u16 = value["end"]
                .as_u64()
                .and_then(|n| n.try_into().ok())
                .unwrap_or(0);
            ensure!(start > 0 && end >= start, "Invalid Mosh UDP port range");
            Ok(json!({"mode": "range", "start": start, "end": end}))
        }
        _ => bail!("Invalid Mosh UDP port selection"),
    }
}
fn normalize_mosh_ip_family(value: Option<&str>) -> Result<String> {
    let family = value.unwrap_or("auto");
    ensure!(
        matches!(family, "auto" | "ipv4" | "ipv6"),
        "Invalid Mosh IP family"
    );
    Ok(family.into())
}
fn normalize_mosh_prediction(value: Option<&str>) -> Result<String> {
    let mode = value.unwrap_or("adaptive");
    ensure!(
        matches!(mode, "adaptive" | "always" | "never"),
        "Invalid Mosh prediction mode"
    );
    Ok(mode.into())
}
fn mosh_view(config: &Value) -> Result<MoshView> {
    ensure!(
        config["proxy_chain"].as_array().is_none_or(Vec::is_empty),
        Skip::MoshJump
    );
    ensure!(
        config["legacy_ssh_compatibility"] != true
            && config["ssh_algorithms"]
                .as_object()
                .is_none_or(|m| m.values().all(|x| x.as_array().is_some_and(Vec::is_empty))),
        Skip::SshOptions
    );
    ensure!(
        config["pre_connect_command"]
            .as_str()
            .is_none_or(|s| s.trim().is_empty()),
        Skip::PreConnect
    );
    let host = config["host"].as_str().unwrap_or_default().trim();
    let ssh_port: u16 = config["ssh_port"]
        .as_u64()
        .and_then(|n| n.try_into().ok())
        .unwrap_or(22);
    let username = config["username"].as_str().unwrap_or_default().trim();
    ensure!(
        !host.is_empty() && ssh_port > 0 && !username.is_empty(),
        "Invalid Mosh endpoint"
    );
    let auth = &config["auth"];
    let raw_type = auth["type"]
        .as_str()
        .ok_or_else(|| anyhow::anyhow!("Missing Mosh authentication"))?;
    let (auth_type, empty_password) = match raw_type {
        "password" => ("password", auth["empty_password"] == true),
        "key" | "managed_key" => ("key", false),
        "keyboard_interactive" => ("keyboard_interactive", false),
        _ => bail!(Skip::Authentication),
    };
    let server_executable = config["server_executable"]
        .as_str()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or("mosh-server");
    Ok(MoshView {
        host: host.into(),
        ssh_port,
        username: username.into(),
        auth_type: auth_type.into(),
        empty_password,
        server_executable: server_executable.into(),
        udp_host_override: normalize_optional_text(config["udp_host_override"].as_str()),
        udp_port: normalize_mosh_udp_port(&config["udp_port"])?,
        ip_family: normalize_mosh_ip_family(config["ip_family"].as_str())?,
        prediction: normalize_mosh_prediction(config["prediction"].as_str())?,
        locale: normalize_optional_text(config["locale"].as_str()),
    })
}
fn mosh_auth_has_desktop_credentials(auth: &Value) -> bool {
    [
        "key_path",
        "cert_path",
        "key_id",
        "keychain_id",
        "passphrase_keychain_id",
    ]
    .iter()
    .any(|k| auth[k].as_str().is_some_and(|s| !s.is_empty()))
}
fn mosh_config(base: Option<&Value>, m: &LocalMosh, created: &str) -> Result<Value> {
    ensure!(
        matches!(
            m.auth_type.as_str(),
            "key" | "password" | "keyboard_interactive"
        ),
        "Invalid Mosh authentication"
    );
    if m.empty_password {
        ensure!(m.auth_type == "password", "Invalid Mosh empty password");
    }
    let view = MoshView {
        host: m.host.trim().into(),
        ssh_port: m.ssh_port,
        username: m.username.trim().into(),
        auth_type: m.auth_type.clone(),
        empty_password: m.empty_password,
        server_executable: m.server_executable.trim().into(),
        udp_host_override: normalize_optional_text(m.udp_host_override.as_deref()),
        udp_port: normalize_mosh_udp_port(&m.udp_port)?,
        ip_family: normalize_mosh_ip_family(Some(m.ip_family.as_str()))?,
        prediction: normalize_mosh_prediction(Some(m.prediction.as_str()))?,
        locale: normalize_optional_text(m.locale.as_deref()),
    };
    ensure!(
        !m.name.trim().is_empty()
            && !view.host.is_empty()
            && view.ssh_port > 0
            && !view.username.is_empty()
            && !view.server_executable.is_empty(),
        "Invalid Mosh profile"
    );
    let old = base.map(mosh_view).transpose()?;
    if old.as_ref().is_some_and(|o| o == &view) {
        return Ok(base.unwrap().clone());
    }
    let mut out = base.cloned().unwrap_or_else(|| {
        json!({
            "id": m.id,
            "legacy_ssh_compatibility": false,
            "created_at": created,
        })
    });
    // Never silently authorize desktop key/keychain references on a changed network target.
    if let Some(o) = &old {
        if (o.host.as_str(), o.ssh_port, o.username.as_str())
            != (view.host.as_str(), view.ssh_port, view.username.as_str())
            && mosh_auth_has_desktop_credentials(&out["auth"])
        {
            bail!(Skip::Rebind);
        }
    }
    out["host"] = json!(view.host);
    out["ssh_port"] = json!(view.ssh_port);
    out["username"] = json!(view.username);
    out["server_executable"] = json!(view.server_executable);
    out["udp_port"] = view.udp_port;
    out["ip_family"] = json!(view.ip_family);
    out["prediction"] = json!(view.prediction);
    if let Some(udp_host) = view.udp_host_override {
        out["udp_host_override"] = json!(udp_host);
    } else if let Some(obj) = out.as_object_mut() {
        obj.remove("udp_host_override");
    }
    if let Some(locale) = view.locale {
        out["locale"] = json!(locale);
    } else if let Some(obj) = out.as_object_mut() {
        obj.remove("locale");
    }
    if old
        .as_ref()
        .is_none_or(|o| o.auth_type != view.auth_type || o.empty_password != view.empty_password)
    {
        out["auth"] = match view.auth_type.as_str() {
            "password" => {
                let mut auth = json!({"type": "password"});
                if view.empty_password {
                    auth["empty_password"] = json!(true);
                }
                auth
            }
            "key" => json!({"type": "key", "key_path": "", "has_passphrase": false}),
            "keyboard_interactive" => json!({"type": "keyboard_interactive"}),
            _ => bail!("Invalid Mosh authentication"),
        };
    }
    if !out["created_at"].is_string() && !created.is_empty() {
        out["created_at"] = json!(created);
    }
    Ok(out)
}

fn looks_like_ble_mac(value: &str) -> bool {
    let value = value.trim();
    value.len() == 17
        && value.as_bytes().chunks(3).all(|pair| {
            pair[0].is_ascii_hexdigit()
                && pair[1].is_ascii_hexdigit()
                && (pair.len() == 2 || pair[2] == b':')
        })
}
fn canonical_ble_uuid(value: &str) -> Option<String> {
    let value = value.trim().to_ascii_lowercase();
    let parts: Vec<&str> = value.split('-').collect();
    let lengths = [8usize, 4, 4, 4, 12];
    if parts.len() != lengths.len()
        || parts
            .iter()
            .zip(lengths)
            .any(|(part, len)| part.len() != len || !part.bytes().all(|b| b.is_ascii_hexdigit()))
    {
        return None;
    }
    Some(value)
}
fn normalize_ble_line_ending(value: Option<&str>) -> Result<String> {
    let ending = value.unwrap_or("none");
    ensure!(
        matches!(ending, "none" | "lf" | "crlf" | "cr"),
        "Invalid BLE line ending"
    );
    Ok(ending.into())
}
fn normalize_ble_encoding(value: Option<&str>) -> Result<String> {
    let canonical = match value
        .unwrap_or("utf-8")
        .trim()
        .to_ascii_lowercase()
        .as_str()
    {
        "utf-8" | "utf8" => "utf-8",
        "gbk" => "gbk",
        "gb18030" => "gb18030",
        "big5" | "big-5" => "big5",
        // encoding_rs accepts several Shift_JIS labels, but desktop snapshots
        // serialize the enum variant as shift_jis.
        "shift-jis" | "shift_jis" | "shiftjis" | "sjis" => "shift_jis",
        "euc-jp" => "euc-jp",
        "euc-kr" => "euc-kr",
        "windows-1252" | "cp1252" => "windows-1252",
        _ => bail!("Invalid BLE encoding"),
    };
    Ok(canonical.into())
}
fn normalize_ble_backspace(value: Option<&str>) -> Result<String> {
    let sequence = value.unwrap_or("delete");
    ensure!(
        matches!(sequence, "delete" | "controlH"),
        "Invalid BLE backspace sequence"
    );
    Ok(sequence.into())
}
fn normalize_ble_delete(value: Option<&str>) -> Result<String> {
    let sequence = value.unwrap_or("csi3Tilde");
    ensure!(
        matches!(sequence, "csi3Tilde" | "delete" | "controlH"),
        "Invalid BLE delete sequence"
    );
    Ok(sequence.into())
}
fn ble_view(config: &Value) -> Result<BleView> {
    ensure!(
        config["pre_connect_command"]
            .as_str()
            .is_none_or(|s| s.trim().is_empty()),
        Skip::PreConnect
    );
    let mode = |key: &str| match config.get(key) {
        None | Some(Value::Null) => true,
        Some(value) => value.as_str() == Some("text"),
    };
    ensure!(
        mode("send_mode") && mode("display_mode"),
        Skip::UnsupportedMode
    );
    let service_uuid = canonical_ble_uuid(config["service_uuid"].as_str().unwrap_or_default())
        .ok_or_else(|| anyhow::anyhow!("Invalid BLE service UUID"))?;
    let device_mac =
        normalize_optional_text(config["device_mac"].as_str()).map(|s| s.to_ascii_lowercase());
    let device_name = normalize_optional_text(config["device_name"].as_str());
    let platform_identifier = normalize_optional_text(config["platform_identifier"].as_str())
        .map(|id| canonical_ble_uuid(&id).unwrap_or(id));
    // The mobile transport cannot resolve a peripheral from its name alone.
    ensure!(
        device_mac.is_some() || platform_identifier.is_some(),
        Skip::BleDevice
    );
    let terminal = &config["terminal"];
    let mtu = match config.get("mtu") {
        None | Some(Value::Null) => None,
        // An out-of-range MTU from an older snapshot only drops the override;
        // the rest of the configuration still syncs.
        Some(value) => value
            .as_u64()
            .and_then(|n| u16::try_from(n).ok())
            .filter(|n| (23..=517).contains(n)),
    };
    Ok(BleView {
        device_mac,
        device_name,
        platform_identifier,
        service_uuid,
        encoding: normalize_ble_encoding(terminal["encoding"].as_str())?,
        backspace_sequence: normalize_ble_backspace(terminal["backspaceSequence"].as_str())?,
        delete_sequence: normalize_ble_delete(terminal["deleteSequence"].as_str())?,
        input_line_ending: normalize_ble_line_ending(config["input_line_ending"].as_str())?,
        output_line_ending: normalize_ble_line_ending(config["output_line_ending"].as_str())?,
        local_echo: config["local_echo"].as_bool().unwrap_or(false),
        mtu,
        write_without_response: config["write_without_response"].as_bool().unwrap_or(true),
    })
}
fn ble_config(base: Option<&Value>, b: &LocalBle, created: &str) -> Result<Value> {
    ensure!(
        !b.id.is_empty() && !b.name.trim().is_empty(),
        "Invalid BLE profile"
    );
    let service_uuid = canonical_ble_uuid(&b.service_uuid)
        .ok_or_else(|| anyhow::anyhow!("Invalid BLE service UUID"))?;
    if let Some(mtu) = b.mtu {
        ensure!((23..=517).contains(&mtu), "Invalid BLE MTU");
    }
    let device_id = b.device_id.trim();
    ensure!(!device_id.is_empty(), "Missing BLE device");
    let prev_view = base.map(ble_view).transpose().ok().flatten();
    let is_mac = looks_like_ble_mac(device_id);
    let id_uuid = canonical_ble_uuid(device_id);
    let prev_mac = prev_view.as_ref().and_then(|v| v.device_mac.clone());
    let prev_identifier = prev_view
        .as_ref()
        .and_then(|v| v.platform_identifier.clone());
    // Keep the other platform's clue only while this platform's own identity
    // still points at the same saved device; otherwise it belongs to an old
    // peripheral and must not survive a device change.
    let (device_mac, platform_identifier) = if is_mac {
        let mac = device_id.to_ascii_lowercase();
        let identifier = prev_mac
            .as_deref()
            .is_some_and(|old| old.eq_ignore_ascii_case(&mac))
            .then_some(prev_identifier)
            .flatten();
        (Some(mac), identifier)
    } else if let Some(identifier) = id_uuid.clone() {
        let mac = prev_identifier
            .as_deref()
            .is_some_and(|old| old.eq_ignore_ascii_case(&identifier))
            .then_some(prev_mac)
            .flatten();
        (mac, Some(identifier))
    } else {
        (None, None)
    };
    let device_name = normalize_optional_text(Some(b.device_name.as_str()))
        .or_else(|| prev_view.as_ref().and_then(|v| v.device_name.clone()))
        .or_else(|| (!is_mac && id_uuid.is_none()).then(|| device_id.to_owned()));
    let view = BleView {
        device_mac,
        device_name,
        platform_identifier,
        service_uuid,
        encoding: normalize_ble_encoding(Some(&b.encoding))?,
        backspace_sequence: normalize_ble_backspace(Some(&b.backspace_sequence))?,
        delete_sequence: normalize_ble_delete(Some(&b.delete_sequence))?,
        input_line_ending: normalize_ble_line_ending(Some(&b.input_line_ending))?,
        output_line_ending: normalize_ble_line_ending(Some(&b.output_line_ending))?,
        local_echo: b.local_echo,
        mtu: b.mtu,
        write_without_response: b.write_without_response,
    };
    ensure!(
        view.device_mac.is_some() || view.platform_identifier.is_some(),
        Skip::BleDevice
    );
    if let Some(prev) = base
        && prev_view.as_ref() == Some(&view)
    {
        return Ok(prev.clone());
    }
    let mut out = base.cloned().unwrap_or_else(|| {
        json!({
            "id": b.id,
            "created_at": created,
        })
    });
    let object = out
        .as_object_mut()
        .ok_or_else(|| anyhow::anyhow!("Invalid BLE configuration"))?;
    for (name, value) in [
        ("device_mac", view.device_mac.as_ref()),
        ("device_name", view.device_name.as_ref()),
        ("platform_identifier", view.platform_identifier.as_ref()),
    ] {
        if let Some(value) = value {
            object.insert(name.into(), json!(value));
        } else {
            object.remove(name);
        }
    }
    object.insert("service_uuid".into(), json!(view.service_uuid));
    // Missing desktop options inherit application defaults. Only materialize
    // an override when that particular option changed on the phone.
    let previous = prev_view.as_ref();
    for (key, value, old) in [
        ("encoding", &view.encoding, previous.map(|v| &v.encoding)),
        (
            "backspaceSequence",
            &view.backspace_sequence,
            previous.map(|v| &v.backspace_sequence),
        ),
        (
            "deleteSequence",
            &view.delete_sequence,
            previous.map(|v| &v.delete_sequence),
        ),
    ] {
        if old != Some(value) {
            let terminal = object.entry("terminal").or_insert_with(|| json!({}));
            ensure!(
                terminal.is_object() || terminal.is_null(),
                "Invalid BLE terminal"
            );
            terminal[key] = json!(value);
        }
    }
    object.insert("input_line_ending".into(), json!(view.input_line_ending));
    object.insert("output_line_ending".into(), json!(view.output_line_ending));
    object.insert("local_echo".into(), json!(view.local_echo));
    object.insert(
        "write_without_response".into(),
        json!(view.write_without_response),
    );
    if let Some(mtu) = view.mtu {
        object.insert("mtu".into(), json!(mtu));
    } else {
        object.remove("mtu");
    }
    if !out["created_at"].is_string() && !created.is_empty() {
        out["created_at"] = json!(created);
    }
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
    matches!(
        kind,
        "connection" | "forward" | "quick_command" | "telnet" | "mosh" | "ble"
    )
}
fn owned(f: &SyncField) -> bool {
    match f.resource.kind.as_str() {
        "connection" | "telnet" | "mosh" | "ble" => matches!(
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
        "telnet" => Ok(serde_json::to_value(telnet_view(&raw)?)?),
        "mosh" => Ok(serde_json::to_value(mosh_view(&raw)?)?),
        "ble" => Ok(serde_json::to_value(ble_view(&raw)?)?),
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
    excluded: BTreeMap<(String, String), Skip>,
    resolved: bool,
}
impl Session {
    pub fn new(store: ReplicaStore) -> Self {
        Self {
            store,
            incoming: oxideterm_sync_core::SyncReplica::new(uuid::Uuid::nil()),
            local: None,
            changed: BTreeSet::new(),
            excluded: BTreeMap::new(),
            resolved: false,
        }
    }
    pub fn capture(
        &mut self,
        hosts: Vec<LocalHost>,
        forwards: Vec<LocalForward>,
        commands: Vec<LocalQuickCommand>,
        telnets: Vec<LocalTelnet>,
        moshes: Vec<LocalMosh>,
        bles: Vec<LocalBle>,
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
                && let Err(error) = display(&f.resource.kind, "configuration", Some(v))
            {
                self.excluded.insert(
                    (f.resource.kind.clone(), f.resource.id.clone()),
                    Skip::from_error(&error),
                );
            }
        }
        for c in self.incoming.conflicts()? {
            if is_synced_kind(&c.field.resource.kind)
                && c.field.group == "configuration"
                && let Some(error) = c.candidates.iter().find_map(|v| {
                    display(
                        &c.field.resource.kind,
                        "configuration",
                        self.incoming.candidate_value(v),
                    )
                    .err()
                })
            {
                self.excluded.insert(
                    (c.field.resource.kind.clone(), c.field.resource.id.clone()),
                    Skip::from_error(&error),
                );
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
            if h.invalid || self.excluded.contains_key(&key) {
                self.excluded.entry(key).or_insert(Skip::Jump);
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
                Err(error) if prev.is_some() => {
                    self.excluded.insert(key, Skip::from_error(&error));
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
                        .contains_key(&("connection".into(), fv.owner_connection_id))
                    {
                        self.excluded
                            .insert(("forward".into(), f.resource.id.clone()), Skip::Owner);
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
                                .contains_key(&("connection".into(), fv.owner_connection_id))
                        })
                }) {
                    self.excluded
                        .insert(("forward".into(), c.field.resource.id.clone()), Skip::Owner);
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
            if self.excluded.contains_key(&key) || !valid_local_hosts.contains(&fwd.host_id) {
                self.excluded.entry(key).or_insert(Skip::Owner);
                continue;
            }
            let prev = base
                .get(&field_of("forward", id, "configuration"))
                .or_else(|| remote.get(&field_of("forward", id, "configuration")))
                .map(FieldValue::decode::<Value>)
                .transpose()?;
            let configuration = match forward_config(prev.as_ref(), &fwd, created) {
                Ok(v) => v,
                Err(error) if prev.is_some() => {
                    self.excluded.insert(key, Skip::from_error(&error));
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
            if self.excluded.contains_key(&key) {
                continue;
            }
            let prev = base
                .get(&field_of("quick_command", id, "configuration"))
                .or_else(|| remote.get(&field_of("quick_command", id, "configuration")))
                .map(FieldValue::decode::<Value>)
                .transpose()?;
            let configuration = match command_config(prev.as_ref(), &cmd, created_ms) {
                Ok(v) => v,
                Err(error) if prev.is_some() => {
                    self.excluded.insert(key, Skip::from_error(&error));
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
        for t in telnets {
            ensure!(
                !t.id.is_empty() && seen.insert(("telnet".into(), t.id.clone())),
                "Duplicate Telnet profile"
            );
            let id = &t.id;
            let key = ("telnet".into(), id.clone());
            if self.excluded.contains_key(&key) {
                continue;
            }
            let prev = base
                .get(&field_of("telnet", id, "configuration"))
                .or_else(|| remote.get(&field_of("telnet", id, "configuration")))
                .map(FieldValue::decode::<Value>)
                .transpose()?;
            let configuration = match telnet_config(prev.as_ref(), &t, created) {
                Ok(v) => v,
                Err(error) if prev.is_some() => {
                    self.excluded.insert(key, Skip::from_error(&error));
                    continue;
                }
                Err(e) => return Err(e),
            };
            current.insert(
                field_of("telnet", id, "$present"),
                FieldValue::encode(&true)?,
            );
            current.insert(field_of("telnet", id, "name"), FieldValue::encode(&t.name)?);
            if let Some(group) = &t.group {
                current.insert(field_of("telnet", id, "group"), FieldValue::encode(group)?);
            } else if base
                .get(&field_of("telnet", id, "group"))
                .is_some_and(|v| v.decode::<Value>().ok() == Some(Value::Null))
            {
                current.insert(
                    field_of("telnet", id, "group"),
                    FieldValue::encode(&Value::Null)?,
                );
            }
            current.insert(
                field_of("telnet", id, "configuration"),
                FieldValue::encode(&configuration)?,
            );
        }
        for m in moshes {
            ensure!(
                !m.id.is_empty() && seen.insert(("mosh".into(), m.id.clone())),
                "Duplicate Mosh profile"
            );
            let id = &m.id;
            let key = ("mosh".into(), id.clone());
            if self.excluded.contains_key(&key) {
                continue;
            }
            let prev = base
                .get(&field_of("mosh", id, "configuration"))
                .or_else(|| remote.get(&field_of("mosh", id, "configuration")))
                .map(FieldValue::decode::<Value>)
                .transpose()?;
            let configuration = match mosh_config(prev.as_ref(), &m, created) {
                Ok(v) => v,
                Err(error) if prev.is_some() => {
                    self.excluded.insert(key, Skip::from_error(&error));
                    continue;
                }
                Err(e) => return Err(e),
            };
            current.insert(field_of("mosh", id, "$present"), FieldValue::encode(&true)?);
            current.insert(field_of("mosh", id, "name"), FieldValue::encode(&m.name)?);
            if let Some(group) = &m.group {
                current.insert(field_of("mosh", id, "group"), FieldValue::encode(group)?);
            } else if base
                .get(&field_of("mosh", id, "group"))
                .is_some_and(|v| v.decode::<Value>().ok() == Some(Value::Null))
            {
                current.insert(
                    field_of("mosh", id, "group"),
                    FieldValue::encode(&Value::Null)?,
                );
            }
            current.insert(
                field_of("mosh", id, "configuration"),
                FieldValue::encode(&configuration)?,
            );
        }
        for b in bles {
            ensure!(
                !b.id.is_empty() && seen.insert(("ble".into(), b.id.clone())),
                "Duplicate BLE profile"
            );
            let id = &b.id;
            let key = ("ble".into(), id.clone());
            if self.excluded.contains_key(&key) {
                continue;
            }
            let prev = base
                .get(&field_of("ble", id, "configuration"))
                .or_else(|| remote.get(&field_of("ble", id, "configuration")))
                .map(FieldValue::decode::<Value>)
                .transpose()?;
            let configuration = match ble_config(prev.as_ref(), &b, created) {
                Ok(v) => v,
                Err(error) if prev.is_some() => {
                    self.excluded.insert(key, Skip::from_error(&error));
                    continue;
                }
                Err(e) => return Err(e),
            };
            current.insert(field_of("ble", id, "$present"), FieldValue::encode(&true)?);
            current.insert(field_of("ble", id, "name"), FieldValue::encode(&b.name)?);
            if let Some(group) = &b.group {
                current.insert(field_of("ble", id, "group"), FieldValue::encode(group)?);
            } else if base
                .get(&field_of("ble", id, "group"))
                .is_some_and(|v| v.decode::<Value>().ok() == Some(Value::Null))
            {
                current.insert(
                    field_of("ble", id, "group"),
                    FieldValue::encode(&Value::Null)?,
                );
            }
            current.insert(
                field_of("ble", id, "configuration"),
                FieldValue::encode(&configuration)?,
            );
        }
        let mut selected = BTreeSet::new();
        for (f, v) in &base {
            let key = (f.resource.kind.clone(), f.resource.id.clone());
            if self.excluded.contains_key(&key) || (seen.contains(&key) && !owned(f)) {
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
                        .contains_key(&(c.field.resource.kind.clone(), c.field.resource.id.clone()))
            })
            .collect())
    }
    fn deleted_ids(&mut self, kind: &str) -> Result<Vec<String>> {
        let replica = self.store.edit()?.replica_mut();
        let mut deleted = Vec::new();
        for r in replica.resources()?.into_iter().filter(|r| r.kind == kind) {
            if self.excluded.contains_key(&(kind.into(), r.id.clone())) {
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
                    .contains_key(&("connection".into(), f.resource.id.clone()))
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
        let deleted_telnets = self.deleted_ids("telnet")?;
        let deleted_moshes = self.deleted_ids("mosh")?;
        let deleted_bles = self.deleted_ids("ble")?;
        let active_hosts = self.valid_active_hosts(&values);
        let mut supported = values.clone();
        supported.retain(|f, _| {
            let kind = f.resource.kind.as_str();
            let id = f.resource.id.as_str();
            if self.excluded.contains_key(&(kind.into(), id.into())) {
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
                "telnet" => values
                    .get(&field_of("telnet", id, "configuration"))
                    .is_some_and(|v| display("telnet", "configuration", Some(v)).is_ok()),
                "mosh" => values
                    .get(&field_of("mosh", id, "configuration"))
                    .is_some_and(|v| display("mosh", "configuration", Some(v)).is_ok()),
                "ble" => values
                    .get(&field_of("ble", id, "configuration"))
                    .is_some_and(|v| display("ble", "configuration", Some(v)).is_ok()),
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
                "telnet" => cloud_all
                    .get(&field_of("telnet", id, "configuration"))
                    .is_some_and(|v| display("telnet", "configuration", Some(v)).is_ok()),
                "mosh" => cloud_all
                    .get(&field_of("mosh", id, "configuration"))
                    .is_some_and(|v| display("mosh", "configuration", Some(v)).is_ok()),
                "ble" => cloud_all
                    .get(&field_of("ble", id, "configuration"))
                    .is_some_and(|v| display("ble", "configuration", Some(v)).is_ok()),
                _ => false,
            }
        });
        let local_values = self.local.as_ref().unwrap();
        let excluded_for = |kind: &str| -> Vec<&str> {
            self.excluded
                .keys()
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
        let mut skipped = Vec::new();
        for ((kind, id), reason) in &self.excluded {
            let label = if kind == "forward" {
                "description"
            } else {
                "name"
            };
            let field = field_of(kind, id, label);
            let name = cloud_all
                .get(&field)
                .and_then(|value| value.decode::<String>().ok());
            skipped.push(json!({"kind": kind, "id": id, "name": name, "reason": reason}));
        }
        Ok(json!({
            "skipped": skipped,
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
            "telnets": {
                "excluded": excluded_for("telnet"),
                "deleted": deleted_telnets,
                "cloud": projection("telnet", &cloud)?,
                "local": projection("telnet", local_values)?,
                "merged": projection("telnet", &supported)?,
                "outgoing": outgoing_for("telnet"),
            },
            "moshes": {
                "excluded": excluded_for("mosh"),
                "deleted": deleted_moshes,
                "cloud": projection("mosh", &cloud)?,
                "local": projection("mosh", local_values)?,
                "merged": projection("mosh", &supported)?,
                "outgoing": outgoing_for("mosh"),
            },
            "bles": {
                "excluded": excluded_for("ble"),
                "deleted": deleted_bles,
                "cloud": projection("ble", &cloud)?,
                "local": projection("ble", local_values)?,
                "merged": projection("ble", &supported)?,
                "outgoing": outgoing_for("ble"),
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
                    "telnet" => {
                        let l = telnet_view(&local)?;
                        choice = Some(FieldValue::encode(&telnet_config(
                            Some(&raw),
                            &LocalTelnet {
                                id: c.field.resource.id.clone(),
                                name: "telnet".into(),
                                group: None,
                                host: l.host,
                                port: l.port,
                                input_line_ending: l.input_line_ending,
                                output_line_ending: l.output_line_ending,
                            },
                            "",
                        )?)?);
                    }
                    "mosh" => {
                        let l = mosh_view(&local)?;
                        choice = Some(FieldValue::encode(&mosh_config(
                            Some(&raw),
                            &LocalMosh {
                                id: c.field.resource.id.clone(),
                                name: "mosh".into(),
                                group: None,
                                host: l.host,
                                ssh_port: l.ssh_port,
                                username: l.username,
                                auth_type: l.auth_type,
                                empty_password: l.empty_password,
                                server_executable: l.server_executable,
                                udp_host_override: l.udp_host_override,
                                udp_port: l.udp_port,
                                ip_family: l.ip_family,
                                prediction: l.prediction,
                                locale: l.locale,
                            },
                            "",
                        )?)?);
                    }
                    "ble" => {
                        let mut l = ble_view(&local)?;
                        // Picking the phone's device must not turn inherited
                        // or unchanged options into overrides on the desktop.
                        let base = self
                            .store
                            .effective()
                            .get(&c.field)
                            .map(FieldValue::decode::<Value>)
                            .transpose()?;
                        let remote = ble_view(&raw)?;
                        let unchanged = |key: &str| {
                            let value = &local["terminal"][key];
                            value.is_null()
                                || base.as_ref().is_some_and(|v| &v["terminal"][key] == value)
                        };
                        if unchanged("encoding") {
                            l.encoding = remote.encoding;
                        }
                        if unchanged("backspaceSequence") {
                            l.backspace_sequence = remote.backspace_sequence;
                        }
                        if unchanged("deleteSequence") {
                            l.delete_sequence = remote.delete_sequence;
                        }
                        let device_mac = l.device_mac.clone();
                        let platform_identifier = l.platform_identifier.clone();
                        let device_id = device_mac
                            .clone()
                            .or_else(|| platform_identifier.clone())
                            .unwrap_or_default();
                        let mut config = ble_config(
                            Some(&raw),
                            &LocalBle {
                                id: c.field.resource.id.clone(),
                                name: "ble".into(),
                                group: None,
                                device_id,
                                device_name: l.device_name.unwrap_or_default(),
                                service_uuid: l.service_uuid,
                                encoding: l.encoding,
                                backspace_sequence: l.backspace_sequence,
                                delete_sequence: l.delete_sequence,
                                input_line_ending: l.input_line_ending,
                                output_line_ending: l.output_line_ending,
                                local_echo: l.local_echo,
                                mtu: l.mtu,
                                write_without_response: l.write_without_response,
                            },
                            "",
                        )?;
                        // A phone candidate is a complete snapshot; its paired
                        // identities stay together even when the desktop base
                        // points at another device.
                        if let Some(object) = config.as_object_mut() {
                            if let Some(mac) = &device_mac {
                                object.insert("device_mac".into(), json!(mac));
                            } else {
                                object.remove("device_mac");
                            }
                            if let Some(identifier) = &platform_identifier {
                                object.insert("platform_identifier".into(), json!(identifier));
                            } else {
                                object.remove("platform_identifier");
                            }
                        }
                        choice = Some(FieldValue::encode(&config)?);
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
    pub fn stage_passwords(&mut self, passwords: BTreeMap<String, String>) -> Result<()> {
        ensure!(
            self.local.is_some() && self.active_conflicts()?.is_empty(),
            "Refresh preview"
        );
        self.store.stage_passwords(passwords)
    }
    pub fn commit(
        &mut self,
        applied: BTreeSet<String>,
        applied_forwards: BTreeSet<String>,
        applied_commands: BTreeSet<String>,
        applied_telnets: BTreeSet<String>,
        applied_moshes: BTreeSet<String>,
        applied_bles: BTreeSet<String>,
        excluded_bles: BTreeSet<String>,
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
                && !self.excluded.contains_key(&key)
            {
                if let Ok(fv) = v.decode::<Value>().and_then(|raw| forward_view(&raw)) {
                    if !active_hosts.contains(&fv.owner_connection_id)
                        && !self
                            .excluded
                            .contains_key(&("connection".into(), fv.owner_connection_id))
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
            "telnet" => applied_telnets.contains(&f.resource.id),
            "mosh" => applied_moshes.contains(&f.resource.id),
            "ble" => {
                applied_bles.contains(&f.resource.id) && !excluded_bles.contains(&f.resource.id)
            }
            _ => false,
        });
        values.retain(|f, _| {
            !self
                .excluded
                .contains_key(&(f.resource.kind.clone(), f.resource.id.clone()))
                && !(f.resource.kind == "ble" && excluded_bles.contains(&f.resource.id))
        });
        projection("connection", &values)?;
        projection("forward", &values)?;
        projection("quick_command", &values)?;
        projection("telnet", &values)?;
        projection("mosh", &values)?;
        projection("ble", &values)?;
        for (f, v) in self.store.effective() {
            if self
                .excluded
                .contains_key(&(f.resource.kind.clone(), f.resource.id.clone()))
                || (f.resource.kind == "ble" && excluded_bles.contains(&f.resource.id))
            {
                values.insert(f.clone(), v.clone());
            }
        }
        self.store.save_checkpoint(
            values,
            (!self.changed.is_empty()
                || self.resolved
                || tombstones_added
                || self.store.has_password_changes())
            .then_some(now),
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

    fn ble_config_fixture() -> Value {
        json!({
            "id": "b1",
            "device_mac": "c0:aa:bb:cc:dd:ee",
            "device_name": "Bridge",
            "platform_identifier": "11111111-2222-3333-4444-555555555555",
            "service_uuid": "6e400001-b5a3-f393-e0a9-e50e24dcca9e",
            "terminal": {
                "encoding": "utf-8",
                "backspaceSequence": "delete",
                "deleteSequence": "csi3Tilde"
            },
            "input_line_ending": "none",
            "output_line_ending": "none",
            "local_echo": false,
            "write_without_response": true,
            "created_at": "2026-01-01T00:00:00Z"
        })
    }

    fn local_ble(device_id: &str, device_name: &str) -> LocalBle {
        LocalBle {
            id: "b1".into(),
            name: "Bridge".into(),
            group: None,
            device_id: device_id.into(),
            device_name: device_name.into(),
            service_uuid: "6e400001-b5a3-f393-e0a9-e50e24dcca9e".into(),
            encoding: "utf-8".into(),
            backspace_sequence: "delete".into(),
            delete_sequence: "csi3Tilde".into(),
            input_line_ending: "none".into(),
            output_line_ending: "none".into(),
            local_echo: false,
            mtu: None,
            write_without_response: true,
        }
    }

    #[test]
    fn ble_config_drops_stale_other_platform_identity_on_device_change() {
        let base = ble_config_fixture();
        let same_mac =
            ble_config(Some(&base), &local_ble("C0:AA:BB:CC:DD:EE", "Bridge"), "").unwrap();
        assert_eq!(same_mac["device_mac"], "c0:aa:bb:cc:dd:ee");
        assert_eq!(
            same_mac["platform_identifier"],
            "11111111-2222-3333-4444-555555555555"
        );

        let other_mac =
            ble_config(Some(&base), &local_ble("d0:aa:bb:cc:dd:ee", "Bridge"), "").unwrap();
        assert_eq!(other_mac["device_mac"], "d0:aa:bb:cc:dd:ee");
        assert!(other_mac.get("platform_identifier").is_none());

        let same_uuid = ble_config(
            Some(&base),
            &local_ble("11111111-2222-3333-4444-555555555555", "Bridge"),
            "",
        )
        .unwrap();
        assert_eq!(same_uuid["device_mac"], "c0:aa:bb:cc:dd:ee");
        assert_eq!(
            same_uuid["platform_identifier"],
            "11111111-2222-3333-4444-555555555555"
        );

        let other_uuid = ble_config(
            Some(&base),
            &local_ble("AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE", "Bridge"),
            "",
        )
        .unwrap();
        assert!(other_uuid.get("device_mac").is_none());
        assert_eq!(
            other_uuid["platform_identifier"],
            "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
        );
    }

    #[test]
    fn ble_mtu_must_stay_within_negotiable_range() {
        let mut config = ble_config_fixture();
        // Remote views with an out-of-range MTU keep syncing without it.
        config["mtu"] = json!(22);
        assert_eq!(ble_view(&config).unwrap().mtu, None);
        config["mtu"] = json!(518);
        assert_eq!(ble_view(&config).unwrap().mtu, None);
        config["mtu"] = json!(23);
        assert_eq!(ble_view(&config).unwrap().mtu, Some(23));
        config["mtu"] = json!(517);
        assert_eq!(ble_view(&config).unwrap().mtu, Some(517));

        // Locally produced configurations must never contain an invalid MTU.
        let mut local = local_ble("c0:aa:bb:cc:dd:ee", "Bridge");
        local.mtu = Some(22);
        assert!(ble_config(None, &local, "").is_err());
        local.mtu = Some(518);
        assert!(ble_config(None, &local, "").is_err());
        local.mtu = Some(23);
        assert!(ble_config(None, &local, "").is_ok());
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
            preview["skipped"][0],
            json!({"kind":"connection","id":"h_bad","name":"ProxyCmd","reason":"proxy"})
        );
        assert_eq!(preview["skipped"][1]["reason"], "owner");
        assert_eq!(preview["skipped"][2]["reason"], "socks");
        assert_eq!(preview["skipped"][3]["reason"], "command");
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
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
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
                vec![],
                vec![],
                vec![],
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
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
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

    #[test]
    fn protocol_profiles_sync_preserve_desktop_metadata_and_exclude_unsupported() {
        let dir = std::env::temp_dir().join(format!("oxide-sync-tm-{}", Uuid::new_v4()));
        fs::create_dir_all(&dir).unwrap();
        let key = [11u8; 32];
        let pw = b"test-password".to_vec();
        let desktop_actor = Uuid::from_u128(20);
        let mut desktop = SyncReplica::new(desktop_actor);
        let mut initial = SyncValues::new();
        let scope = BTreeSet::from([
            SyncResource {
                kind: "telnet".into(),
                id: "t1".into(),
            },
            SyncResource {
                kind: "telnet".into(),
                id: "t_bad".into(),
            },
            SyncResource {
                kind: "mosh".into(),
                id: "m1".into(),
            },
            SyncResource {
                kind: "mosh".into(),
                id: "m_bad_hop".into(),
            },
            SyncResource {
                kind: "mosh".into(),
                id: "m_bad_auth".into(),
            },
            SyncResource {
                kind: "ble".into(),
                id: "b1".into(),
            },
            SyncResource {
                kind: "ble".into(),
                id: "b_bad".into(),
            },
        ]);
        test_set(&mut initial, "telnet", "t1", "$present", json!(true));
        test_set(&mut initial, "telnet", "t1", "name", json!("Core Router"));
        test_set(&mut initial, "telnet", "t1", "group", json!("Network"));
        test_set(
            &mut initial,
            "telnet",
            "t1",
            "notes",
            json!("Rack 4 console"),
        );
        test_set(
            &mut initial,
            "telnet",
            "t1",
            "configuration",
            json!({
                "id": "t1",
                "host": "192.0.2.20",
                "port": 2323,
                "input_line_ending": "crlf",
                "output_line_ending": "lf",
                "upstream_proxy": { "mode": "direct" },
                "terminal": { "encoding": "gb18030" },
                "connect_on_open": true,
                "created_at": "2026-11-29T00:00:00Z"
            }),
        );
        test_set(&mut initial, "telnet", "t_bad", "$present", json!(true));
        test_set(&mut initial, "telnet", "t_bad", "name", json!("Proxied"));
        test_set(
            &mut initial,
            "telnet",
            "t_bad",
            "configuration",
            json!({
                "id": "t_bad",
                "host": "192.0.2.21",
                "port": 23,
                "upstream_proxy": { "mode": "custom", "host": "127.0.0.1", "port": 1080 }
            }),
        );

        test_set(&mut initial, "mosh", "m1", "$present", json!(true));
        test_set(&mut initial, "mosh", "m1", "name", json!("Mobile Dev"));
        test_set(&mut initial, "mosh", "m1", "group", json!("Ops"));
        test_set(
            &mut initial,
            "mosh",
            "m1",
            "configuration",
            json!({
                "id": "m1",
                "host": "192.0.2.30",
                "ssh_port": 2222,
                "username": "ops",
                "auth": { "type": "managed_key", "key_id": "desktop-key-1" },
                "server_executable": "/usr/local/bin/mosh-server",
                "udp_host_override": "192.0.2.31",
                "udp_port": { "mode": "range", "start": 60000, "end": 60010 },
                "ip_family": "ipv4",
                "prediction": "adaptive",
                "locale": "en_US.UTF-8",
                "terminal": { "scrollback": 5000 },
                "created_at": "2026-11-29T00:00:00Z"
            }),
        );
        test_set(&mut initial, "mosh", "m_bad_hop", "$present", json!(true));
        test_set(&mut initial, "mosh", "m_bad_hop", "name", json!("Via Jump"));
        test_set(
            &mut initial,
            "mosh",
            "m_bad_hop",
            "configuration",
            json!({
                "id": "m_bad_hop",
                "host": "192.0.2.32",
                "ssh_port": 22,
                "username": "ops",
                "auth": { "type": "password" },
                "proxy_chain": [{ "host": "192.0.2.1", "port": 22, "username": "jump", "auth_type": "key" }]
            }),
        );
        test_set(&mut initial, "mosh", "m_bad_auth", "$present", json!(true));
        test_set(&mut initial, "mosh", "m_bad_auth", "name", json!("Agent"));
        test_set(
            &mut initial,
            "mosh",
            "m_bad_auth",
            "configuration",
            json!({
                "id": "m_bad_auth",
                "host": "192.0.2.33",
                "ssh_port": 22,
                "username": "ops",
                "auth": { "type": "agent" }
            }),
        );

        test_set(&mut initial, "ble", "b1", "$present", json!(true));
        test_set(&mut initial, "ble", "b1", "name", json!("Serial Bridge"));
        test_set(&mut initial, "ble", "b1", "group", json!("Lab"));
        test_set(&mut initial, "ble", "b1", "notes", json!("Desk drawer"));
        test_set(
            &mut initial,
            "ble",
            "b1",
            "configuration",
            json!({
                "id": "b1",
                "adapter_mac": "aa:bb:cc:dd:ee:ff",
                "device_mac": "c0:aa:bb:cc:dd:ee",
                "device_name": "Serial-Bridge",
                "platform_identifier": "11111111-2222-3333-4444-555555555555",
                "service_uuid": "6e400001-b5a3-f393-e0a9-e50e24dcca9e",
                "terminal": {
                    "encoding": "gb18030",
                    "backspaceSequence": "controlH",
                    "deleteSequence": "delete",
                    "semanticScheme": "ansi",
                    "sessionLogPolicy": "disabled"
                },
                "input_line_ending": "crlf",
                "output_line_ending": "lf",
                "send_mode": "text",
                "display_mode": "text",
                "local_echo": true,
                "mtu": 185,
                "write_without_response": false,
                "connect_on_open": true,
                "created_at": "2026-11-29T00:00:00Z"
            }),
        );
        test_set(&mut initial, "ble", "b_bad", "$present", json!(true));
        test_set(&mut initial, "ble", "b_bad", "name", json!("PreCommand"));
        test_set(
            &mut initial,
            "ble",
            "b_bad",
            "configuration",
            json!({
                "id": "b_bad",
                "device_name": "Bridge-2",
                "service_uuid": "6e400001-b5a3-f393-e0a9-e50e24dcca9e",
                "pre_connect_command": "echo ready"
            }),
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
                vec![],
                vec![],
                vec![],
                "2026-11-29T01:00:00Z",
                1700000001000,
            )
            .unwrap();
        let preview = session.preview().unwrap();
        assert_eq!(preview["telnets"]["excluded"], json!(["t_bad"]));
        assert_eq!(
            preview["telnets"]["merged"]["t1"]["configuration"]["port"],
            2323
        );
        assert_eq!(
            preview["moshes"]["excluded"],
            json!(["m_bad_auth", "m_bad_hop"])
        );
        assert_eq!(
            preview["moshes"]["merged"]["m1"]["configuration"]["auth_type"],
            "key"
        );
        assert_eq!(
            preview["moshes"]["merged"]["m1"]["configuration"]["udp_port"],
            json!({ "mode": "range", "start": 60000, "end": 60010 })
        );
        assert_eq!(preview["bles"]["excluded"], json!(["b_bad"]));
        assert_eq!(
            preview["bles"]["merged"]["b1"]["configuration"]["device_mac"],
            "c0:aa:bb:cc:dd:ee"
        );
        assert_eq!(
            preview["bles"]["merged"]["b1"]["configuration"]["encoding"],
            "gb18030"
        );
        assert_eq!(
            preview["bles"]["merged"]["b1"]["configuration"]["backspace_sequence"],
            "controlH"
        );
        assert!(preview["skipped"].as_array().unwrap().iter().any(|item| {
            item["kind"] == "ble" && item["id"] == "b_bad" && item["reason"] == "pre_connect"
        }));

        let txn1 = Uuid::new_v4();
        session
            .commit(
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::from(["t1".into()]),
                BTreeSet::from(["m1".into()]),
                BTreeSet::from(["b1".into()]),
                BTreeSet::new(),
                1000,
                txn1,
            )
            .unwrap();
        drop(session);

        // Phone edits Telnet port and Mosh prediction (preserving desktop key_id & terminal options),
        // and creates a new mobile Telnet profile.
        let store2 = ReplicaStore::open_after_apply(
            &dir.join("phone"),
            key.into(),
            pw.clone().into(),
            Some(txn1),
        )
        .unwrap();
        let mut session2 = Session::new(store2);
        session2.merge(&pub_path, &pub_bytes).unwrap();
        session2
            .capture(
                vec![],
                vec![],
                vec![],
                vec![
                    serde_json::from_value::<LocalTelnet>(json!({
                        "id": "t1",
                        "name": "Core Router",
                        "group": "Network",
                        "host": "192.0.2.20",
                        "port": 2324,
                        "input_line_ending": "crlf",
                        "output_line_ending": "lf"
                    }))
                    .unwrap(),
                    serde_json::from_value::<LocalTelnet>(json!({
                        "id": "t_mobile",
                        "name": "Lab Switch",
                        "group": Value::Null,
                        "host": "192.0.2.40",
                        "port": 23,
                        "input_line_ending": "none",
                        "output_line_ending": "none"
                    }))
                    .unwrap(),
                ],
                vec![
                    serde_json::from_value::<LocalMosh>(json!({
                        "id": "m1",
                        "name": "Mobile Dev",
                        "group": "Ops",
                        "host": "192.0.2.30",
                        "ssh_port": 2222,
                        "username": "ops",
                        "auth_type": "key",
                        "empty_password": false,
                        "server_executable": "/usr/local/bin/mosh-server",
                        "udp_host_override": "192.0.2.31",
                        "udp_port": { "mode": "range", "start": 60000, "end": 60010 },
                        "ip_family": "ipv4",
                        "prediction": "always",
                        "locale": "en_US.UTF-8"
                    }))
                    .unwrap(),
                ],
                vec![
                    serde_json::from_value::<LocalBle>(json!({
                        "id": "b1",
                        "name": "Serial Bridge",
                        "group": "Lab",
                        "device_id": "c0:aa:bb:cc:dd:ee",
                        "device_name": "Serial-Bridge",
                        "service_uuid": "6e400001-b5a3-f393-e0a9-e50e24dcca9e",
                        "encoding": "gbk",
                        "backspace_sequence": "delete",
                        "delete_sequence": "csi3Tilde",
                        "input_line_ending": "lf",
                        "output_line_ending": "crlf",
                        "local_echo": false,
                        "mtu": null,
                        "write_without_response": true
                    }))
                    .unwrap(),
                    serde_json::from_value::<LocalBle>(json!({
                        "id": "b_mobile",
                        "name": "Mobile Sensor",
                        "group": Value::Null,
                        "device_id": "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
                        "device_name": "Mobile Sensor",
                        "service_uuid": "6e400001-b5a3-f393-e0a9-e50e24dcca9e",
                        "encoding": "big5",
                        "backspace_sequence": "controlH",
                        "delete_sequence": "controlH",
                        "input_line_ending": "none",
                        "output_line_ending": "none",
                        "local_echo": true,
                        "mtu": 247,
                        "write_without_response": false
                    }))
                    .unwrap(),
                ],
                "2026-11-29T02:00:00Z",
                1700000002000,
            )
            .unwrap();
        let txn2 = Uuid::new_v4();
        session2
            .commit(
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::from(["t1".into(), "t_mobile".into()]),
                BTreeSet::from(["m1".into()]),
                BTreeSet::from(["b1".into(), "b_mobile".into()]),
                BTreeSet::new(),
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
        let mut verifier = Reader::for_device(pw.into(), Uuid::from_u128(99));
        let snap = verifier.decode_snapshot(upload_path, upload_bytes).unwrap();
        let check_rep = SyncReplica::load(snap, Uuid::from_u128(99)).unwrap();
        let final_vals = check_rep
            .materialize(&SyncValues::new(), &check_rep.resources().unwrap())
            .unwrap();

        let t1_cfg: Value = final_vals[&test_field("telnet", "t1", "configuration")]
            .decode()
            .unwrap();
        assert_eq!(t1_cfg["port"], 2324);
        assert_eq!(t1_cfg["terminal"]["encoding"], "gb18030");
        assert_eq!(t1_cfg["connect_on_open"], true);
        assert_eq!(
            final_vals[&test_field("telnet", "t1", "notes")]
                .decode::<String>()
                .unwrap(),
            "Rack 4 console"
        );

        let m1_cfg: Value = final_vals[&test_field("mosh", "m1", "configuration")]
            .decode()
            .unwrap();
        assert_eq!(m1_cfg["prediction"], "always");
        assert_eq!(m1_cfg["auth"]["type"], "managed_key");
        assert_eq!(m1_cfg["auth"]["key_id"], "desktop-key-1");
        assert_eq!(m1_cfg["terminal"]["scrollback"], 5000);

        let tm_cfg: Value = final_vals[&test_field("telnet", "t_mobile", "configuration")]
            .decode()
            .unwrap();
        assert_eq!(tm_cfg["host"], "192.0.2.40");
        assert_eq!(tm_cfg["port"], 23);

        let b1_cfg: Value = final_vals[&test_field("ble", "b1", "configuration")]
            .decode()
            .unwrap();
        assert_eq!(b1_cfg["device_mac"], "c0:aa:bb:cc:dd:ee");
        assert_eq!(b1_cfg["adapter_mac"], "aa:bb:cc:dd:ee:ff");
        assert_eq!(
            b1_cfg["service_uuid"],
            "6e400001-b5a3-f393-e0a9-e50e24dcca9e"
        );
        assert_eq!(b1_cfg["terminal"]["encoding"], "gbk");
        assert_eq!(b1_cfg["terminal"]["backspaceSequence"], "delete");
        assert_eq!(b1_cfg["terminal"]["deleteSequence"], "csi3Tilde");
        assert!(b1_cfg["terminal"].get("backspace_sequence").is_none());
        assert!(b1_cfg["terminal"].get("delete_sequence").is_none());
        assert_eq!(b1_cfg["terminal"]["semanticScheme"], "ansi");
        assert_eq!(b1_cfg["terminal"]["sessionLogPolicy"], "disabled");
        assert_eq!(b1_cfg["input_line_ending"], "lf");
        assert_eq!(b1_cfg["output_line_ending"], "crlf");
        assert_eq!(b1_cfg["send_mode"], "text");
        assert_eq!(b1_cfg["display_mode"], "text");
        assert_eq!(b1_cfg["connect_on_open"], true);
        assert_eq!(b1_cfg["local_echo"], false);
        assert!(b1_cfg.get("mtu").is_none());
        assert_eq!(b1_cfg["write_without_response"], true);
        assert_eq!(
            final_vals[&test_field("ble", "b1", "notes")]
                .decode::<String>()
                .unwrap(),
            "Desk drawer"
        );

        let bm_cfg: Value = final_vals[&test_field("ble", "b_mobile", "configuration")]
            .decode()
            .unwrap();
        assert!(bm_cfg.get("device_mac").is_none());
        assert_eq!(
            bm_cfg["platform_identifier"],
            "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
        );
        assert_eq!(bm_cfg["device_name"], "Mobile Sensor");
        assert_eq!(bm_cfg["terminal"]["encoding"], "big5");
        assert_eq!(bm_cfg["terminal"]["backspaceSequence"], "controlH");
        assert_eq!(bm_cfg["terminal"]["deleteSequence"], "controlH");
        assert_eq!(bm_cfg["local_echo"], true);
        assert_eq!(bm_cfg["mtu"], 247);
        assert_eq!(bm_cfg["write_without_response"], false);

        drop(store3);
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn ble_snapshot_serialization_matches_desktop_v3_fields() {
        let mut desktop = ble_config_fixture();
        desktop.as_object_mut().unwrap().remove("terminal");
        let mut inherited = local_ble("c0:aa:bb:cc:dd:ee", "Bridge");
        assert_eq!(ble_config(Some(&desktop), &inherited, "").unwrap(), desktop);
        inherited.mtu = Some(185);
        let edited = ble_config(Some(&desktop), &inherited, "").unwrap();
        assert_eq!(edited["mtu"], 185);
        assert!(edited.get("terminal").is_none());
        desktop["terminal"] = json!({"semanticScheme": "ansi", "encoding": "utf-8"});
        inherited.delete_sequence = "controlH".into();
        let edited = ble_config(Some(&desktop), &inherited, "").unwrap();
        assert_eq!(
            edited["terminal"],
            json!({"semanticScheme": "ansi", "encoding": "utf-8", "deleteSequence": "controlH"})
        );

        desktop["terminal"] = json!({
            "encoding": "shift_jis",
            "backspaceSequence": "controlH",
            "deleteSequence": "delete",
            "semanticScheme": "ansi",
            "highlightRuleSet": "network-devices",
            "sessionLogPolicy": "automatic"
        });
        let view = ble_view(&desktop).unwrap();
        assert_eq!(view.encoding, "shift_jis");
        assert_eq!(view.backspace_sequence, "controlH");
        assert_eq!(view.delete_sequence, "delete");

        let mut local = local_ble("c0:aa:bb:cc:dd:ee", "Bridge");
        local.encoding = "sjis".into();
        local.backspace_sequence = "controlH".into();
        local.delete_sequence = "delete".into();
        let out = ble_config(Some(&desktop), &local, "").unwrap();
        assert_eq!(out["terminal"]["encoding"], "shift_jis");
        assert_eq!(out["terminal"]["backspaceSequence"], "controlH");
        assert_eq!(out["terminal"]["deleteSequence"], "delete");
        assert_eq!(out["terminal"]["semanticScheme"], "ansi");
        assert_eq!(out["terminal"]["highlightRuleSet"], "network-devices");
        assert_eq!(out["terminal"]["sessionLogPolicy"], "automatic");
        assert!(out["terminal"].get("backspace_sequence").is_none());
        assert!(out["terminal"].get("delete_sequence").is_none());

        local.encoding = "shift-jis".into();
        let fresh = ble_config(None, &local, "2026-01-01T00:00:00Z").unwrap();
        assert_eq!(fresh["terminal"]["encoding"], "shift_jis");
        assert_eq!(fresh["terminal"]["backspaceSequence"], "controlH");
        assert_eq!(fresh["terminal"]["deleteSequence"], "delete");
    }

    #[test]
    fn unsupported_ble_configs_are_skipped_without_deleting_cloud_records() {
        let dir = std::env::temp_dir().join(format!("oxide-ble-skip-{}", Uuid::new_v4()));
        fs::create_dir_all(&dir).unwrap();
        let key = [13u8; 32];
        let pw = b"test-password".to_vec();
        let desktop_actor = Uuid::from_u128(30);
        let mut desktop = SyncReplica::new(desktop_actor);
        let scope = BTreeSet::from([
            SyncResource {
                kind: "ble".into(),
                id: "b_name".into(),
            },
            SyncResource {
                kind: "ble".into(),
                id: "b_mode".into(),
            },
        ]);
        let mut initial = SyncValues::new();
        test_set(&mut initial, "ble", "b_name", "$present", json!(true));
        test_set(&mut initial, "ble", "b_name", "name", json!("Name only"));
        test_set(
            &mut initial,
            "ble",
            "b_name",
            "configuration",
            json!({
                "id": "b_name",
                "device_name": "Desk Sensor",
                "service_uuid": "6e400001-b5a3-f393-e0a9-e50e24dcca9e",
                "terminal": {
                    "encoding": "utf-8",
                    "backspaceSequence": "delete",
                    "deleteSequence": "csi3Tilde"
                },
                "input_line_ending": "none",
                "output_line_ending": "none",
                "local_echo": false,
                "write_without_response": true
            }),
        );
        test_set(&mut initial, "ble", "b_mode", "$present", json!(true));
        test_set(&mut initial, "ble", "b_mode", "name", json!("Hex sensor"));
        test_set(
            &mut initial,
            "ble",
            "b_mode",
            "configuration",
            json!({
                "id": "b_mode",
                "device_mac": "d0:aa:bb:cc:dd:ee",
                "service_uuid": "6e400001-b5a3-f393-e0a9-e50e24dcca9e",
                "terminal": {
                    "encoding": "utf-8",
                    "backspaceSequence": "delete",
                    "deleteSequence": "csi3Tilde"
                },
                "send_mode": "hex",
                "display_mode": "mixed"
            }),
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
                vec![],
                vec![],
                vec![],
                "2026-12-01T00:00:00Z",
                1000,
            )
            .unwrap();
        let preview = session.preview().unwrap();
        assert_eq!(preview["bles"]["excluded"], json!(["b_mode", "b_name"]));
        assert!(preview["bles"]["merged"].as_object().unwrap().is_empty());
        assert_eq!(preview["bles"]["deleted"], json!([]));
        let skipped = preview["skipped"].as_array().unwrap();
        assert!(skipped.iter().any(|item| {
            item["kind"] == "ble" && item["id"] == "b_name" && item["reason"] == "ble_device"
        }));
        assert!(skipped.iter().any(|item| {
            item["kind"] == "ble" && item["id"] == "b_mode" && item["reason"] == "unsupported_mode"
        }));
        let txn1 = Uuid::new_v4();
        session
            .commit(
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                1000,
                txn1,
            )
            .unwrap();
        assert!(session.store.pending().is_none());
        drop(session);

        let store = ReplicaStore::open_after_apply(
            &dir.join("phone"),
            key.into(),
            pw.clone().into(),
            Some(txn1),
        )
        .unwrap();
        let mut session = Session::new(store);
        session.merge(&pub_path, &pub_bytes).unwrap();
        session
            .capture(
                vec![],
                vec![],
                vec![],
                vec![],
                vec![],
                vec![],
                "2026-12-01T00:05:00Z",
                2000,
            )
            .unwrap();
        let preview = session.preview().unwrap();
        assert_eq!(preview["bles"]["deleted"], json!([]));
        assert_eq!(preview["bles"]["excluded"], json!(["b_mode", "b_name"]));
        let txn2 = Uuid::new_v4();
        session
            .commit(
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                2000,
                txn2,
            )
            .unwrap();
        assert!(session.store.pending().is_none());
        drop(session);

        let check = SyncReplica::load(desktop.snapshot(), Uuid::from_u128(99)).unwrap();
        let values = check
            .materialize(&SyncValues::new(), &check.resources().unwrap())
            .unwrap();
        assert_eq!(
            values[&test_field("ble", "b_name", "configuration")]
                .decode::<Value>()
                .unwrap()["device_name"],
            "Desk Sensor"
        );
        assert_eq!(
            values[&test_field("ble", "b_mode", "configuration")]
                .decode::<Value>()
                .unwrap()["send_mode"],
            "hex"
        );
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn ble_platform_skip_preserves_previous_applied_baseline() {
        let dir = std::env::temp_dir().join(format!("oxide-ble-platform-{}", Uuid::new_v4()));
        fs::create_dir_all(&dir).unwrap();
        let key = [15u8; 32];
        let pw = b"test-password".to_vec();
        let desktop_actor = Uuid::from_u128(32);
        let mut desktop = SyncReplica::new(desktop_actor);
        let scope = BTreeSet::from([SyncResource {
            kind: "ble".into(),
            id: "b1".into(),
        }]);
        let mut initial = SyncValues::new();
        test_set(&mut initial, "ble", "b1", "$present", json!(true));
        test_set(&mut initial, "ble", "b1", "name", json!("Bridge"));
        test_set(
            &mut initial,
            "ble",
            "b1",
            "configuration",
            ble_config_fixture(),
        );
        desktop
            .capture_local(&SyncValues::new(), &initial, &scope)
            .unwrap();
        let mut pub_reader =
            Reader::restore(pw.clone().into(), desktop_actor, desktop.snapshot()).unwrap();
        let (pub1_path, pub1_bytes) = pub_reader.publication(1, 1000).unwrap();

        let store = ReplicaStore::open(&dir.join("phone"), key.into(), pw.clone().into()).unwrap();
        let mut session = Session::new(store);
        session.merge(&pub1_path, &pub1_bytes).unwrap();
        session
            .capture(
                vec![],
                vec![],
                vec![],
                vec![],
                vec![],
                vec![],
                "2026-12-01T00:00:00Z",
                1000,
            )
            .unwrap();
        let txn1 = Uuid::new_v4();
        session
            .commit(
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::from(["b1".into()]),
                BTreeSet::new(),
                1000,
                txn1,
            )
            .unwrap();
        assert!(session.store.pending().is_none());
        drop(session);

        let mut desktop2 = SyncReplica::load(desktop.snapshot(), desktop_actor).unwrap();
        let mut next_desktop = initial.clone();
        let mut remote_config = ble_config_fixture();
        remote_config.as_object_mut().unwrap().remove("device_mac");
        remote_config["platform_identifier"] = json!("22222222-3333-4444-5555-666666666666");
        test_set(
            &mut next_desktop,
            "ble",
            "b1",
            "configuration",
            remote_config,
        );
        desktop2
            .capture_local(&initial, &next_desktop, &scope)
            .unwrap();
        let mut pub_reader2 =
            Reader::restore(pw.clone().into(), desktop_actor, desktop2.snapshot()).unwrap();
        let (pub2_path, pub2_bytes) = pub_reader2.publication(2, 2000).unwrap();

        let store = ReplicaStore::open_after_apply(
            &dir.join("phone"),
            key.into(),
            pw.clone().into(),
            Some(txn1),
        )
        .unwrap();
        let mut session = Session::new(store);
        session.merge(&pub2_path, &pub2_bytes).unwrap();
        session
            .capture(
                vec![],
                vec![],
                vec![],
                vec![],
                vec![],
                vec![local_ble("c0:aa:bb:cc:dd:ee", "Bridge")],
                "2026-12-01T00:05:00Z",
                2000,
            )
            .unwrap();
        let preview = session.preview().unwrap();
        assert_eq!(preview["bles"]["outgoing"], json!([]));
        let merged = &preview["bles"]["merged"]["b1"]["configuration"];
        assert_eq!(
            merged["platform_identifier"],
            "22222222-3333-4444-5555-666666666666"
        );
        assert!(merged["device_mac"].is_null());

        let txn2 = Uuid::new_v4();
        session
            .commit(
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::from(["b1".into()]),
                2000,
                txn2,
            )
            .unwrap();
        assert!(session.store.pending().is_none());
        let preserved: Value = session.store.effective()[&test_field("ble", "b1", "configuration")]
            .decode()
            .unwrap();
        assert_eq!(preserved["device_mac"], "c0:aa:bb:cc:dd:ee");
        assert_eq!(
            preserved["platform_identifier"],
            "11111111-2222-3333-4444-555555555555"
        );
        drop(session);

        let store = ReplicaStore::open_after_apply(
            &dir.join("phone"),
            key.into(),
            pw.clone().into(),
            Some(txn2),
        )
        .unwrap();
        let mut session = Session::new(store);
        session.merge(&pub2_path, &pub2_bytes).unwrap();
        session
            .capture(
                vec![],
                vec![],
                vec![],
                vec![],
                vec![],
                vec![local_ble("c0:aa:bb:cc:dd:ee", "Bridge")],
                "2026-12-01T00:10:00Z",
                3000,
            )
            .unwrap();
        let preview = session.preview().unwrap();
        assert_eq!(preview["bles"]["outgoing"], json!([]));
        assert_eq!(preview["bles"]["deleted"], json!([]));
        drop(session);
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn ble_conflict_resolution_keeps_the_selected_identity_pair() {
        let dir = std::env::temp_dir().join(format!("oxide-ble-conflict-{}", Uuid::new_v4()));
        fs::create_dir_all(&dir).unwrap();
        let key = [14u8; 32];
        let pw = b"test-password".to_vec();
        let desktop_actor = Uuid::from_u128(31);
        let mut desktop = SyncReplica::new(desktop_actor);
        let scope = BTreeSet::from([SyncResource {
            kind: "ble".into(),
            id: "b1".into(),
        }]);
        let mut initial = SyncValues::new();
        test_set(&mut initial, "ble", "b1", "$present", json!(true));
        test_set(&mut initial, "ble", "b1", "name", json!("Bridge"));
        test_set(
            &mut initial,
            "ble",
            "b1",
            "configuration",
            json!({
                "id": "b1",
                "device_mac": "c0:aa:bb:cc:dd:ee",
                "device_name": "Bridge",
                "platform_identifier": "11111111-2222-3333-4444-555555555555",
                "service_uuid": "6e400001-b5a3-f393-e0a9-e50e24dcca9e",
                "terminal": {
                    "encoding": "utf-8",
                    "backspaceSequence": "delete",
                    "deleteSequence": "csi3Tilde"
                },
                "input_line_ending": "none",
                "output_line_ending": "none",
                "local_echo": false,
                "write_without_response": true
            }),
        );
        desktop
            .capture_local(&SyncValues::new(), &initial, &scope)
            .unwrap();
        let mut pub_reader =
            Reader::restore(pw.clone().into(), desktop_actor, desktop.snapshot()).unwrap();
        let (pub1_path, pub1_bytes) = pub_reader.publication(1, 1000).unwrap();

        let store = ReplicaStore::open(&dir.join("phone"), key.into(), pw.clone().into()).unwrap();
        let mut session = Session::new(store);
        session.merge(&pub1_path, &pub1_bytes).unwrap();
        session
            .capture(
                vec![],
                vec![],
                vec![],
                vec![],
                vec![],
                vec![],
                "2026-12-01T00:00:00Z",
                1000,
            )
            .unwrap();
        let txn1 = Uuid::new_v4();
        session
            .commit(
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::from(["b1".into()]),
                BTreeSet::new(),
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
            "ble",
            "b1",
            "configuration",
            json!({
                "id": "b1",
                "device_mac": "d0:aa:bb:cc:dd:ee",
                "device_name": "Bridge",
                "platform_identifier": "22222222-3333-4444-5555-666666666666",
                "service_uuid": "6e400001-b5a3-f393-e0a9-e50e24dcca9e",
                "terminal": {
                    "encoding": "utf-8",
                    "backspaceSequence": "controlH"
                },
                "input_line_ending": "none",
                "output_line_ending": "none",
                "local_echo": false,
                "write_without_response": true
            }),
        );
        desktop2
            .capture_local(&initial, &next_desktop, &scope)
            .unwrap();
        let mut pub_reader2 =
            Reader::restore(pw.clone().into(), desktop_actor, desktop2.snapshot()).unwrap();
        let (pub2_path, pub2_bytes) = pub_reader2.publication(2, 2000).unwrap();

        let store = ReplicaStore::open_after_apply(
            &dir.join("phone"),
            key.into(),
            pw.clone().into(),
            Some(txn1),
        )
        .unwrap();
        let mut session = Session::new(store);
        session.merge(&pub2_path, &pub2_bytes).unwrap();
        let mut edited = local_ble("c0:aa:bb:cc:dd:ee", "Bridge");
        edited.encoding = "gbk".into();
        session
            .capture(
                vec![],
                vec![],
                vec![],
                vec![],
                vec![],
                vec![edited],
                "2026-12-01T00:05:00Z",
                2000,
            )
            .unwrap();
        let preview = session.preview().unwrap();
        let conflicts = preview["conflicts"].as_array().unwrap();
        assert_eq!(conflicts.len(), 1);
        let conflict = &conflicts[0];
        assert_eq!(conflict["kind"], "ble");
        assert_eq!(conflict["field"], "configuration");
        let phone_candidate = conflict["candidates"]
            .as_array()
            .unwrap()
            .iter()
            .find(|candidate| candidate["phone"] == true)
            .unwrap();
        let token = conflict["token"].as_str().unwrap().to_string();
        let operation = phone_candidate["operation"].as_str().unwrap().to_string();
        session.resolve(&token, &operation).unwrap();
        let txn2 = Uuid::new_v4();
        session
            .commit(
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::new(),
                BTreeSet::from(["b1".into()]),
                BTreeSet::new(),
                2000,
                txn2,
            )
            .unwrap();
        drop(session);

        let store = ReplicaStore::open_after_apply(
            &dir.join("phone"),
            key.into(),
            pw.clone().into(),
            Some(txn2),
        )
        .unwrap();
        let (upload_path, upload_bytes) = store.pending().unwrap();
        let mut verifier = Reader::for_device(pw.into(), Uuid::from_u128(99));
        let snap = verifier.decode_snapshot(upload_path, upload_bytes).unwrap();
        let check = SyncReplica::load(snap, Uuid::from_u128(99)).unwrap();
        let values = check
            .materialize(&SyncValues::new(), &check.resources().unwrap())
            .unwrap();
        let config: Value = values[&test_field("ble", "b1", "configuration")]
            .decode()
            .unwrap();
        assert_eq!(config["device_mac"], "c0:aa:bb:cc:dd:ee");
        assert_eq!(
            config["platform_identifier"],
            "11111111-2222-3333-4444-555555555555"
        );
        assert_eq!(config["terminal"]["encoding"], "gbk");
        assert_eq!(config["terminal"]["backspaceSequence"], "controlH");
        assert!(config["terminal"].get("deleteSequence").is_none());
        fs::remove_dir_all(dir).unwrap();
    }
}
