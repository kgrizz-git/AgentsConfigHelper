# Plan: Structured Configuration Roadmap

Last reviewed: 2026-11-30
Date: 2026-08-23
Author: maintainers
Status: active — Claude Code and Kiro read-only presentation shipped; structured editing and further schemas remain planned
Linked issue/PR: n/a
Research: [configuration structured-editing gap](../../docs/research/config-structured-editing-gap.md)

## Goal

Evolve the app from format-level editing into an understandable, safe configuration
manager without pretending that every JSON, YAML, or TOML file has the same semantics.
For each supported tool schema, present recognized settings as focused UI, keep
unrecognized content faithfully available in the raw editor, and only permit structured
edits after their write behavior is proven by fixtures and minimal-patch tests.

## Product decisions

- A **tool schema** is identified by tool, config target, and an explicitly supported
  structure—not merely by file extension or a field named `permissions`.
- The generic parser remains responsible for syntax and retaining the original document.
  A schema adapter may interpret a known portion of its decoded settings, but it must not
  discard unknown keys, ordering, or raw content.
- The first presentation for a new schema is read-only. A structured card does not make a
  file editable; the existing raw editor remains the escape hatch for every file.
- A schema editor must fail closed: if the document shape, source AST, or patch cannot be
  proven safe, suppress structured editing and direct the user to the raw editor. Never
  silently fall back to a whole-document rewrite for a schema-aware edit.
- Plain-language help is reviewed, versioned schema metadata with an owning tool's
  authoritative documentation URL. It must label unknown settings as unclassified rather
  than infer meaning from a name.
- Synthetic and sanitized fixtures are the only committed examples. They contain neither
  secrets nor token-shaped placeholders. See [Safe Testing Foundation](safe-testing-foundation.md).

## Architecture boundary

Introduce a small pure-Dart schema-presentation layer between `ToolConfig.rawSettings` and
Flutter widgets. It should return an immutable presentation model containing:

| Concern | Contract |
| --- | --- |
| Schema identity | Tool ID, exact target/format, supported revision or shape contract. |
| Recognized data | Typed, read-only fields extracted only after validating their full claimed subtree. |
| Help metadata | Display label, plain-language explanation, and authoritative documentation URL. |
| Eligibility | Explicit reason when a card or future structured edit is unavailable. |
| Raw fidelity | Original content and unrecognized settings remain untouched and accessible. |

Do not put tool-specific conditionals throughout `ConfigEditor`, or extend `ToolConfig`
with a union of every vendor's settings. Widgets render a presentation model; adapters own
schema recognition; a later patcher owns writes.

## Delivery sequence

### Phase 0 — contracts and fixture baseline

- [ ] Record the authoritative source, target path, accepted shape, and non-goals for each
      proposed schema before implementing it.
