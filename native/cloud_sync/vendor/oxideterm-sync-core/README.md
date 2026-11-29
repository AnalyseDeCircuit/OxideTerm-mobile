# OxideTerm sync core (mobile copy)

Adapted from `crates/oxideterm-cloud-sync/src/sync_v3/{model,replica,publication}.rs` in [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm/tree/c5346c1c98fb02a44a9127f8ec45404212d350a3/crates/oxideterm-cloud-sync/src/sync_v3). Copyright (C) 2026 AnalyseDeCircuit.

Mobile preserves resource kinds as wire strings so that editing an SSH connection does not drop other kinds. The replica owns field history, conflicts and tombstones. Platform credentials, storage, and the encrypted container are outside this crate. The mobile build uses only this checkout.
