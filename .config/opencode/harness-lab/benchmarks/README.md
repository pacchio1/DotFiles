# Benchmark versions

| Version | File | Status |
| --- | --- | --- |
| v2 | `tasks.v2.yaml` | frozen, single-agent benchmark, hash `13a7f74b…` |
| v3 | `../tasks.yaml` | multi-agent, layered over the v2 catalog, pending audit |

Rules:

- `tasks.v2.yaml` is immutable. It is the exact byte copy of the v2 benchmark at
  initialization (verified with `cmp`).
- v3 does not duplicate or edit the catalog: it assigns existing v2 task IDs to
  the Build and Dogma suites and adds new Dogma/workflow tasks.
- `v2.lock` records the hashes of the v2 catalog and checks.
- Any change to v3 requires a version bump, a `BENCHMARK-CHANGELOG.md` entry,
  new hashes and `harness-auditor` approval.
- Results are valid only against the benchmark version recorded in their
  manifest. Never compare scores across versions.
