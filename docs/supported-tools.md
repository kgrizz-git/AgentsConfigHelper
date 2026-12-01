# Supported Tools

Last reviewed: 2026-09-15

Config format reference for each supported AI agent and IDE. Used by AgentsConfigHelper
to auto-detect, parse, visualize, and edit settings across tools.

## Contents

- [Quick comparison](#quick-comparison) · [Catalog evidence](#catalog-evidence)
- [Claude Code](#claude-code) · [Codex](#codex) · [Opencode](#opencode) · [Paseo](#paseo)
- [Cursor Agent and Cursor IDE](#cursor-agent-and-cursor-ide) · [Kiro](#kiro) · [Devin](#devin)
- [Antigravity IDE](#antigravity-ide) · [Antigravity App](#antigravity-app) · [Antigravity CLI](#antigravity-cli)
- [GitHub Copilot](#github-copilot) · [Kilo](#kilo) · [Cline](#cline) · [LM Studio](#lm-studio)
- [AGENTS.md (shared)](#agentsmd-shared) · [Agy-ACP](#agy-acp)
- [Format summary](#config-format-summary) · [Permissions taxonomy](#permissions-model-taxonomy) · [Detection and registry](#detection-and-registry)

## Quick comparison

| Tool | Config format | User config | Project config | Rules file | Permissions model |
| --- | --- | --- | --- | --- | --- |
| Claude Code | JSON | `~/.claude/settings.json` | `.claude/settings.json` | `CLAUDE.md` | allow/ask/deny arrays |
| Codex | TOML | `~/.codex/config.toml` | `.codex/config.toml` | `~/.codex/AGENTS.md` (+ shared) | sandbox + permission profiles |
| Opencode | JSONC | `~/.config/opencode/opencode.json` | `.opencode/opencode.json` | `~/.config/opencode/AGENTS.md` (+ shared) | per-tool allow/ask/deny |
| Paseo | JSON | `~/.paseo/config.json` | `paseo.json` | skills | delegated to provider |
| Cursor Agent | JSON | `~/.cursor/permissions.json` | `.cursor/permissions.json` | `.cursor/rules/*.mdc` + `.cursorrules` + `CLAUDE.md` (+ shared) | allowlist + classifier (read-only card) |
| Cursor IDE | JSONC | `~/.config/Cursor/User/settings.json` (or OS equiv) | `.cursor/settings.json` | — | — |
| Kiro | YAML | `~/.kiro/settings/permissions.yaml` | — | `.kiro/steering/*.md` (+ shared) | capability-based |
| Devin | JSONC | `~/.config/devin/config.json` | `.devin/config.json` | `~/.config/devin/AGENTS.md` (+ shared) | scope-based allow/deny |
| Antigravity CLI | JSON | `~/.gemini/antigravity-cli/settings.json` | — | `~/.gemini/GEMINI.md` + `.agents/rules/*.md` + `GEMINI.md` | action(target) + presets |
| Antigravity IDE | JSON | `~/.gemini/antigravity-ide/settings.json` | — | — | — |
| Antigravity App | JSON | `~/.gemini/antigravity-app/settings.json` | — | — | — |
| Agy-ACP | JSON | `~/.openab/agy-acp/sessions.json` | — (host ACP config, e.g. Zed `agent_servers`, is not managed by this app) | via agy hooks | ACP permission bridge |
| Kilo | JSONC | `~/.config/kilo/kilo.jsonc` | `kilo.jsonc` / `.kilo/kilo.jsonc` | `~/.config/kilo/AGENTS.md`, agents `*.md` (+ shared) | allow/deny strings |
| Cline | JSON + Markdown | `~/.cline/data/settings/*.json` | — | `.clinerules/` / `.clinerules`, `.cline/rules/*.md` (+ shared) | global settings |
| GitHub Copilot | JSONC + Markdown | `~/.copilot/settings.json` (+ managed `config.json`) | `.github/copilot/settings.json` (+ local) | `.github/copilot-instructions.md` (+ shared) | instructions only (no permission model) |
| LM Studio | JSON + YAML | `~/.lmstudio/settings.json` | — | hub `model.yaml` / presets | local LLM runner |
| AGENTS.md (shared) | Markdown | `~/.agents/AGENTS.md` | `AGENTS.md` | Cross-tool agents.md convention | instructions only |

## Catalog evidence

Catalog reviewed through: 2026-08-25

The catalog-wide baseline is 2026-08-25; a row re-checked after the baseline carries
its own newer date in the "Reviewed" column (Cursor Agent, 2026-09-07; Opencode, 2026-09-08).

> **Status:** All 17 registered tools have a recorded evidence/status row in the table below,
> substantively reviewed against current vendor sources as of the catalog-wide baseline
> (2026-08-25). A row re-checked after the baseline carries its own newer date in the
> "Reviewed" column (Cursor Agent, 2026-09-07; Opencode, 2026-09-08).

| Tool | Discovery coverage | Primary evidence | Schema evidence | Fixture/reference | Reviewed |
| --- | --- | --- | --- | --- | --- |
| Claude Code | JSON structured config (user/project); Markdown instruction docs (user `CLAUDE.md`, project `CLAUDE.md`/`.claude/CLAUDE.md`) | [Settings](https://code.claude.com/docs/en/settings) · [Permissions](https://code.claude.com/docs/en/permissions) · [CLAUDE.md](https://code.claude.com/docs/en/claude-md) (code.claude.com) | verified example | `test/fixtures/staging_home/.claude/settings.json` · `test/fixtures/staging_home/workspace/.claude/settings.json` | 2026-08-25 |
| Codex | TOML structured config (user/project); Markdown instruction docs (user `AGENTS.md`); text rules (user/project `.codex/rules/*.rules`) | [Config basic](https://developers.openai.com/codex/config-basic) · [Permissions](https://developers.openai.com/codex/permissions) (developers.openai.com) | verified structured-config example (fixture exercises TOML config shape; permission-profile semantics are sourced from the primary permissions doc; read-only card) | `test/fixtures/staging_home/.codex/config.toml` · `test/fixtures/staging_home/workspace/.codex/config.toml` | 2026-09-10 |
| Opencode | JSONC structured config (user/project); Markdown instruction docs | [Config](https://opencode.ai/docs/config/) · [Permissions](https://opencode.ai/docs/permissions/) · [Schema](https://opencode.ai/config.json) (opencode.ai) | verified example (fixture exercises `model` + `permission` object shape; read-only card) | `test/fixtures/staging_home/.config/opencode/opencode.json` | 2026-09-08 |
| Paseo | JSON structured config (user `.paseo/config.json`, project `paseo.json`) | [Config schema](https://paseo.sh/schemas/paseo.config.v1.json) (paseo.sh) · [Docs](https://paseo.sh/docs) | primary docs only (full JSON Schema draft-07 is published — top-level keys `version`, `daemon`, `app`, `worktrees`, `providers`, `agents`, `features`, `log`; no token-free fixture exercising the structured config exists in-repo) | none | 2026-08-25 |
| Cursor Agent | JSON structured config (user/project); text/Markdown instruction docs | [Permissions](https://cursor.com/docs/reference/permissions) · [Rules](https://cursor.com/docs/rules) (cursor.com) · CLI permission tokens ([config](https://cursor.com/docs/cli/reference/configuration) · [permissions](https://cursor.com/docs/cli/reference/permissions); `cli-config.json` is documented by Cursor but is **not** a registered discovery target of this app) | verified structured-config example (fixture exercises `mcpAllowlist`/`terminalAllowlist`/`autoRun`; read-only card) | `test/fixtures/cursor_home/.cursor/permissions.json` · `test/fixtures/cursor_home/workspace/.cursor/permissions.json` · `test/fixtures/edge_cases/cursor_permissions_*.json*` | 2026-09-07 |
| Cursor IDE | JSON structured config (user/project) | [Cursor docs](https://cursor.com/docs) (cursor.com) | paths recorded; schema needs verification (IDE `settings.json` is the inherited VS Code format; Cursor does not publish a dedicated settings-schema reference) | none | 2026-08-25 |
| Kiro | YAML structured config (user); Markdown instruction docs (project steering) | [Configuration scopes](https://kiro.dev/docs/configuration/) · [Permissions](https://kiro.dev/docs/permissions/) · [Policy presets](https://kiro.dev/docs/permissions/#policy-presets) · [Custom agents](https://kiro.dev/docs/custom-agents/) · [Steering](https://kiro.dev/docs/steering/) (kiro.dev) | verified example (`permissions.yaml` `rules:` array of `{capability, match, effect, exclude}` with the documented capabilities and meta-capabilities, `deny`/`ask`/`allow`/`evaluate` tool-action effects, and sandbox-network host `allow`/`deny`; read-only card displays stored rules only; top-level `policies` remains unclassified and is not expanded) | `test/fixtures/staging_home/.kiro/settings/permissions.yaml` · `test/fixtures/edge_cases/kiro_permissions_*.yaml` | 2026-11-26 |
| Devin | JSON-with-comments structured config (user/project); Markdown instruction docs (project rules, user AGENTS.md) | [Configuration file](https://docs.devin.ai/cli/reference/configuration/config-file) · [Permissions](https://docs.devin.ai/cli/reference/permissions) · [Rules & AGENTS.md](https://docs.devin.ai/cli/extensibility/rules) (docs.devin.ai) | primary docs only (`config.json` schema documented — `agent`, `permissions` `allow/deny/ask` arrays, `sandbox`, `read_config_from`, `keymap`, `proxy`; permission syntax `Read/Write/Exec/Fetch(pattern)` plus tool-based and `mcp__*` matchers, deny-wins precedence; no fixture exercising the structured config) | none | 2026-08-25 |
| Antigravity CLI | JSON structured config (user `settings.json`); Markdown instruction docs (user `GEMINI.md`, project `GEMINI.md`); Markdown rules (project `.agents/rules/*.md`) | [Using AGY CLI](https://antigravity.google/docs/cli/using) · [Permissions](https://antigravity.google/docs/cli/permissions) · [Settings, Rendering & Keybindings](https://antigravity.google/docs/cli/settings) · [CLI Reference](https://antigravity.google/docs/cli/reference) · [Rules/workflows](https://antigravity.google/docs/rules-workflows) (antigravity.google) | primary docs only (`settings.json` schema documented in the CLI reference — top-level keys `colorScheme`, `altScreenMode`, `toolPermission`, `artifactReviewPolicy`, `notifications`, `showTips`, `showFeedbackSurvey`, `editor`, `editorMode`, `vimInsertFirst`, `allowNonWorkspaceAccess`, `enableTerminalSandbox`, `useG1Credits`, `enableTelemetry`, `verbosity`, `runningLightSpeed`; plus `permissions.{allow,deny,ask}` arrays of `action(target)` strings — `read_file`, `write_file`, `read_url`, `execute_url`, `command`, `unsandboxed`, `mcp` — with deny>ask>allow precedence and write-implies-read; `keybindings.json` maps TUI command actions to key arrays. No token-free fixture exercising the structured config exists) | none | 2026-08-25 |
| Antigravity IDE | JSON structured config (user) — **path not vendor-documented** | [IDE overview](https://antigravity.google/docs/ide/overview) · [IDE settings](https://antigravity.google/docs/ide/settings) · [IDE extensions](https://antigravity.google/docs/ide/extensions/) (antigravity.google) | paths recorded; schema needs verification (Antigravity IDE is a host-editor extension — VS Code, Visual Studio, JetBrains, Zed — and its settings live in the host editor's settings; Antigravity does **not** publish a dedicated `~/.gemini/antigravity-ide/settings.json` path or schema. Follow-up: does the IDE write a dedicated `settings.json` under `~/.gemini/antigravity-ide/`, or do all persisted settings map to the host editor's `settings.json`?) | none | 2026-08-25 |
| Antigravity App | JSON structured config (user) — **path not vendor-documented** | [Settings](https://antigravity.google/docs/settings/) · [Agent Settings](https://antigravity.google/docs/agent-settings/) · [Permissions](https://antigravity.google/docs/permissions/) (antigravity.google) | paths recorded; schema needs verification (Antigravity 2.0 is a standalone desktop app with in-app hierarchical settings — Global/Project/Conversation scopes opened via Cmd+, — not a documented disk file; Antigravity does **not** publish a `~/.gemini/antigravity-app/settings.json` path or JSON schema. Follow-up: does the App write a dedicated `settings.json` under `~/.gemini/antigravity-app/`, or are all settings persisted in the app's internal state?) | none | 2026-08-25 |
| Agy-ACP | JSON structured config (user `~/.openab/agy-acp/sessions.json`) | [README](https://github.com/kgrizz-git/agy-acp) (kgrizz-git/agy-acp, branch `main`) | paths recorded; schema needs verification (the README documents the `sessions.json` path but does not publish its JSON schema; the structure is defined only in the Rust source — `SessionStore` → `StoredSession` `{conversation_id, last_step_idx, model_id}` in `src/types.rs`. Follow-up: should the README publish the `sessions.json` JSON schema, or is the Rust `StoredSession` struct the authoritative schema? The documented README example matches the source struct exactly, but no public JSON-schema document exists.) | none | 2026-08-25 |
| Kilo | JSONC/JSON structured config (user `kilo.jsonc`/`kilo.json`, project `kilo.jsonc`/`kilo.json`/`.kilo/` variants); Markdown instruction docs (user `AGENTS.md` + `agents/*.md`, project `.kilo/agents/*.md`) | [CLI Config Schema](https://kilo.ai/docs/contributing/architecture/config-schema) · [Settings](https://kilo.ai/docs/getting-started/settings) · [Using MCP](https://kilo.ai/docs/automate/mcp/using-in-kilo-code) · [Custom rules](https://kilo.ai/docs/customize/custom-rules) · [Editor schema](https://app.kilo.ai/config.json) (kilo.ai) | primary docs only (`kilo.jsonc` schema is the canonical Effect Schema `Config.Info` in `Kilo-Org/kilocode`, overlaid with Kilo buckets on top of the opencode.ai schema for the editor `$schema` endpoint; documented top-level keys include `model`, `provider`, `mcp`, `permission` (per-tool `allow`/`ask`/`deny`), `instructions`, `agent`, `sandbox` (`enabled`/`network`/`writable_paths`/`allowed_hosts`), `formatter`, `lsp`, `experimental`; no fixture exercising the documented schema — see note below) | none | 2026-09-15 |
| Cline | JSON structured config (user `global-settings.json`, `cline_mcp_settings.json`, `providers.json`); Markdown/text instruction docs (user `.cline/rules/*.md`, `Documents/Cline/Rules/*.{md,txt}` + Linux/WSL fallback; project `.clinerules` file, `.clinerules/*.{md,txt}`, `.cline/rules/*.md`) | [Config](https://docs.cline.bot/getting-started/config) · [Rules](https://docs.cline.bot/customization/cline-rules) · [Adding & Configuring Servers](https://docs.cline.bot/mcp/adding-and-configuring-servers) · [CLI Configuration](https://docs.cline.bot/cli/configuration) (docs.cline.bot) | primary docs only (`cline_mcp_settings.json` uses the `mcpServers` map with STDIO `command`/`args`/`env`/`disabled`/`autoApprove` and remote `type: streamableHttp`/`sse` + `url`/`headers` transports; `global-settings.json` is the source-defined `GlobalSettingsSchema` Zod surface — Cline does not publish a single JSON-schema document, and the full key list is not vendor-documented (a concrete confirmed key is `disabledTools`); `providers.json` is secret-bearing API-key config. No fixture exercising the structured config exists) | none | 2026-08-25 |
| GitHub Copilot | JSONC/JSON structured config (CLI `settings.json` + `config.json` + `mcp-config.json`, repo `settings.json`/`settings.local.json`); Markdown instruction docs (CLI `copilot-instructions.md` + `instructions/**/*.instructions.md`, repo `copilot-instructions.md` + `instructions/**/*.instructions.md`); Markdown agent docs (JetBrains global instructions) | [Configuring Copilot CLI](https://docs.github.com/en/copilot/how-tos/copilot-cli/set-up-copilot-cli/configure-copilot-cli) · [CLI configuration directory](https://docs.github.com/en/copilot/reference/copilot-cli-reference/cli-config-dir-reference) · [Changing settings](https://docs.github.com/en/copilot/how-tos/copilot-cli/customize-copilot/change-settings) · [Custom instructions support](https://docs.github.com/en/copilot/reference/custom-instructions-support) (docs.github.com) | primary docs only (`settings.json` is the user-editable JSONC settings file and its full key table — e.g. `autoUpdate`, `theme`, `askUser`, `allowedUrls`, `footer.*`, `builtInAgents.*`, `hooks`, `permissions.disableBypassPermissionsMode` — is published in the CLI configuration directory reference; the schema is source-defined in `github/copilot-cli` and there is no standalone JSON-schema document; `config.json` is auto-managed application state — auth, plugins, `trustedFolders` — and is not user-editable; repo `.github/copilot/settings.json` + `settings.local.json` are documented with MDM, then user, repo, local, environment, and flags precedence; `permissions-config.json` documents the saved-per-location tool/directory approval schema — `locations.<key>.tool_approvals[].kind` (`commands`/`read`/`write`/`mcp`/`mcp-sampling`/`memory`/`custom-tool`/`extension-management`/`extension-permission-access`) + `allowed_directories` — but is auto-managed, not user-editable. No token-free fixture exercising the structured config exists) | none | 2026-09-14 |
| LM Studio | JSON/YAML structured config (user `settings.json`, hub `model.yaml`/`manifest.json`, presets) | [model.yaml](https://lmstudio.ai/docs/app/modelyaml) · [Presets](https://lmstudio.ai/docs/app/presets) · [Config schema](https://github.com/lmstudio-ai/configs/blob/main/schema.json) (lmstudio.ai · github.com/lmstudio-ai/configs) | paths recorded; schema needs verification (the published `lmstudio-ai/configs` `schema.json` documents the **legacy/pre-0.3 preset** JSON structure — the repository was archived by LM Studio in 2024 and is read-only — top-level `name`, `load_params` (`n_ctx`, `n_gpu_layers`, `rope_freq_base`, `cache_type_k`/`cache_type_v` enums, etc.), `inference_params` (`temp`, `top_k`, `top_p`, `repeat_penalty`, `grammar`, `logit_bias`, etc.) — but LM Studio's documentation places current presets at `~/.lmstudio/config-presets/`, **not** `~/.lmstudio/hub/presets/*.json` as registered; the app-level `~/.lmstudio/settings.json` file exists (confirmed) but LM Studio does **not** publish its JSON schema; `model.yaml` is a well-documented open cross-platform spec via `modelyaml.org` with `model`, `base`, `metadataOverrides`, `config`, `customFields` fields. Follow-up: does the registry's `.lmstudio/hub/presets/*.json` path reflect an older or alternate preset location, or should it be corrected to `~/.lmstudio/config-presets/*.json`? The app `settings.json` schema remains unpublished.) | none | 2026-08-25 |
| AGENTS.md (shared) | Markdown instruction docs (user `~/.agents/AGENTS.md`, project `AGENTS.md`) — cross-tool convention, not owned by any single agent | [agents.md](https://agents.md/) (agentsmd/agents.md, stewarded by the Agentic AI Foundation / Linux Foundation) | not published (AGENTS.md is explicitly an open, schema-free Markdown convention — the standard states "No. AGENTS.md is just standard Markdown. Use any headings you like; the agent simply parses the text you provide." There is no JSON schema, no required fields, and no machine-readable structure beyond prose Markdown. The closest thing to a standard is the agents.md website's guidance on sections to cover: build/test commands, code style, testing instructions, security considerations.) | `test/fixtures/staging_home/.agents/AGENTS.md` · `test/fixtures/staging_home/workspace/AGENTS.md` | 2026-08-25 |

---

## Claude Code

### Claude Code Config paths

| Scope | Path |
| --- | --- |
| User settings | `~/.claude/settings.json` |
| Project shared | `.claude/settings.json` |
| Project local | `.claude/settings.local.json` |
| Managed (enterprise) | `/Library/Application Support/ClaudeCode/managed-settings.json` (macOS), `/etc/claude-code/managed-settings.json` (Linux), `C:\Program Files\ClaudeCode\managed-settings.json` (Windows) |
| Global state | `~/.claude.json` |
| MCP servers | `.mcp.json` |

### Claude Code Config format

JSON with permissions, hooks, env, model settings.

```json
{
  "permissions": {
    "defaultMode": "default",
    "allow": ["Bash(npm run *)", "Bash(git status)"],
    "ask": ["Bash(git push *)"],
    "deny": ["Read(./.env)"]
  },
  "hooks": { "PreToolUse": [...] },
  "env": { "NODE_ENV": "development" },
  "model": "claude-sonnet-4-20250514",
  "autoMemoryEnabled": true
}
```

### Claude Code Permissions

- **Rule types:** `allow`, `ask`, `deny` — arrays of tool pattern strings
- **Evaluation:** deny → ask → allow (first match wins)
- **Modes:** `default`, `acceptEdits`, `plan`, `auto`, `dontAsk`, `bypassPermissions`
  (`manual` is accepted as an alias for `default` by current Claude Code versions)
- **Pattern format:** `ToolName` or `ToolName(glob-pattern)`

### Claude Code Permission Card Help

The app's read-only permission card provides reviewed, plain-language help for the stored
`defaultMode`, `allow`, `ask`, and `deny` fields. It describes what each setting represents,
not whether a particular action will match or be permitted at runtime. Claude Code remains the
authority for rule evaluation; use the linked [official permissions documentation](https://code.claude.com/docs/en/permissions)
for current matching and precedence behavior.

### Claude Code Rules

| Scope | Path |
| --- | --- |
| Managed | OS-specific system paths |
| User | `~/.claude/CLAUDE.md` |
| Project | `./CLAUDE.md` or `./.claude/CLAUDE.md` |
| Local | `./CLAUDE.local.md` |

Also supports `.claude/rules/*.md` (modular topic rules) and `~/.claude/skills/` (on-demand skills).

### Claude Code CLI

`claude`, `claude -c` (continue), `claude -p` (non-interactive), `claude mcp`, `claude doctor`, `claude import codex`

**Key flags:** `--permission-mode`, `--allowedTools`, `--disallowedTools`, `--settings <path>`

**Sources:** [Settings](https://code.claude.com/docs/en/settings) · [CLAUDE.md](https://code.claude.com/docs/en/claude-md) · [Permissions](https://code.claude.com/docs/en/permissions) · [CLI](https://code.claude.com/docs/en/cli-reference)

---

## Codex

### Codex Config paths

| Scope | Path |
| --- | --- |
| User config | `~/.codex/config.toml` |
| Project config | `.codex/config.toml` |
| System config | `/etc/codex/config.toml` (Unix) |
| Profile files | `~/.codex/<profile>.config.toml` |
| Rules | `~/.codex/rules/default.rules`, `.codex/rules/*.rules` |
| Hooks | `~/.codex/hooks.json` or `[hooks]` in config.toml |

Override home with `CODEX_HOME` env var.

### Codex Config format

TOML with model, sandbox, permissions, MCP, hooks sections.

```toml
model = "o4-mini"
approval_policy = "on-request"
sandbox_mode = "workspace-write"
default_permissions = ":workspace"

[sandbox_workspace_write]
network_access = true
writable_roots = ["/tmp"]

[permissions.project-edit.filesystem]
"/src" = "write"
"/.env" = "deny"
```

### Codex Permissions

- **Read-only card:** The app renders the permission block of a discovered `config.toml` as a read-only policy card showing the file's stored entries; it does not compute Codex's effective policy and cannot edit TOML structure.
- **Legacy:** `sandbox_mode` (`read-only`, `workspace-write`, `danger-full-access`) + `approval_policy` (`untrusted`, `on-request`, `never`)
- **Profiles (beta):** Named profiles under `[permissions.<name>]` with filesystem and network rules
- **Filesystem:** `read`, `write`, `deny`
- **Network:** domain allow/deny with wildcards
- **Sandbox:** macOS Seatbelt, Linux bwrap+seccomp, Windows native

### Codex Rules

| Scope | Path |
| --- | --- |
| Global | `~/.codex/AGENTS.md` or `~/.codex/AGENTS.override.md` |
| Project | `AGENTS.md` (walk root → CWD) |
| Command rules | `.codex/rules/*.rules` (Starlark) |

### Codex commands

`codex`, `codex exec`, `codex resume`, `codex review`, `codex login`, `codex mcp`, `codex update`

**Key flags:** `-c key=value`, `-s <mode>`, `-a <policy>`, `--profile <name>`, `--yolo`

**Sources:** [Config basic](https://developers.openai.com/codex/config-basic) · [Config reference](https://developers.openai.com/codex/config-reference) · [Permissions](https://developers.openai.com/codex/permissions) · [AGENTS.md](https://developers.openai.com/codex/agent-configuration/agents-md) · [Rules](https://developers.openai.com/codex/rules) · [CLI](https://developers.openai.com/codex/cli/reference)

---

## Opencode

### Opencode Config paths

| Scope | Path |
| --- | --- |
| Global | `~/.config/opencode/opencode.json` |
| Project | `opencode.json` in project root |
| Project (.opencode) | `.opencode/opencode.json` |
| Custom | `OPENCODE_CONFIG` env var |
| Managed | `/Library/Application Support/opencode/` (macOS), `/etc/opencode/` (Linux) |
| Auth | `~/.local/share/opencode/auth.json` |

**Precedence (lowest→highest):** remote → global → custom env → project → `.opencode/` dirs → inline env → managed → MDM

### Opencode Config format

JSON. Schema at `https://opencode.ai/config.json`.

```json
{
  "$schema": "https://opencode.ai/config.json",
  "model": "anthropic/claude-sonnet-4-5",
  "permission": {
    "bash": { "*": "ask", "git *": "allow", "rm *": "deny" },
    "edit": { "*": "deny", "packages/web/src/**/*.mdx": "allow" }
  },
  "instructions": ["docs/guidelines.md"],
  "mcp": { ... },
  "plugin": [ ... ]
}
```

### Opencode Permissions

- **Per-tool:** `allow`, `ask`, `deny` for each tool
- **Tools:** `read`, `edit`, `glob`, `grep`, `bash`, `task`, `skill`, `lsp`, `question`, `webfetch`, `websearch`, `external_directory`, `doom_loop`
- **Pattern matching:** `*` (zero+ chars), `?` (one char)
- **Per-agent overrides** supported
- **Read-only card:** The app renders the `permission` block of a discovered `opencode.json` as a read-only policy card showing the file's stored entries; it does not compute Opencode's effective policy.

### Opencode Rules

| Scope | Path |
| --- | --- |
| Project | `AGENTS.md` |
| Global | `~/.config/opencode/AGENTS.md` |
| Skills | `.opencode/skills/<name>/SKILL.md` |
| Agents | `.opencode/agents/<name>.md` |

### Opencode CLI

`opencode`, `opencode run`, `opencode serve`, `opencode web`, `opencode auth login`, `opencode mcp add`, `opencode agent create`

**Key env vars:** `OPENCODE_CONFIG`, `OPENCODE_CONFIG_DIR`, `OPENCODE_CONFIG_CONTENT`, `OPENCODE_PERMISSION`

**Sources:** [Config schema](https://opencode.ai/config.json)

---

## Paseo

### Paseo Config paths

| Scope | Path |
| --- | --- |
| Global daemon | `~/.paseo/config.json` |
| Project | `paseo.json` in repo root |
| Hub | `.paseo/hub.yml` + `.paseo/workflows/*.yml` |
| Custom home | `PASEO_HOME` env var |

**Home directory structure:** `~/.paseo/` contains config, worktrees, agents, schedules, chat, projects.

### Paseo Config format

JSON. Schema at `https://paseo.sh/schemas/paseo.config.v1.json`.

```json
{
  "daemon": {
    "listen": "127.0.0.1:6767",
    "mcp": { "enabled": true, "injectIntoAgents": true },
    "browserTools": { "enabled": true },
    "auth": { "password": "bcrypt-hash" }
  },
  "agents": {
    "providers": {
      "my-claude": {
        "extends": "claude",
        "env": { "ANTHROPIC_API_KEY": "..." },
        "disallowedTools": ["WebSearch"]
      }
    }
  }
}
```

### Paseo Permissions

- Delegates to underlying agent provider (Claude, Codex, OpenCode, etc.)
- Runtime permission management via `paseo permit ls/allow/deny`
- Per-provider: passes `allowedTools`, `disallowedTools`, sandbox settings
- Daemon-level: password auth, hostname restrictions

### Paseo Rules

- Orchestration skills installed to `~/.agents/skills/`
- Project `paseo.json` defines worktree hooks, scripts, services
- Hub workflows in `.paseo/workflows/*.yml`

### Paseo CLI

`paseo run`, `paseo ls`, `paseo attach`, `paseo send`, `paseo stop`, `paseo workspace create`, `paseo schedule create`, `paseo permit allow/deny`, `paseo daemon start`

**Sources:** [Schema](https://paseo.sh/schemas/paseo.config.v1.json)

---

## Cursor Agent and Cursor IDE

### Cursor Config paths

| Scope | Path |
| --- | --- |
| User IDE | `~/Library/Application Support/Cursor/User/settings.json` (macOS)<br>`~/.config/Cursor/User/settings.json` (Linux)<br>`~/AppData/Roaming/Cursor/User/settings.json` (Windows) |
| User permissions | `~/.cursor/permissions.json` |
| User CLI config | `~/.cursor/cli-config.json` |
| User MCP | `~/.cursor/mcp.json` |
| Project IDE | `.cursor/settings.json` |
| Project rules | `.cursor/rules/*.mdc` |
| Project permissions | `<workspace>/.cursor/permissions.json` |
| Project MCP | `.cursor/mcp.json` |
| Legacy rules | `.cursorrules` (deprecated) |
| Cross-tool | `AGENTS.md`, `CLAUDE.md` |

> **Note:** `~/.cursor/cli-config.json` (and project `.cursor/cli.json`) is documented by
> Cursor as the Agent CLI configuration, but it is **not** a registered discovery target in
> `lib/catalog/tool_descriptor_registry.dart` and is not auto-discovered by this app. It is
> cited in the evidence table only as the primary source for CLI permission-token semantics.

### Cursor Config format

Multiple JSON files for different concerns.

**`permissions.json`:**

```json
{
  "mcpAllowlist": ["github:*", "linear:list_issues"],
  "terminalAllowlist": ["git", "npm", "cargo build"],
  "autoRun": {
    "allow_instructions": ["Read-only inspections are fine."],
    "block_instructions": ["Pause delete operations for review."]
  }
}
```

> **JSONC:** Cursor accepts JSONC in `permissions.json` (comments and trailing commas)
> even though the filename ends in `.json`. The catalog classifies this target as JSONC,
> so the app parses it directly instead of treating it as a fallback, and the
> formatting-fidelity notice follows the parsed content. The app renders this file as a
> read-only policy card showing its stored entries; it does not compute Cursor's effective
> policy (user and project files are combined, and team-admin or in-app settings can take
> precedence).

**`cli-config.json`:**

```json
{
  "permissions": {
    "allow": ["Shell(ls)", "Shell(git)", "Read(src/**/*.ts)"],
    "deny": ["Shell(rm)", "Read(.env*)"]
  },
  "approvalMode": "allowlist"
}
```

**`.cursor/rules/*.mdc`** — YAML frontmatter + markdown body with `description`, `globs`, `alwaysApply` fields.

### Cursor Permissions

- **Run modes:** Auto-review (LLM classifier), Allowlist, Run Everything
- **Sources:** Team admin → `permissions.json` → IDE Settings UI
- **CLI tokens:** `Shell(cmd)`, `Read(path)`, `Write(path)`, `WebFetch(domain)`, `Mcp(server:tool)`
- **Sandbox:** `sandbox.json` for OS-level constraints

### Cursor Rules

| File | Status | Format |
| --- | --- | --- |
| `.cursor/rules/*.mdc` | Primary | YAML frontmatter + markdown |
| `AGENTS.md` | Cross-tool | Plain markdown |
| `CLAUDE.md` | Claude compat | Plain markdown |
| `.cursorrules` | Deprecated | Plain text |

**Application modes:** Always Apply, Auto-Attached (glob), Agent Requested (description), Manual (@-mention)

### Cursor CLI

`cursor-agent`, `cursor agent login`, `cursor agent mcp`, `cursor agent sandbox`, `cursor agent models`

**Key flags:** `-p` (non-interactive), `-f`/`--force` (skip prompts), `--sandbox`, `--mode plan|ask`

**Sources:** [Rules](https://cursor.com/docs/rules) · [Permissions](https://cursor.com/docs/reference/permissions) · [CLI config](https://cursor.com/docs/cli/reference/configuration) · [CLI permissions](https://cursor.com/docs/cli/reference/permissions) · [Sandbox](https://cursor.com/docs/reference/sandbox)

---

## Kiro

### Kiro Config paths

| Scope | Path | Discovered? |
| --- | --- | --- |
| User permissions | `~/.kiro/settings/permissions.yaml` | registered |
| Project steering | `.kiro/steering/*.md` | registered |
| User steering | `~/.kiro/steering/` | documented, not registered |
| User MCP | `~/.kiro/settings/mcp.json` | documented, not registered |
| User agents | `~/.kiro/agents/` | documented, not registered |
| Project MCP | `.kiro/settings/mcp.json` | documented, not registered |
| Workspace permissions | `~/.kiro/workspace-roots/<hash>/permissions.yaml` (outside repo) | documented, not registered |
| Project agents | `.kiro/agents/` | documented, not registered |
| Project specs | `.kiro/specs/` | documented, not registered |

> **Note:** Kiro documents additional configuration scopes (user steering, MCP servers,
> custom agents, workspace-scoped and enterprise permissions, specs) that this app does
> **not** currently auto-discover. Only the user `permissions.yaml` and project
> `steering/*.md` targets are registered in `lib/catalog/tool_descriptor_registry.dart`;
> the rows above are retained as vendor-documented references.

### Kiro Config format

**`permissions.yaml`:**

```yaml
rules:
  - capability: shell
    effect: allow
    match: ["git *", "npm *", "npx *"]
  - capability: fs_write
    effect: allow
    match: ["src/**", "tests/**"]
  - capability: fs_read
    effect: deny
    match: ["**/.env", "**/*.pem"]
```

**Custom agent (`.kiro/agents/*.json` or `*.md`):**

```json
{
  "name": "my-agent",
  "model": "claude-sonnet-4",
  "tools": ["read", "write", "shell"],
  "permissions": { "rules": [...] }
}
```

### Kiro Permissions

- **Capabilities:** `fs_read`, `fs_write`, `shell`, `web_fetch`, `web_search`, `mcp`, `subagent`, `skill`, `power`, `context`, `diagnostics`, `sandbox_network`
- **Meta-capabilities:** `all` (every capability except `sandbox_network`), `builtin` (built-in tools), `filesystem` (`fs_read` + `fs_write`)
- **Effects for tool actions:** `deny`, `ask`, `allow`, `evaluate` (deny > ask > allow > evaluate; `evaluate` is the weakest effect and requires Kiro's trust classifier)
- **Sandbox network rules:** `sandbox_network` host rules use `allow` and `deny` patterns with separate host filtering. Keep specific denies before broader wildcard allows for compatibility with first-match host filters; matching enterprise network denies may take precedence. The card shows stored host rules, not the effective sandbox policy.
- **Optional rule fields:** `match` and `exclude` are lists of glob-pattern strings. The card preserves omitted lists separately from explicitly empty lists.
- **Scopes:** Kiro's hardcoded invariants, enterprise administration, user, workspace, agent, and session. The read-only card covers only the registered user file.
- **Policy presets:** User and workspace files may list preset IDs under the top-level `policies` key. The card treats `policies` as unclassified content and does not expand presets.
- **Card boundary:** The Kiro permissions card shows the stored `rules` in `~/.kiro/settings/permissions.yaml`. It does not calculate the effective policy, workspace-scoped rules, enterprise policy, or Kiro's hardcoded invariants. Malformed `rules` remain raw-editor-first.
- **Generic Rules editor:** Suppressed for this target so the legacy string-list editor cannot misrepresent map-shaped capability rules. The raw editor remains available.
- **Autonomy modes:** Autopilot, Supervised

### Kiro Rules

- **Steering files:** `.kiro/steering/*.md` with `inclusion` mode (`always`, `fileMatch`, `auto`, `manual`)
- **AGENTS.md:** Read natively
- **Specs:** Structured requirements/design/tasks in `.kiro/specs/`

### Kiro CLI

`kiro-cli chat`, `kiro-cli login`, `kiro-cli settings`, `kiro-cli agent`, `kiro-cli mcp`, `kiro-cli doctor`

**Key flags:** `--trust-all-tools`, `--trust-tools`, `--effort`, `--agent`, `--no-interactive`

**Sources:** [Configuration](https://kiro.dev/docs/configuration/) · [Permissions](https://kiro.dev/docs/permissions/) · [CLI commands](https://kiro.dev/docs/reference/cli-commands/) · [Custom agents](https://kiro.dev/docs/custom-agents/creating/) · [Steering](https://kiro.dev/docs/steering)

---

## Devin

### Devin Config paths

| Scope | Path | Discovered? |
| --- | --- | --- |
| User config | `~/.config/devin/config.json` | registered |
| Project shared | `.devin/config.json` | registered |
| User rules | `~/.config/devin/AGENTS.md` | registered |
| Project rules | `.devin/rules/*.md` | registered |
| Project local | `.devin/config.local.json` | documented, not registered |
| User MCP | `~/.config/devin/mcp_config.json` | documented, not registered |
| Project MCP | `.devin/mcp_config.json` | documented, not registered |
| Enterprise | Machine-wide `system.json` (admin-managed) | documented, not registered |

> **Note:** Devin documents additional configuration scopes (project-local config, MCP
> server configs, the enterprise `system.json`, and `AGENTS.local.md` rules) that this app
> does **not** currently auto-discover. Only the user/project `config.json`, project
> `.devin/rules/*.md`, and user `AGENTS.md` targets are registered in
> `lib/catalog/tool_descriptor_registry.dart`; the remaining rows are retained as
> vendor-documented references.

### Devin Config format

```json
{
  "agent": { "model": "swe-1-6-fast" },
  "permissions": {
    "allow": ["Read(**)", "Exec(git)"],
    "deny": ["Exec(sudo)"],
    "ask": ["Write(**/.env*)"]
  },
  "sandbox": {
    "allowed_domains": [],
    "network_mode": "full"
  },
  "read_config_from": {
    "cursor": true, "windsurf": true, "claude": true
  }
}
```

### Devin Permissions

- **Modes:** Normal, Accept Edits, Smart, Bypass/YOLO, Autonomous (with sandbox)
- **Syntax:** `Read(glob)`, `Write(glob)`, `Exec(prefix)`, `Fetch(url-pattern)`, `mcp__server__tool`
- **Precedence:** Org → Session → Project local → Project → User
- **Deny wins over allow**

### Devin Rules

| Scope | Path |
| --- | --- |
| Global | `~/.config/devin/AGENTS.md` |
| Project | `AGENTS.md` |
| Local | `AGENTS.local.md` |
| Modular | `.devin/rules/*.md` (with `trigger` frontmatter) |
| Legacy | `.windsurfrules`, `CLAUDE.md`, `.cursor/rules/*.md` (via `read_config_from`) |

### Devin CLI

`devin`, `devin --sandbox`, `devin --permission-mode`, `devin mcp add`, `devin rules list`, `devin auth login`, `devin sandbox setup`

**Slash commands:** `/mode`, `/model`, `/config`, `/permissions`

**Sources:** [Config](https://docs.devin.ai/cli/reference/configuration/config-file) · [Permissions](https://docs.devin.ai/cli/reference/permissions) · [Commands](https://docs.devin.ai/cli/reference/commands) · [Rules](https://docs.devin.ai/cli/extensibility/rules)

---

## Antigravity IDE

> **Evidence note (2026-08-25):** Antigravity IDE is a host-editor extension (VS Code,
> Visual Studio, JetBrains, Zed). Its settings are stored in the host editor's settings,
> not a dedicated `~/.gemini/antigravity-ide/settings.json` file — Antigravity does **not**
> publish that path or a dedicated IDE settings schema. The row remains registered for
> discovery, but the path is unverified; see the catalog evidence table for the follow-up
> research question.

### Antigravity IDE Config paths

| Scope | Path |
| --- | --- |
| User settings | `~/.gemini/antigravity-ide/settings.json` *(path not vendor-documented; IDE settings live in the host editor's settings)* |

---

## Antigravity App

> **Evidence note (2026-08-25):** Antigravity 2.0 is a standalone desktop app with in-app
> hierarchical settings (Global/Project/Conversation scopes, opened via Cmd+,). It does
> **not** publish a `~/.gemini/antigravity-app/settings.json` path or a JSON settings
> schema. The row remains registered for discovery, but the path is unverified; see the
> catalog evidence table for the follow-up research question.

### Antigravity App Config paths

| Scope | Path |
| --- | --- |
| User settings | `~/.gemini/antigravity-app/settings.json` *(path not vendor-documented; App settings are in-app, hierarchical)* |

---

## Antigravity CLI

> **Evidence note (2026-08-25):** The `~/.gemini/antigravity-cli/settings.json` path and its
> full schema are vendor-documented in the Antigravity CLI reference (top-level keys
> `colorScheme`, `altScreenMode`, `toolPermission`, `artifactReviewPolicy`, `notifications`,
> `showTips`, `showFeedbackSurvey`, `editor`, `editorMode`, `vimInsertFirst`,
> `allowNonWorkspaceAccess`, `enableTerminalSandbox`, `useG1Credits`, `enableTelemetry`,
> `verbosity`, `runningLightSpeed`; plus `permissions.{allow,deny,ask}` arrays of
> `action(target)` strings). No token-free repository fixture exercising the structured
> config exists.

### Antigravity CLI Config paths

| Scope | Path |
| --- | --- |
| User settings | `~/.gemini/antigravity-cli/settings.json` |
| User keybindings | `~/.gemini/antigravity-cli/keybindings.json` |
| User rules | `~/.gemini/GEMINI.md` |
| User MCP | `~/.gemini/config/mcp_config.json` |
| User skills | `~/.gemini/config/skills/` |
| Workspace rules | `<workspace>/.agents/rules/` |
| Workspace MCP | `<workspace>/.agents/mcp_config.json` |
| Workspace skills | `<workspace>/.agents/skills/` |
| Project config | `~/.gemini/config/projects/` |

> **Note:** Antigravity documents additional configuration scopes — `keybindings.json`, MCP
> config (`~/.gemini/config/mcp_config.json`), skills, and `~/.gemini/config/projects/` — that
> this app does **not** currently auto-discover. Only the `settings.json`, `GEMINI.md`, and
> `.agents/rules/*.md` targets above are registered in
> `lib/catalog/tool_descriptor_registry.dart`; the remaining rows are retained as
> vendor-documented references.

### Antigravity CLI Config format

```json
{
  "model": "Gemini 3.5 Flash (High)",
  "toolPermission": "request-review",
  "permissions": {
    "allow": ["command(git)", "command(npm test)"],
    "deny": ["command(rm -rf)", "command(sudo)"],
    "ask": ["command(*)"]
  },
  "enableTerminalSandbox": false
}
```

### Antigravity CLI Permissions

- **Presets:** `request-review` (default), `proceed-in-sandbox`, `always-proceed`, `strict`
- **Actions:** `read_file`, `write_file`, `read_url`, `execute_url`, `command`, `unsandboxed`, `mcp`
- **Targets:** paths, globs, domains, command prefixes/regex, MCP server/tool
- **Precedence:** Deny > Ask > Allow
- **Write implies Read** on same path

### Antigravity CLI Rules

| Scope | Path |
| --- | --- |
| Global | `~/.gemini/GEMINI.md` |
| Workspace | `.agents/rules/*.md` (or legacy `.agent/rules/`) |
| Activation | Manual, Always On, Model Decision, Glob |

**Related systems:**

- Workflows: `.agents/workflows/*.md` (invoked via `/workflow-name`)
- Skills: `.agents/skills/SKILL.md`

### CLI usage

`agy`, `agy -p` (non-interactive), `agy --model`, `agy --sandbox`, `agy --dangerously-skip-permissions`, `agy models`, `agy agents`

**Slash commands:** `/config`, `/permissions`, `/model`, `/mcp`, `/skills`, `/agents`, `/resume`, `/rewind`

**Sources:** [Using](https://antigravity.google/docs/cli/using) · [Permissions](https://antigravity.google/docs/cli/permissions) · [Reference](https://antigravity.google/docs/cli/reference) · [Rules/workflows](https://antigravity.google/docs/rules-workflows)

---

## GitHub Copilot

First-class discovery covers Copilot CLI settings, MCP config, project/repo settings,
instructions, and JetBrains global instructions. VS Code Copilot host settings still live
in the editor `settings.json` (not auto-discovered as a dedicated target). Copilot also
loads shared project/user [AGENTS.md](#agentsmd-shared).

### GitHub Copilot Config paths

| Scope | Path |
| --- | --- |
| CLI user settings (editable) | `~/.copilot/settings.json` (or `$COPILOT_HOME/settings.json` when `COPILOT_HOME` is set; still searched if OS home is unresolved) |
| CLI managed app state | `~/.copilot/config.json` (auth/plugins; also discovered when present — editable settings live in `settings.json`) |
| CLI MCP config | `~/.copilot/mcp-config.json` |
| CLI personal instructions | `~/.copilot/copilot-instructions.md`, `~/.copilot/instructions/**/*.instructions.md` |
| Repo/project settings | `.github/copilot/settings.json`, `.github/copilot/settings.local.json` (gitignore local) |
| Project instructions | `.github/copilot-instructions.md`, `.github/instructions/**/*.instructions.md` |
| Shared agent instructions | Project `AGENTS.md`, `~/.agents/AGENTS.md` (see [AGENTS.md (shared)](#agentsmd-shared)) |
| JetBrains global instructions (macOS) | `~/.config/github-copilot/intellij/global-copilot-instructions.md` (Linux path is not vendor-documented; classified macOS-only) |
| JetBrains global instructions (Windows) | `%LOCALAPPDATA%\github-copilot\intellij\global-copilot-instructions.md` |
| User/agent settings (VS Code) | VS Code `settings.json` (`github.copilot.*`; extra agent-file dirs via `chat.agentFilesLocations`) — not auto-discovered |
| Agent definitions | `.github/agents/<name>.agent.md` (legacy: `.github/chatmodes/*.chatmode.md`) — not yet in the registry |

### GitHub Copilot Config format

JSONC for CLI/repo `settings.json` (and `settings.local.json`). JSON for MCP config and
managed `config.json`. Plain **Markdown** for instructions and agents. Plain instruction
files (`copilot-instructions.md`) have no structured permission model — Copilot reads
them and applies the host IDE's trust/sandbox settings. Custom agents, defined in
`.agent.md` files with YAML frontmatter (name, description, tools), do carry a structured
`tools` allow-list that restricts which tools the agent may use. Agent Skills are packaged
separately as `SKILL.md` files (an open standard shared across Copilot surfaces), not as
agent frontmatter.

### GitHub Copilot Rules

- **Instructions:** `.github/copilot-instructions.md` — project-level guidance, plain Markdown.
- **Agents:** `.github/agents/<name>.agent.md` with frontmatter.
- **Chat modes (legacy):** `.github/chatmodes/*.chatmode.md` — superseded by custom agents;
  rename to `.agent.md` to migrate.

### GitHub Copilot CLI

`code` (VS Code), `copilot` (GitHub Copilot CLI), `gh copilot` (GitHub CLI command for running Copilot CLI; preview).

**Sources:** [Copilot overview](https://code.visualstudio.com/docs/copilot/overview) · [Agent skills](https://code.visualstudio.com/docs/copilot/customization/agent-skills) · [GitHub Copilot](https://github.com/features/copilot)

---

## Config format summary

| Format | Tools | Parser approach |
| --- | --- | --- |
| JSON / JSONC | Claude (`settings.json`, strict JSON), Cursor `permissions.json` (JSONC), Paseo, Devin (JSONC), Antigravity (strict JSON), Opencode (JSONC), Agy-ACP, Kilo, Cline, Copilot CLI (`settings.json`), LM Studio | `dart:convert` + `json_ast`; comments and trailing commas are accepted only for catalog targets marked JSONC; strict targets reject them before any backup or write; source-offset patch when supported, full-document rewrite fallback. A fallback rewrite is fail-closed: the save is blocked and the user must explicitly choose Rewrite document (default is Edit raw instead) |
| TOML | Codex | `toml` Dart package; structured serialization normalizes the document and can discard comments/layout. Structured TOML editing is opt-in (off by default) with a persistent warning while enabled |
| YAML | Kiro (permissions), Paseo (hub/workflows), LM Studio (`model.yaml`) | `yaml` + `yaml_edit`; in-place update when supported, fresh-document fallback. In-place edits preserve adjacent comments and nested maps/lists, but drop comments inside an edited map, rewrite adjacent block scalars as quoted strings, and cannot update anchors/aliases (a fallback rewrite is used instead). A fallback rewrite is fail-closed like JSON/JSONC |
| Markdown | All tools' rules files (`.md`/`.mdc`/`.cursorrules`) — raw-text editor | raw-text editor |

> Manual `.json` paths are treated as strict JSON by default; comments and trailing
> commas are accepted only for catalog targets classified as JSONC. A catalog
> reclassification is required if a tool documents JSONC support.

## Deferred / not yet supported

These sources are known but intentionally excluded from V1 structured editing (they are
still auto-discovered and opened in the raw-text editor where registered):

- **Markdown rules** — `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, Kiro steering, Cursor `.mdc`
  (YAML frontmatter + markdown body), Codex `.rules`, Devin `.devin/rules/*.md`,
  Cline `.clinerules/`, Copilot instructions.
- **Starlark** — Codex command rules (`.codex/rules/*.rules`).
- **Plain text** — Cursor `.cursorrules` (deprecated).

---

## Kilo

### Kilo Config paths

| Scope | Path | Discovered? |
| --- | --- | --- |
| User settings (primary) | `~/.config/kilo/kilo.jsonc` | registered |
| User settings (alternate) | `~/.config/kilo/kilo.json` | registered (optional) |
| Model catalog cache | `~/.cache/kilo/models.json` | documented, not registered (cache, not config) |
| User rules | `~/.config/kilo/AGENTS.md` | registered |
| User agents | `~/.config/kilo/agents/*.md` | registered |
| Project settings (primary) | `kilo.jsonc` in project root | registered |
| Project settings (alternate) | `kilo.json` in project root | registered (optional) |
| Project settings (alt directory) | `.kilo/kilo.jsonc` / `.kilo/kilo.json` (takes priority when present) | registered (optional) |
| Project agents | `.kilo/agents/*.md` | registered |
| Project rules | shared root `AGENTS.md` | registered (via AGENTS.md shared) |
| TUI settings | `~/.config/kilo/tui.jsonc` | documented, not registered |
| Legacy rules | `.kilocode/rules/` | documented, not registered |
| Organization/managed config | org/MDM-managed sources | documented, not registered |

> **Note:** Kilo documents additional configuration scopes (TUI `tui.jsonc`, legacy
> `.kilocode/rules/` directories, organization/MDM-managed config, and the opencode
> config-migration path) that this app does **not** currently auto-discover. Only the
> `kilo.jsonc`/`kilo.json`, `AGENTS.md`, and `agents/*.md` targets above
> are registered in `lib/catalog/tool_descriptor_registry.dart`; the remaining rows are
> retained as vendor-documented references. `kilo.json` is a supported alternate to the
> primary `kilo.jsonc`, and `.kilo/kilo.jsonc` takes priority over the root file when
> present. Kilo's model catalog is a cache at `~/.cache/kilo/models.json`, inherited from
> OpenCode's models.dev cache; it is machine-generated, not user-editable config, and is
> intentionally not a catalog target. The runtime config's
> source of truth is the
> canonical Effect Schema `Config.Info` in `Kilo-Org/kilocode`; the editor-facing
> `$schema` endpoint (`https://app.kilo.ai/config.json`) is a cloud overlay of
> `opencode.ai/config.json` plus Kilo-specific buckets.

### Kilo Config format

JSONC. Secrets (e.g. `provider.*.options.apiKey`) must not be committed; prefer env vars.
All edits are backed up only under the app support directory (never sibling `.bak` files).

> **Fixture note:** The existing `test/fixtures/staging_home/.config/kilo/kilo.jsonc`
> uses a `permissions.{filesystem,network}` shape that is **not** part of the documented
> Kilo schema (which uses `permission` for per-tool allow/ask/deny and `sandbox` for
> filesystem/network boundaries). It is a non-conforming placeholder, not a verified
> example, so no fixture is claimed for Kilo.

## Cline

### Cline Config paths

| Scope | Path | Discovered? |
| --- | --- | --- |
| User global settings | `~/.cline/data/settings/global-settings.json` | registered |
| User MCP settings | `~/.cline/data/settings/cline_mcp_settings.json` | registered |
| User providers (secret-bearing) | `~/.cline/data/settings/providers.json` | registered |
| User rules | `~/.cline/rules/*.md` | registered |
| User rules (compat) | `~/Documents/Cline/Rules/*.{md,txt}` | registered |
| User rules (Linux/WSL fallback) | `~/Cline/Rules/*.{md,txt}` (only when Documents location absent) | registered |
| Project rules | `.clinerules/*.md`, `.clinerules/*.txt` | registered |
| Project rules (legacy file) | `.clinerules` | registered |
| Project rules (alt) | `.cline/rules/*.md` | registered |
| Shared rules | root `AGENTS.md`, `~/.agents/AGENTS.md` | registered (via AGENTS.md shared) |
| Global rules dir | `~/.cline/rules/` | registered (above) |
| Global hooks | `~/.cline/hooks/`, `~/Documents/Cline/Hooks/` | documented, not registered |
| Global skills | `~/.cline/skills/` | documented, not registered |
| Global agents | `~/.cline/agents/` | documented, not registered |
| Global plugins | `~/.cline/plugins/`, `~/Documents/Cline/Plugins/` | documented, not registered |
| Global cron | `~/.cline/cron/` | documented, not registered |
| Global workflows | `~/.cline/data/workflows/`, `~/Documents/Cline/Workflows/` | documented, not registered |
| Project hooks/skills/agents/plugins/cron | `.cline/{skills,hooks,agents,plugins,cron}/` | documented, not registered |
| CLI MCP config (CLI only) | `~/.cline/mcp.json` | documented, not registered |
| Ignore file | `.clineignore` | documented, not registered |

> **Note:** Cline documents a broad set of global and project scopes (hooks, skills,
> agents, plugins, cron, workflows, `.clineignore`, CLI-only `mcp.json`, and the
> `~/Documents/Cline/{Hooks,Plugins,Workflows}` compatibility directories) that this app
> does **not** currently auto-discover. Only the `global-settings.json`,
> `cline_mcp_settings.json`, `providers.json`, the rules targets, and the
> `Documents/Cline/Rules` (+ Linux fallback) compatibility paths are registered in
> `lib/catalog/tool_descriptor_registry.dart`; the remaining rows are retained as
> vendor-documented references.

### Cline Config format

JSON and Markdown / plain text.

## LM Studio

### LM Studio Config paths

- **User settings:** `~/.lmstudio/settings.json`
- **Model metadata:** `~/.lmstudio/hub/models/<publisher>/<model>/model.yaml`, `manifest.json`
- **Presets:** `~/.lmstudio/hub/presets/*.json`
- **Not discovered:** weight files under `~/.lmstudio/models/` (too large; not config)

> **Evidence note (2026-08-25):** The preset path `~/.lmstudio/hub/presets/*.json` is registered for
> discovery, but LM Studio's current documentation places presets at `~/.lmstudio/config-presets/` — the
> registered path may reflect an older or alternate location. The published `lmstudio-ai/configs`
> `schema.json` describes the legacy/pre-0.3 preset format (that repository was archived by LM Studio
> in 2024 and is read-only), not a current schema. No runtime discovery change is made here; see the
> catalog evidence table for the follow-up research question.

### LM Studio Config format

JSON and YAML.

## AGENTS.md (shared)

Cross-tool instruction file following the [agents.md](https://agents.md/) convention.
It is **not owned by a single agent** in this app: the sidebar lists it under
**AGENTS.md (shared)** so it is not mis-attributed to whichever tool happened to
appear first in the catalog.

### AGENTS.md (shared) Config paths

| Scope | Path |
| --- | --- |
| Project | `AGENTS.md` (repository root) |
| User (global) | `~/.agents/AGENTS.md` |

### Which tools load it

| Tool | Loads project `AGENTS.md`? | Notes |
| --- | --- | --- |
| Codex | Yes | Also has tool-specific `~/.codex/AGENTS.md` |
| Opencode | Yes | Also has `~/.config/opencode/AGENTS.md` |
| Cursor Agent | Yes | Alongside `.cursor/rules` / `CLAUDE.md` |
| Kiro | Yes | Alongside `.kiro/steering/*.md` |
| Devin | Yes | Also has `~/.config/devin/AGENTS.md` |
| Kilo | Yes | Also has `~/.config/kilo/AGENTS.md` and `.kilo/agents/*.md` |
| Cline | Yes | Also documents `~/.agents/AGENTS.md` for global rules |
| Claude Code | No (uses `CLAUDE.md`) | — |
| GitHub Copilot | Yes | Alongside `.github/copilot-instructions.md` / `*.instructions.md` |
| Paseo / LM Studio / Antigravity | No (other instruction formats) | — |

### AGENTS.md (shared) Config format

Plain Markdown; edited with the raw-text editor.

## Permissions model taxonomy

| Model | Tools | Pattern |
| --- | --- | --- |
| Allow/Ask/Deny arrays | Claude | List of `Tool(pattern)` strings |
| Allow/Ask/Deny arrays | Antigravity | List of `action(target)` strings |
| Per-tool allow/ask/deny | Opencode | Object mapping tool → action |
| Capability-based | Kiro | `capability` + `effect` + `match` |
| Allowlist + classifier | Cursor | Static allowlist + LLM hints |
| Sandbox + profiles | Codex | Sandbox mode + named permission profiles |
| Scope-based | Devin | `Read/Write/Exec/Fetch(pattern)` |

## Agy-ACP

ACP (Agent Client Protocol) stdio adapter for Google's Antigravity CLI (`agy`). Bridges
`agy` into any ACP-compatible host (Zed, Paseo) by speaking JSON-RPC over stdin/stdout,
spawning `agy` as a subprocess, and streaming responses back as incremental updates.

**This is a custom fork** (`kgrizz-git/agy-acp`, branch `main`) of
[`hicder/agy-acp`](https://github.com/hicder/agy-acp). Its distinguishing
feature is an ACP permission-prompt bridge (the `feat/acp-permission-prompts`
branch); the default `main` branch is the session-adapter base.

### Agy-ACP Config paths

| Scope | Path |
| --- | --- |
| Session store | `~/.openab/agy-acp/sessions.json` |
| Session lock | `~/.openab/agy-acp/sessions.json.lock` |
| Permission bridge socket | `/tmp/agy-acp-perm-{PID}.sock` (Unix) |
| Private hooks dir | `/tmp/agy-acp-hooks-{PID}/.agents/hooks.json` (auto-created, deleted on Drop) |
| agy conversation DBs | `~/.gemini/antigravity-cli/conversations/*.db` |
| agy auth/settings | `~/.gemini/antigravity-cli/settings.json` |
| Zed host config | `~/.config/zed/settings.json` (`agent_servers` section) (documented but not auto-discovered) |

### Agy-ACP Config format

**Session store (`sessions.json`):**

```json
{
  "sessions": {
    "<acp-session-uuid>": {
      "conversation_id": "<agy-conversation-id> | null",
      "last_step_idx": 42,
      "model_id": "<model-name> | null"
    }
  }
}
```

**Zed `agent_servers` config:**

```json
{
  "agent_servers": {
    "agy": {
      "type": "custom",
      "command": "agy-acp",
      "args": ["--permission-prompts"],
      "env": {
        "AGY_ACP_AUTO_ALLOW": "ask_question,reads,searches"
      }
    }
  }
}
```

### Agy-ACP Permissions model

The fork's defining feature is a full permission bridge implemented in
`permission.rs`. When `--permission-prompts` is enabled:

1. Adapter starts a **Unix socket server** at `/tmp/agy-acp-perm-{PID}.sock`
2. Writes a `PreToolUse` hook into a private temp dir, passed to `agy` via `--add-dir`
3. `agy` runs with `--dangerously-skip-permissions` — the adapter becomes the sole gate
4. Hook subcommand connects to bridge socket, sends payload, receives decision
5. Bridge sends `session/request_permission` to ACP client with: **Allow**, **Always allow**, **Reject**, **Always reject**

**Auto-allow policy (`AGY_ACP_AUTO_ALLOW` env var):**

| Value | Effect |
| --- | --- |
| *(default)* `ask_question` | Only model questions auto-allowed |
| `reads` | Adds `view_file`, `view_code_item`, `list_dir` |
| `searches` | Adds `grep_search`, `codebase_search`, `find_by_name` |
| `none` | Nothing auto-allowed |

**Hard limits (always apply):**

- Workspace boundary — absolute paths outside workspace root still prompt
- No network reads — `read_url_content` and `search_web` excluded
- Credential-looking paths always prompt (`.env`, `.pem`, `.key`, `id_rsa`, `.ssh/`, paths containing `token`, `secret`, `password`, `credential`)

**Sensitive patterns (`AGY_ACP_SENSITIVE_PATTERNS`):** comma-separated extra substrings added to the built-in denylist.

### Agy-ACP CLI

`agy-acp` — runs the adapter
`agy-acp permission-hook` — invoked by the PreToolUse hook subcommand

**Key flags:** `--permission-prompts` (enables the permission bridge)

**Key env vars:**

- `AGY_ACP_AUTO_ALLOW` — auto-allow policy
- `AGY_ACP_SENSITIVE_PATTERNS` — extra sensitive path patterns

**Source:** Local fork at `~/MyCode/agy-acp` (Rust, `permission.rs`, `adapter.rs`, `hook_root.rs`, `types.rs`)

---

## Detection and Registry

For auto-discovery, the app uses a pure-Dart `ToolDescriptor` registry located in `lib/catalog/tool_descriptor_registry.dart`.

### V1 Boundary

In Phase 1, only exact parser-supported structured config files are automatically discovered:

- **JSON/JSONC**
- **YAML**
- **TOML**

### Permission-file classification

The overview report labels a file `permissions` only when its registered catalog target
is itself a dedicated permissions file: Cursor Agent user/project
`.cursor/permissions.json` and Kiro user `.kiro/settings/permissions.yaml`. General
settings files that contain a permissions subtree (for example Claude
`settings.json`, Codex `config.toml`, Opencode config, Devin `config.json`,
Antigravity settings, or Kilo config) remain `config`. A manually added path gets the
classification only when it resolves to a catalog target; the report never infers it
from a basename or file contents.

### Deferred Sources

Raw editing of these sources is available via the raw-text editor. What remains deferred is their **structured parsing and validation**: Markdown rules, system prompts, glob-matched directories, and instruction sources (like `AGENTS.md`, `CLAUDE.md`, `.cursorrules`, `.mdc` files) now appear in sidebar discovery, but are not parsed as structured data.
