# Config Overview Report

Generated at 2026-09-11 22:27:02 UTC

> This report lists paths and metadata only — no file contents. Linked files may contain secrets.

## Contents

- [Alpha Tool](#alpha-tool)
- [Beta Tool](#beta-tool)
- [Cursor Agent](#cursor-agent)
- [Kiro](#kiro)
- [Other](#other)

## Alpha Tool

⚠ **Secrets**: The following files may contain sensitive values:

- .config/alpha.json
- proj1/AGENTS.md
- proj2/AGENTS.md

- **config** [.config/alpha.json](file://<HOME>/.config/alpha.json) — JSON, user ⚠ secrets
- **rules** [proj1/AGENTS.md](file://<HOME>/proj1/AGENTS.md) — Markdown, project ⚠ secrets
- **rules** [proj2/AGENTS.md](file://<HOME>/proj2/AGENTS.md) — Markdown, project ⚠ secrets

## Beta Tool

⚠ **Secrets**: The following files may contain sensitive values:

- auth.json
- token.json

- **config** [auth.json](file://<HOME>/auth.json) — JSON, user ⚠ secrets
- **config** token.json — JSON, user ⚠ secrets ⚠ missing
- **rules** [proj1/rules.md](file://<HOME>/proj1/rules.md) — Markdown, project
- **rules** proj2/rules.md — Markdown, project ⚠ missing

## Cursor Agent

⚠ **Secrets**: The following files may contain sensitive values:

- .cursor/permissions.json
- proj1/.cursor/rules/foo.mdc

- **permissions** .cursor/permissions.json — JSONC, user ⚠ secrets ⚠ missing
- **rules** [proj1/.cursor/rules/foo.mdc](file://<HOME>/proj1/.cursor/rules/foo.mdc) — Markdown, project ⚠ secrets

## Kiro

- **permissions** [.kiro/settings/permissions.yaml](file://<HOME>/.kiro/settings/permissions.yaml) — YAML, user

## Other

- **rules** [<OUTSIDE>/shared-notes.md](file://<OUTSIDE>/shared-notes.md) — Markdown, manual
- **rules** [~/notes\) done.md](file://<HOME>/notes%29%20done.md) — plain, manual
- **rules** [~/weird\] \( path.md](file://<HOME>/weird%5D%20%28%20path.md) — Markdown, manual
