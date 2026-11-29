use oxide_mobile_sync::{FieldValue, ReplicaStore, SyncField, SyncResource, SyncValues};
use std::fs;
use uuid::Uuid;

#[test]
fn restart_keeps_baseline_and_exact_unacknowledged_upload() {
    let dir = std::env::temp_dir().join(Uuid::new_v4().to_string());
    let open = |key| {
        ReplicaStore::open(
            &dir,
            [key; 32].into(),
            b"synthetic sync fixture password".to_vec().into(),
        )
    };
    let mut store = open(12).unwrap();
    assert!(open(12).is_err());
    let r = store.edit().unwrap();
    r.add(
        include_str!("../../../test/fixtures/cloud_sync/left.path"),
        include_bytes!("../../../test/fixtures/cloud_sync/left.oxide"),
    )
    .unwrap();
    let resource = SyncResource {
        kind: "connection".into(),
        id: "ssh-test".into(),
    };
    let field = SyncField {
        resource: resource.clone(),
        group: "name".into(),
    };
    let scope = [resource].into();
    let base = r
        .replica_mut()
        .materialize(&SyncValues::new(), &scope)
        .unwrap();
    let mut current = base.clone();
    current.insert(
        field.clone(),
        FieldValue::encode(&"Offline rename").unwrap(),
    );
    r.replica_mut()
        .capture_local(&base, &current, &scope)
        .unwrap();
    store.checkpoint(current, Some(250)).unwrap();
    let (path, bytes) = store.pending().unwrap();
    let (path, bytes) = (path.to_owned(), bytes.to_vec());
    assert!(path.contains("/1-"));
    assert!(store.edit().is_err());
    drop(store);
    assert!(open(13).is_err());
    let mut reopened = open(12).unwrap();
    assert_eq!(reopened.pending(), Some((path.as_str(), bytes.as_slice())));
    assert_eq!(
        reopened.effective()[&field].decode::<String>().unwrap(),
        "Offline rename"
    );
    assert!(reopened.acknowledge("wrong publication").is_err());
    reopened.acknowledge(&path).unwrap();
    drop(reopened);
    let mut acknowledged = open(12).unwrap();
    assert_eq!(acknowledged.pending(), None);
    let baseline = acknowledged.effective().clone();
    let local = acknowledged
        .edit()
        .unwrap()
        .replica_mut()
        .materialize(&SyncValues::new(), &scope)
        .unwrap();
    assert_eq!(local, baseline);
    acknowledged.checkpoint(local, Some(500)).unwrap();
    let next = acknowledged.pending().unwrap().0;
    assert_eq!(next.split('/').nth(1), path.split('/').nth(1));
    assert!(next.contains("/2-"));
    drop(acknowledged);
    fs::remove_dir_all(dir).unwrap();
}
