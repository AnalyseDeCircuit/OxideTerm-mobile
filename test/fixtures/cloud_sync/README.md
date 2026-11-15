# Desktop v3 interoperability fixture

These are synthetic publications emitted by the desktop project's
`SyncReplica::capture_local` and `PublishedReplica::encode` (desktop commit
`49c5f4ebf`, snapshot schema 3). The test password is
`synthetic sync fixture password`. No production settings or credentials were
used. The two writers share a baseline, independently edit the SSH target's
name and configuration, and conflict on a second record. The left writer
also deletes a record. The shared baseline contains a Mosh record and an SSH
record whose custom proxy is unsupported on mobile.
