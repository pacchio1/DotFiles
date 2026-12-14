# Subject registrations

Resolved configurations captured from `opencode debug agents` on OpenCode 2.5.1,
plus the resolved global configuration sources.

| File | Content |
| --- | --- |
| `build/resolved.json` | Build agent definition: id, mode, permissions, request, model inheritance |
| `agentic-coding-dogma/resolved.json` | Dogma definition plus its exact system prompt hash |
| `global-config.json` | Resolved config sources, provider ids, MCP server names and SHA-256 of global config files |

Rules:

- Recapture before every official baseline and compare: any drift invalidates the run.
- Recompute with the same commands and store the hash in the run manifest.
- Provider endpoints, headers, credentials and auth material are deliberately excluded.
- Build's built-in system prompt is **not accessible**: `opencode debug agents`
  returns it empty. It is registered as `accessible: false` and never invented.
- For Dogma, `system_prompt.sha256` is over the exact string (no trailing
  newline). Hashing with `jq -r` would add a newline and produce a different
  value: always use `jq -j`.
- These files contain absolute paths and belong to runtime registration, not to
  the transferable knowledge base.
