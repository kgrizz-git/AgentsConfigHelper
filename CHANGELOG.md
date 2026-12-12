# Changelog

All notable **user-facing** changes to AgentsConfigHelper are documented here.
Developer-only changes (hooks internals, tests/CI) live in
[`CHANGELOG.dev.md`](CHANGELOG.dev.md). See [`policies/changelog-conventions.md`](policies/changelog-conventions.md).

The format follows [Keep a Changelog](https://keepachangelog.com/), and this project
uses [Semantic Versioning](https://semver.org/).

## Unreleased

## [0.3.0] - 2026-12-12

### Added
- **Project root names.** Project roots can now be given a short display name from
  **Manage Project Roots**, so the sidebar shows `acme-api` instead of a derived
  path segment. Renaming is display-only: the canonical root path stays the
  identity used for discovery, matching, and reporting, and the full path remains
  visible in the sidebar subtitle and in the manage dialog. Names are validated
  locally (length and control characters), and a name that would collide with
  another root's visible label is rejected; if a collision ever reaches the stored
  file, the affected roots fall back to their derived labels rather than showing
  duplicate text. Clearing a name restores the derived label.
- **Project root sidebar labels.** Project-scope sidebar entries now show which
  registered project root they came from: the root label renders on its own line
  above the tool label and wraps at narrow sidebar widths so distinct roots do not
  collapse to the same visible text. The canonical file path remains the subtitle;
  user-scope and manual-scope entries are unchanged. Roots can now be given a
  display name; see the entry above.
- **Kiro permissions card.** The editor now shows the capability rules stored
  in a catalog-discovered `~/.kiro/settings/permissions.yaml` — capability,
  effect, and optional match/exclude patterns — in a read-only card. Malformed
  or unknown rule shapes fall back to the raw editor, and the generic
  string-list Rules editor is no longer offered for this file.
- **macOS double-click launcher.** Double-click
  `Launch_AgentsConfigHelper.command` at the repo root to open the built app
  from Finder (Release preferred, Debug fallback, builds Release when neither
  exists). An incomplete Release bundle is skipped, including one whose
  executable is present but whose `Contents/Info.plist` is missing or invalid.
  A second double-click during a Release build waits for that build instead
  of starting another one in the same directory.
  The first run brands the file with the app icon; the launcher,
  `scripts/setup.sh`, and `dev.sh`
  re-associate it when that association is missing or the custom icon is not
  the one last applied. One failed attempt writes
  `.agents-config-helper-launcher-icon-failed` and later runs skip until that
  file is deleted or a custom icon is present to replace.
- **App icon.** The app now has its own icon (a prompt with settings toggles) on
  macOS, Windows, and Linux, replacing the default Flutter icon. On Linux the
  window sets it directly, so X11 taskbars show it even when run from source.
  Wayland compositors read it from a desktop entry instead: run
  `scripts/install_linux_desktop_entry.sh` once after building to install one.
- **Config Overview Report.** Generates a tool-grouped tree of every discovered and known config, permissions, and rules file with clickable links, a sticky table of contents, and secret-bearing row warnings. Review it in the app and export as Markdown or self-contained HTML.
- **Reveal config file.** Overview rows can now reveal an existing configuration
  file in Finder, Explorer, or the platform file manager without opening or
  modifying it.
- **Relevance-aware config overview.** The overview no longer reports catalog
  targets for other operating systems or tools without discovered configuration
  as missing. Documented optional/alternate files are labeled `optional` instead
  of warning as missing, and a **Show all** audit control reveals every
  suppressed catalog target with its reason. Markdown and HTML exports follow
  the selected view and state how many targets were hidden.
- **Review Changes before every save.** The save dialog now shows the exact
  serialized document that will be written, including fallback rewrites, and
  warns when a structured save must rebuild the file.
- **External-change protection.** A config file that changed on disk after it
  was loaded, previewed, or confirmed produces a conflict instead of being
  silently overwritten. Deliberate overwrite re-opens Review Changes with a
  fresh preview and requires a second confirmation. A missing preview or a
  failed overwrite re-preview blocks the save, and deleting a loaded empty
  file is also a conflict.

### Changed
- **Native window geometry.** The window now uses the native windowing API for startup
  size, restored bounds, and close-time persistence. First launch uses 75% of the usable
  display, restored bounds are clamped to a connected display, and close normally waits
  for pending bounds writes to drain before returning, up to five seconds. If that
  bounded wait expires, close logs and proceeds without guaranteeing that the
  timed-out save persisted. macOS smoke passed; Windows/Linux smoke remains tracked in
  the windowing plan.
- **Lossless structured saves.** Saving rules or permissions preserves
  untouched setting values for JSON, JSONC, YAML, and TOML, and refuses
  shapes it cannot represent instead of dropping them. Formatting, comments,
  and layout may still change when a format requires a rebuild.
- **Cursor IDE settings are JSONC.** Cursor `settings.json` files may contain
  comments and trailing commas, matching VS Code's settings format.
- **Strict JSON stays strict.** Tools that require strict JSON reject comments
  and trailing commas; JSONC tools continue to accept them.
- **Interactive config overview.** The app now presents one grouped, action-first
  file overview instead of repeating a Markdown preview and a separate file list.
  Secret warnings appear only on the affected file rows.
- UI typeface is now Manrope (code and paths stay JetBrains Mono).

### Fixed
- **Overview permissions badge.** Dedicated Cursor Agent `.cursor/permissions.json`
  and Kiro `.kiro/settings/permissions.yaml` files now show the `permissions` badge
  in the overview report instead of `config`. General settings files that contain a
  permissions section remain `config`, and manually added copies are not inferred by
  filename.
- **Descriptor-based POSIX saves.** On macOS and Linux, config saves apply the
  destination mode directly on the open temporary file, closing the path-based
  mode window. The parent directory is fsynced after the atomic replace on a
  best-effort basis; if opening the parent is denied or the sync fails, the save
  still reports success, so directory-entry durability is not guaranteed.
- **Atomic, mode-preserving writes.** Config saves and backup restores replace
  files atomically and keep their permission bits, including read-only files.
- **Raw saves no longer discard external edits.** Raw edits are checked against
  the loaded file, and structured changes are merged onto the loaded document
  instead of overwriting the whole file.
- **Refused manual-path removal.** When preferences cannot be read, removing a
  manual path now reports the failure instead of silently clearing the editor,
  and a failed removal keeps the open draft and its sidebar selection rather
  than dropping them, unless a newer config has been opened meanwhile.
- **Dock icon on macOS source runs.** At launch the app pins its Dock tile to
  the bundled app icon when a full-size rendition (at least 512px) is available,
  and leaves the catalog icon unchanged when it is not.

## [0.2.0] - 2026-09-10

### Added
- **Fail-closed structured saves.** When a JSON/JSONC/YAML structured save cannot
  preserve the file in place, the app no longer silently rewrites the whole
  document. The save stops before writing anything (no write, no backup) and
  explains what would be lost, with **Edit raw instead** as the default and an
  explicit **Rewrite document** confirmation required to proceed.
- **Opt-in structured TOML editing.** TOML structured controls are read-only by
  default. Enabling them requires acknowledging that structured saves rebuild the
  file and discard comments, and the TOML fidelity warning stays visible whenever
  the opt-in is on. The banner also offers disabling again at any time.
  The choice persists across launches.
- **Formatting-fidelity disclosure.** Structured JSON, JSONC, YAML, and TOML
  editors now show a persistent accessible notice on opening. It explains that
  viewing does not modify the source file, identifies possible formatting loss,
  and points to raw content and Review Changes. TOML states that a structured save
  reconstructs the file and discards existing comments; JSON/JSONC/YAML warn about
  their possible whole-document rewrite fallback.
- **Claude Code permission help:** The read-only Claude Code permissions card now provides
  keyboard-accessible, plain-language explanations for its default mode and Allow, Ask, and
  Deny rule groups. The help describes stored configuration rather than predicting runtime
  matching, and the official documentation remains one click away.
- **Claude Code permission cards:** Recognized Claude Code `allow`, `ask`, and `deny`
  permission rules (plus the default mode) now appear in a read-only policy card with a link
  to the official permissions documentation. Unknown or malformed permission shapes remain
  available in the raw editor; this release does not change any permission values through the
  card. Settings without a policy show a safe empty state rather than the legacy flat
  permissions editor. If the documentation link cannot be opened, the app reports the failure
  without disrupting the editor.
- **Cursor Agent permissions card:** Recognized Cursor Agent `permissions.json` allowlists and
  auto-review instructions (`mcpAllowlist`, `terminalAllowlist`, `autoRun.allow_instructions`,
  and `autoRun.block_instructions`) now appear in a read-only policy card with plain-language
  help and a link to the official documentation. The card distinguishes a field that is omitted
  ("Not set.") from one explicitly set to an empty list ("No entries."), and states it shows this
  file's stored entries rather than Cursor's combined runtime policy. Unknown or malformed
  permission shapes remain available in the raw editor; the card never writes. Cursor
  files that use JSONC (comments or trailing commas) are parsed via the JSONC fallback,
  and the formatting-fidelity notice labels them as JSONC.
- **Opencode permissions card:** The `permission` block of a discovered `opencode.json`
  (a global action such as `"permission": "allow"`, or per-tool simple actions and
  granular `pattern → action` rules) now appears in a read-only policy card with
  plain-language help and a link to the official permissions documentation. The card
  states it shows this file's stored entries rather than Opencode's effective policy
  (which resolves last-match-wins with per-agent overrides and auto mode). Unknown or
  malformed permission shapes remain available in the raw editor; the card never writes.
  A config with no `permission` block shows a safe empty state.
- **Codex permissions card:** The permission block of a discovered `config.toml`
  (legacy `sandbox_mode`/`approval_policy` keys, the `default_permissions`
  selection, and named `[permissions.*]` profiles with filesystem and network
  rules) now appears in a read-only policy card with plain-language help and a
  link to the official permissions documentation. The card states it shows this
  file's stored entries rather than Codex's effective policy and cannot edit TOML
  structure. Unknown or malformed permission shapes remain available in the raw
  editor; the card never writes. A config with no permission block shows a safe
  empty state.
- **Adaptive desktop window sizing:** New macOS, Windows, and Linux windows now open
  centered at roughly 75% of the usable display, with a display-aware minimum so they
  remain usable without extending beyond smaller screens. After moving or resizing a
  normal window, its last usable bounds are restored on the next launch; minimized,
  maximized, and full-screen state is not restored. Disconnected-display bounds fall back
  safely to the adaptive layout.
- **Ecosystem Expansion (New Tools):** Added first-class support for Kilo, Cline, LM Studio, and GitHub Copilot. Their respective configuration and rules files are now auto-discovered across global and project levels. Nested LM Studio hub paths (`publisher/model`), Cline `.clinerules/` directories, and bounded recursive glob walks (match + visit caps, no symlink following; recursion only when the remaining pattern needs it) are included. Also discovers Kilo `.json` configs, Cline `~/Cline/Rules` only when `~/Documents/Cline/Rules` is absent, Copilot personal/repo `*.instructions.md` trees, and Copilot CLI files under `COPILOT_HOME` when set. Copilot editable settings discover `~/.copilot/settings.json` and `.github/copilot/settings.json` (plus local overrides); `config.json` remains as managed CLI state.
- **Shared AGENTS.md catalog entry:** Project-root `AGENTS.md` (and `~/.agents/AGENTS.md`) is discovered under **AGENTS.md (shared)** instead of being attributed to whichever single tool appeared first in the catalog. Docs list which tools load it.
- **Expanded configuration discovery:** Added auto-discovery and raw-text editing support for Antigravity's `GEMINI.md`, Codex's Starlark `.rules` files, and Devin's `.devin/rules/*.md`.
- **Tool Sidebar Refinement:** Cursor has been split into 'Cursor IDE' and 'Cursor Agent' to cleanly separate the IDE settings from the agent constraints. Antigravity has been split into 'Antigravity IDE', 'Antigravity App', and 'Antigravity CLI' to provide accurate file discovery for each distinct tool surface.

- **Corrupted-config recovery.** When a config file fails to parse, a recovery dialog
  offers: open the file in a raw text editor, view backups, skip, and (for manually-added
  files) remove. The app never auto-overwrites a corrupted on-disk file.
- **Position-accurate parse errors.** Parse failures now report the 1-based line and column
  for JSON, JSONC, YAML, and TOML (derived from the underlying parser exception).
- **JSONC fallback warning.** When a `.json` file contains comments or trailing commas and is
  silently treated as JSONC, a non-blocking banner informs the user.
- **Open Backups Folder** menu action in the sidebar that opens the app's
  timestamped backups directory in the platform file manager.

### Changed

- **Flutter, Dart, and macOS compatibility:** Upgraded to Flutter 3.47.1 and Dart
  3.13.1 as the minimum supported versions. Local macOS builds now require macOS 12
  (Monterey) or later; macOS 10.15 and 11 are no longer supported.
- **macOS local source builds:** Removed App Sandbox confinement so the app can
  discover, edit, and back up configurations in the real user home and project
  directories. The project does not publish a prebuilt macOS binary in this
  scope; a future binary-distribution path will require separate signing and
  notarization work. Existing sandbox-container preferences and in-app backup
  history are not migrated automatically, but original configuration files are
  unaffected.

### Fixed

- **Structured JSONC disclosure.** Review Changes now refreshes JSONC status
  from the current on-disk source before a structured save, including a file
  changed externally after it was opened.
- **Pending JSONC disclosure.** Review Changes now evaluates the edited raw
  buffer, so newly added JSONC comments or trailing commas are disclosed before
  a structured merge save.
- **JSONC fallback wording.** The parse banner now reports detected JSONC syntax
  without falsely promising that comments or trailing commas will survive a later save.
- **Formatting-fidelity documentation.** Project documentation now distinguishes
  source-preserving JSON/JSONC and YAML paths from their rewrite fallbacks, and
  accurately describes TOML structured serialization as lossy. The historical 0.1.0
  release entry remains unchanged.
- **Restore safety.** Restoring a backup now preserves the current on-disk file as a new
  backup first (the existing file is backed up before the snapshot is applied), and recreates
  a missing parent directory (for example after the live config folder was deleted), matching
  `BackupService.restoreBackup`.
- Manual-path removal now works for files also discovered via catalog auto-detection
  (dual-provenance). The sidebar Remove button appears for these files, and removing
  the manual entry keeps the catalog-backed entry instead of silently no-op'ing or
  re-detecting the file after refresh.
- Removing a manual-only configuration that has unsaved edits now asks for discard
  confirmation before clearing the editor (matching load/restore behavior); cancelling
  leaves both the editor and the manual-path preference unchanged.

## [0.1.0] - 2026-08-17

### Added

- Initial release of AgentsConfigHelper.
- **Config discovery** — auto-detects agent/IDE configuration files across 9 tools
  (Claude Code, Codex, Opencode, Paseo, Cursor, Kiro, Devin, Antigravity, Agy-ACP)
  on macOS, Windows, and Linux. Users can also add custom paths manually.
- **Structured config editing** — comment-preserving edits for JSON, JSONC, YAML, and
  TOML configuration files via AST-based string patching (`json_ast`, `yaml_edit`).
- **Instruction document editing** — raw text editing for Markdown/text files
  (`CLAUDE.md`, `AGENTS.md`, `.mdc` rules, etc.) with no reformatting.
- **Diff preview** — diff view before every write, with truncation at 20 lines and an
  expand control for large files.
- **Timestamped backup and restore** — automatic backup before every write, stored in
  a centralized app-support directory. Up to 10 snapshots per original path are
  retained (older ones pruned best-effort). One-click restore from the History &
  Backups view.
- **Cross-platform desktop UI** — Flutter/Dart application targeting macOS, Windows,
  and Linux with Riverpod state management, dark/light theme, and a sidebar-driven
  shell.
- **CI quality gates** — `dart format`, `flutter analyze --fatal-infos`, 80% minimum
  line coverage, `gitleaks` secret scan, `semgrep` SAST, and a 3-OS release build
  matrix.