- [x] Establish shared adapter/presentation interfaces with no Flutter dependencies and a
      single registry/selection point. **Delivered by the
      [policy-card adapter registry plan](../archive/policy-card-adapter-registry.md)**
      (merged via PR #41): `PolicyCardAdapter` interface
      + `PolicyCardRegistry` (pure Dart) and a Flutter-side `PolicyCardWidgetRegistry`;
      `ConfigEditor` renders cards through the registries with no tool branches. Done: the
      first non-Claude consumer (Cursor, Phase 4A) is registered and renders via the shared
      seam.
- [ ] Add token-free fixtures for recognized, malformed, unsupported-nested, and
      comments/formatting-preservation cases. Document sanitized-regression-fixture intake
      in the safe-testing plan.
- [ ] Preserve an explicit raw-editor fallback in all tests and UX states.

### Phase 0.5 — formatting-fidelity disclosure (complete; archived 2026-09-07)

The detailed implementation plan, acceptance criteria, and open safety decisions
are in [Formatting Fidelity Disclosure](../archive/formatting-fidelity-disclosure.md). That
focused plan was authoritative for this phase; the summary below remains the parent
roadmap decision record.

Viewing a file never changes it. Saving through a structured path is different: the
current parser can preserve original text only on some paths. The editor must make
that distinction obvious *when the file is opened*, not only after the user has made
an edit or opened the review dialog.

#### Verified current baseline (2026-08-27)

| Format/path | Current behavior | User-facing implication |
| --- | --- | --- |
| Raw Markdown/text and a raw-only save with no independent structured edits | Writes the text supplied by the user; no parser serialization occurs. | No format-conversion warning is needed. |
| JSON/JSONC supported flat-field patch | `JsonConfigParser` patches known `rules`/flat `permissions` nodes using source offsets. | Comments, trailing commas, and unrelated formatting are retained on the successful patch path. |
| JSON/JSONC fallback | A failed or unsupported patch silently falls back to full JSON reserialization. | JSONC comments and formatting can be lost; strict JSON has no comments but can still be reformatted. |
| YAML supported update | `YamlEditor` updates a parsed map in place. | Existing comments and formatting are retained on the supported path. |
| YAML fallback | A failed in-place update builds a fresh YAML document. | Comments and formatting can be lost. |
| TOML structured save | `TomlConfigParser` always reconstructs a TOML document from a map. | Comments, whitespace, ordering, and layout can be lost or reformatted on every structured save. |

This means **TOML is the only unconditionally lossy structured-save format today**.
JSONC is not inherently lossy—the supported AST patch preserves comments—but it is
not a guarantee because its current fallback rewrites the document. YAML has the
same conditional fallback risk. The existing TOML notice appears only in the
review dialog after a structured edit; that is insufficient. See
[`ADR-001`](../../docs/adr/ADR-001-toml-comment-preservation.md) and the parser
tests for the baseline evidence.

#### Implementation contract

- [x] Introduce a small, immutable fidelity assessment owned by the serialization
      layer—not tool-specific cards. Its user-facing model separates direct raw
      writes from parser serialization and assigns `none`, `caution`, or `warning`
      risk. This reconciles the four write capabilities: only direct raw writes are
      certified as preserving; JSON/JSONC/YAML advertise a possible rewrite fallback
      rather than a pre-save "supported preservation" promise; TOML is an
      unconditional structured rewrite. It must account for actual parsed content
      (for example JSONC syntax in a `.json` file), not only the filename extension.
- [x] Render a persistent, screen-reader-accessible notice at the top of
      `ConfigEditor`, before structured controls and raw content, for every file
      with a possible or unconditional lossy structured-save path. State plainly
      that viewing is safe; identify which action can reformat the file; point to
      raw content and diff review; and do not rely on colour or the later review
      dialog alone. TOML wording must say that a structured save can discard
      comments and formatting. JSONC/YAML wording must say preservation applies
      only when the safe in-place path succeeds and must never promise otherwise.
- [x] Keep the existing review-dialog notice as a last confirmation, but derive it
      from the same assessment so its language cannot disagree with the opening
      notice. Do not show a format-loss notice for a raw-only Markdown/text file.
- [x] Test the notice on initial display for TOML, parsed JSONC, and YAML; test the
      no-notice raw-text case; test keyboard/screen-reader semantics; and retain
      byte-for-byte no-save/view tests. Add parser/service tests that exercise the
      advertised preservation and fallback classifications.
- [x] Decide and document the fallback policy before enabling any additional
      structured write path. Decided and shipped: a failed JSONC/YAML patch fails
      closed (save blocked, no write/backup) unless the user explicitly chooses
      "Rewrite document"; TOML structured editing is opt-in, default off. Recorded
      in ADR-001. See the archived
      [formatting-fidelity disclosure plan](../archive/formatting-fidelity-disclosure.md).

#### Open questions / research remaining

1. Can `yaml_edit` preserve comments, anchors, aliases, block scalars, and comments
   adjacent to every proposed schema subtree, or should those shapes be classified
   as raw-editor-only before a save is offered? Create fixtures before relying on
   its current broad success-path claim.
2. Should a user explicitly be able to approve a lossy generic TOML save, or should
   the generic TOML structured controls be read-only until an AST-aware TOML patcher
   exists? The current app warns but permits the save; this is a product-safety
   decision, not an implementation detail.
3. How should an externally changed file be handled between opening the editor and
   saving it? The fidelity assessment must describe the bytes actually supplied to
   `ConfigService`, not make a stale promise about a replaced on-disk file.

### Phase 1 — Claude Code permission cards (read-only, complete)

The completed first slice is documented in the archived
[Claude permissions vertical-slice plan](../archive/claude-permissions-vertical-slice.md).
It is deliberately limited to Claude Code's `permissions.defaultMode` and `allow`/`ask`/
`deny` string arrays in user and project `settings.json` files.

Exit criteria:

- the card renders only a validated Claude subtree;
- unfamiliar or malformed forms remain raw-editor-first without data loss;
- no structured write path is added; and
- pure-Dart, parser/fixture, and widget tests pass.

### Phase 2 — Claude structured editing, only after proof

- [ ] Design an AST-aware patcher for the exact Phase 1 subtree; it may replace only the
      intended value nodes, preserving comments, ordering, and unrelated formatting.
- [ ] Prove byte-for-byte equality when no structured changes are made and a small,
      reviewable diff when one supported value changes.
- [ ] Add diff-preview, backup, restore, cancellation, and failed-write coverage for the
      structured path.
- [ ] Block editing for missing/ambiguous nodes or patch failures; offer the raw editor
      rather than full-document reserialization.
- [ ] Reassess the public UX after the read-only slice before enabling mutation.

### Phase 3 — reviewed help and documentation links (Claude Code complete)

- [x] Attach plain-language explanations and official Claude Code links to the Phase 1
      metadata, including a clear statement that the app displays configuration rather than
      determining the tool's runtime decision.
- [x] Provide accessible help affordances (keyboard reachable, tooltip/description not
      hover-only) and link-opening tests.
- [x] Establish metadata review/versioning conventions before copying help to another tool:
      keep reviewed help in the pure-Dart schema layer, cite the primary documentation in
      `docs/supported-tools.md`, and preserve a raw-editor-first fallback for unknown shapes.

### Phase 4 — expand one schema at a time

Prioritize only after a fixture and primary-source review. Each schema ships as a
**read-only** presentation slice first; structured **editing** for a schema is a
separate decision gated by that format's lossless/minimal-patch story (see
"Before a schema is marked editable" under Validation below). In particular, TOML
structured saves are unconditionally lossy today (see ADR-001), so Codex
*editing* waits for an AST-preserving TOML edit strategy — but a read-only Codex
card needs no write path and is not blocked by it.

A likely later progression is:

1. [x] Opencode's per-tool allow/ask/deny maps, as a distinct nested-map adapter (implemented 2026-09-08; shared-interface box stays done).
2. [x] Codex TOML permission profiles as a read-only card (implemented 2026-09-10; shared-interface box stays done). No TOML write path; Codex editing stays gated on the AST-preserving TOML strategy (item 4).
3. [ ] Kiro's YAML capability model and Devin's scope-based model.
   - [x] Kiro's YAML capability model as a read-only card (implemented 2026-11-28;
         [archived plan](../archive/kiro-permissions-card.md)).
   - [ ] Devin's scope-based model.
4. Codex structured editing, only after an AST-preserving TOML edit strategy exists.

Each schema gets its own acceptance contract, fixtures, raw fallback, and focused plan or
plan section. Do not add a schema merely because the generic parser can decode it.

#### Phase 4A — Cursor Agent permissions card (read-only, implemented 2026-09-07)

**Goal:** Show the validated contents of a catalog-discovered Cursor Agent
`permissions.json` as one read-only policy card while preserving the raw editor as
the source of truth. This is a presentation slice only: it must not calculate the
effective Cursor permission policy or write a Cursor file.

**Primary evidence reviewed 2026-08-27, re-checked 2026-09-07:** Cursor's
[permissions.json reference](https://cursor.com/docs/reference/permissions) documents
the user path `~/.cursor/permissions.json`, project path
`<workspace>/.cursor/permissions.json`, JSONC support, and these optional fields:

| Stored field | Accepted display shape | Card meaning |
| --- | --- | --- |
| `mcpAllowlist` | `string[]` | MCP `server:tool` patterns declared in this file. |
| `terminalAllowlist` | `string[]` | Terminal command/prefix patterns declared in this file. |
| `autoRun.allow_instructions` | `string[]` | Natural-language guidance that leans Auto-review toward allowing calls. |
| `autoRun.block_instructions` | `string[]` | Natural-language guidance that leans Auto-review toward prompting. |

All four fields are optional. Unknown top-level or `autoRun` sibling keys remain
unclassified and available in raw content. The card must say that it displays this
file's stored entries, not runtime decisions: user and project files are combined by
Cursor at runtime, and team-admin or in-app settings can take precedence. It must not
encode reports of version-specific Cursor behavior as product truth.

##### Scope and acceptance contract

- [x] Complete Phase 0's shared pure-Dart presentation/selection interface first;
      register the Claude and Cursor adapters in one selection point without adding
      tool branches throughout `ConfigEditor`. Done — `ConfigEditor` is unchanged.
- [x] Apply only to catalog-discovered `ToolId.cursor` structured targets at the two
      documented paths, never a manual path that merely has a matching JSON shape
      (the adapter also guards the path-component boundary, rejecting near-misses
      like `workspace.cursor/permissions.json`).
      Update catalog/docs format metadata to reflect that Cursor accepts JSONC even
      though the filename is `permissions.json`; the fidelity notice must follow
      parsed content rather than that filename (done — `docs/supported-tools.md`).
- [x] Treat a present recognized field with a non-list or a non-string entry as an
      unsupported subtree and show raw-editor-first rather than imitating Cursor's
      silent dropping of malformed entries. Unknown keys alone do not suppress an
      otherwise valid card. An empty object and omitted fields are valid empty
      policy states; the card distinguishes an omitted field from an explicit `[]`.
- [x] Give each displayed field reviewed, plain-language help and a link to the
      primary reference. Explain matching and precedence only at the level the
      source documents; do not claim the app can determine whether a future action
      will run without approval.
- [x] Add token-free user and project fixtures, including a JSONC fixture with
      comments/trailing commas, plus malformed recognized fields, unsupported
      nested shapes, unknown siblings, and an empty policy. Test the adapter,
      selection registry, card, fallback, help/link failure, and that opening or
      interacting with a read-only card never saves or changes bytes.
- [x] Run the standard format, analysis, test, and internal-link gates. Update
      `docs/supported-tools.md`, this roadmap, and `CHANGELOG.md` only when the
      card is user-visible; keep the `TO_DO.md` entry open until the complete slice
      is validated.

##### Research complete for planning; open implementation questions

Resolved during implementation (2026-09-07):

1. The official reference says user/project files are combined at runtime and settings
   are re-read on change. The card avoids computing an effective policy and states it
   shows this file's stored entries only, so the version-specific desktop
   inconsistency reports do not affect read-only presentation. The primary reference was
   re-checked 2026-09-07 and confirms the two paths, the four optional fields, JSONC,
   that unknown keys are ignored, that non-string array entries are silently dropped
   (which is why this app shows malformed recognized fields raw-editor-first), and that
   per-user and per-repo files are concatenated; the review date is retained in
   `docs/supported-tools.md`.
2. The first view shows **all four documented fields** (`mcpAllowlist`,
   `terminalAllowlist`, `autoRun.allow_instructions`, `autoRun.block_instructions`);
   `autoRun` was not split into a later card. The card additionally distinguishes an
   omitted field ("Not set.") from an explicit `[]` ("No entries.").
3. The JSONC relationship is handled by the existing `FidelityAssessor`: its `_jsonLabel`
   labels by parsed content (`parsedAsJsonc`) and the `.jsonc` suffix, not the filename,
   so a `.json` Cursor file that parses as JSONC opens with a "JSONC" notice. A fixtures
   test asserts this. This phase adds no write control.

#### Phase 4 follow-up — permissions-kind classification (implemented 2026-12-01)

- [x] Classify dedicated Cursor Agent `.cursor/permissions.json` and Kiro
      `.kiro/settings/permissions.yaml` catalog targets as `permissions` in the overview
      report via catalog-owned `ConfigTarget.isPermissions` metadata propagated through
      matching and discovery. Composite settings files remain `config`, and unmatched
      manual paths are not inferred by basename or content. See the
      [archived plan](../archive/permissions-kind-classification.md).

### Phase 5 — regression and platform confidence

- [ ] Complete the remaining safe-testing regression work: default-mode startup coverage,
      an unsupported nested-structure raw-editor fixture, and documented sanitized-fixture
      intake.
- [ ] Keep the macOS `--test-root` smoke as the manual end-to-end proof for read/write
      behavior; do not wait for Linux or Windows work to deliver macOS schema slices.
- [ ] Plan platform-native Linux/Windows containment before enabling test-root there.
- [ ] Periodically run the supported-schema fixture matrix through parsing, rendering,
      patching (where enabled), diff, backup, and restore tests.

## Non-goals

- A universal settings form, arbitrary JSON-path editor, or automatic semantic inference.
- Editing Markdown rules or raw instruction documents as structured permission schemas.
- Sending configuration content to an AI service to generate explanations.
- Replacing the raw editor, diff preview, or backup-before-write safety model.
- Linux/Windows test-root implementation; that remains in the safe-testing roadmap.

## Validation and completion

Every implementation slice must run:

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
python3 ci/scripts/check_doc_links.py --internal-only --catalog-strict
```

Before a schema is marked editable, additionally require fixture tests showing unchanged
files preserve exact bytes, supported changes create a minimal patch, unsupported shapes
cannot enter the structured write path, and backup/restore plus diff review work end to end.

Archive this roadmap only after the delivery sequence is either completed or split into
durable successor plans; retain completed checklist items as history.
