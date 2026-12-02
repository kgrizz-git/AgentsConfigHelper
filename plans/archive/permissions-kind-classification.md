# Plan: Permissions-Kind Classification for the Overview Report

Last reviewed: 2026-12-01
Date: 2026-11-30
Author: maintainers
Status: implemented and archived 2026-12-01 — catalog-owned permissions classification shipped
Linked issue/PR: #95 (plan), #96 (implementation)
Parent roadmap: [Structured Configuration Roadmap](../active/structured-configuration-roadmap.md)
Research: [configuration structured-editing gap](../../docs/research/config-structured-editing-gap.md)

## Outcome

Make the overview report's existing `permissions` badge truthful. Dedicated,
catalog-known permission files should render as `permissions`; general settings files
that merely contain a permissions subtree must remain `config`. The classification must
come from reviewed per-tool catalog evidence, not from a filename or extension guess.

This is a metadata and report-model slice. It reads no file contents, changes no parser,
adds no policy-card behavior, and does not calculate any tool's effective permissions.

## Why this slice

The report already defines `OverviewKind.permissions` and renders a permissions badge in
Markdown, HTML, and the in-app overview. Nothing produces that value today:

- `_kindFromSourceKind` maps `ConfigSourceKind.structuredConfig` to `config` and
  `ConfigSourceKind.instructionDocument` to `rules`.
- `ConfigTarget`, `RegistryMatchResult`, and `DiscoveredConfig` carry no signal for a
  dedicated permission file.
- Therefore Cursor Agent `.cursor/permissions.json` and Kiro
  `.kiro/settings/permissions.yaml` currently appear as `config`.

This was raised by Greptile on PR #52 and deferred because a correct fix needed
catalog-owned evidence per tool rather than a basename special case. The Cursor and Kiro
read-only permission cards now establish which targets are dedicated permission files.
The deferred item is ready to become a narrow, testable slice.

## Scope

### In scope

- Add one explicit catalog-owned flag for dedicated permission files.
- Mark only the reviewed dedicated permission targets:
  - Cursor Agent user `~/.cursor/permissions.json`.
  - Cursor Agent project `.cursor/permissions.json`.
  - Kiro user `~/.kiro/settings/permissions.yaml`.
- Propagate the flag through path matching, discovery, `DiscoveredConfig`, and the
  overview report model.
- Classify present and absent catalog rows as `permissions`.
- Preserve classification through the existing discovery dedupe/provenance merge.
- Add a defaulted catalog-injection seam to `DiscoveryService` so the actual glob
  construction path can be tested with a synthetic permission target; production
  behavior continues to use the static registry catalog.
- Add model, catalog, matching, discovery, report, and screen tests.
- Update the supported-tools detection note, both changelogs, the focused `TO_DO.md`
  entry, and the parent roadmap record at implementation time.

### Out of scope

- Parsing file contents to discover permissions, or inspecting permission subtrees.
- Classifying composite settings files as permissions just because they contain a
  `permissions` key (for example Claude settings, Codex `config.toml`, Opencode config,
  Devin config, Antigravity settings, or Kilo config).
- Computing effective policy, precedence, or tool behavior.
- New cards, card changes, editing, or write paths.
- New discovery targets or new tool support.
- Filename, extension, directory-name, or basename guessing for manual files.
- New overview UI, badge styling, filters, sorting, or export formats. The existing
  `permissions` badge and CSS are reused unchanged.
- Generalizing to other semantic roles such as MCP or secrets; this slice adds only the
  missing `permissions` signal.

## Current-state baseline (2026-11-30)

- `OverviewKind` has `config`, `permissions`, `rules`, and `other`; only `config` and
  `rules` are produced.
- `lib/models/tool_descriptor.dart` defines `ConfigTarget` with `relativePath`, `format`,
  `scope`, `kind`, `platform`, and `optional`. It has no permission-file metadata.
- `lib/catalog/registry_path_matching.dart` returns a `RegistryMatchResult` with
  `scope`, `format`, `sourceLabel`, `kind`, and `descriptor`, but no permission signal.
- `lib/models/discovered_config.dart` carries `kind` and `format`; its `fromPath`,
  `copyWith`, and equality props do not include permission classification.
- `lib/services/discovery_service.dart` builds exact, glob, and manual entries from
  catalog targets/matches and merges duplicate provenance. It reads
  `ToolDescriptorRegistry.catalog` directly, so tests cannot currently exercise a
  synthetic glob permission target through the real discovery walk.
- `lib/reports/config_overview_report.dart` derives `OverviewKind` from
  `ConfigSourceKind` for both present discovered entries and absent catalog targets.
- The catalog contains exactly the following dedicated permission targets:
  - Cursor Agent user `.cursor/permissions.json` (JSONC).
  - Cursor Agent project `.cursor/permissions.json` (JSONC).
  - Kiro user `.kiro/settings/permissions.yaml` (YAML).
- Other registered targets are general configuration or instruction sources even when
  their contents include a permissions section.

## Design

### Catalog-owned signal

Add `bool isPermissions` to `ConfigTarget`, defaulting to `false`. It is true **only**
for a target that is itself a dedicated permissions file, as evidenced by the owning
tool's documentation and the existing read-only card review.

Add the same field to:

- `RegistryMatchResult` — populated from the matched catalog target; `false` for the
  unmatched manual fallback.
- `DiscoveredConfig` — added to the constructor and equality props, default `false` for
  existing direct constructors and fixtures. `fromPath` gains an explicit
  `bool isPermissions = false` parameter; it cannot infer this from `descriptor`.
  `DiscoveryService` forwards `target.isPermissions` for exact/glob entries and
  `match.isPermissions` for manual entries.

Keep `DiscoveredConfig.id` derived from `kind` + the normalized path; do not add
`isPermissions` to the id. `RegistryMatchResult` is not `Equatable` and needs no
equality change.

This is deliberately a catalog metadata flag rather than a new `ConfigSourceKind`:

- `ConfigSourceKind` answers whether the source is a structured config or an instruction
  document, and schema adapters use it for eligibility. Permission files are still
  structured configs and must continue to reach their existing cards.
- The report needs one additional semantic fact that is independent of parser/source
  kind. A narrow flag matches the existing `optional` catalog-metadata style and avoids
  changing parser or adapter behavior.
- If a future target needs another semantic role, generalize the metadata then; do not
  add a second boolean silently.

The flag is per-tool evidence: only the catalog target definition can set it. It is not
inferred from a filename, directory, or file content.

### Catalog matrix

| Tool | Target | `isPermissions` | Evidence |
| --- | --- | --- | --- |
| Cursor Agent | user `.cursor/permissions.json` | `true` | Cursor permissions reference; read-only card |
| Cursor Agent | project `.cursor/permissions.json` | `true` | Cursor permissions reference; read-only card |
| Kiro | user `.kiro/settings/permissions.yaml` | `true` | Kiro permissions reference; read-only card |
| All other current targets | — | `false` | General config, settings, or instruction source |

A catalog invariant test must lock this explicit set so a future target cannot acquire a
permissions badge accidentally. Adding a new dedicated permission target requires
updating the catalog and the evidence test together.

Excluded by design, and worth naming in the invariant test comment:

- Kiro workspace `~/.kiro/workspace-roots/<hash>/permissions.yaml` is a documented
  dedicated permission file but is **not** a registered discovery target. This slice
  does not add discovery targets; a manually added copy that does not resolve to a
  catalog target remains `config`.
- GitHub Copilot `permissions-config.json` is auto-managed application state, not a
  registered user-editable target.
- Cursor `cli-config.json` is documented but not registered, and is not a permission
  file. Cursor `.cursor/settings.json` and Cursor IDE `settings.json` are composite
  settings and remain `config`.

### Propagation

1. `ConfigTarget.isPermissions` is the source of truth.
2. Exact user/project discovery copies it into `DiscoveredConfig`.
3. Glob discovery copies it from the target into each matched `DiscoveredConfig`.
4. Manual paths copy it from `RegistryMatchResult`; a path that does not resolve to a
   catalog target stays `false`, even if its basename is `permissions.json`.
5. `DiscoveredConfig.fromPath`, `copyWith`, equality props, and the discovery dedupe
   merge preserve it. In `addIfValid`, pass
   `isPermissions: existing.isPermissions || config.isPermissions`: catalog evidence
   upgrades a manual duplicate and is never downgraded. The merge still keeps the
   first-match `kind`, `format`, `descriptor`, and `scope`; that is safe here because
   catalog discovery runs before manual paths and the permission targets are structured
   configs.
6. The report maps `isPermissions == true` to `OverviewKind.permissions`; otherwise it
   retains the existing `ConfigSourceKind` mapping.

The report must classify both present and absent catalog rows:

- present discovered row: use `DiscoveredConfig.isPermissions`;
- absent target row: use `ConfigTarget.isPermissions`;
- manual row: use the matched `DiscoveredConfig.isPermissions`;
- descriptor-less manual row: remains `config`/`rules` by source kind.

No content is read to classify a row. A missing file can still be correctly labeled
because its catalog target declares the role.

### Testability seam

`DiscoveryService` currently reads the static registry in both its user-target and
project-target loops. Add a defaulted `List<ToolDescriptor> catalog` (or equivalent
injected catalog) parameter that defaults to `ToolDescriptorRegistry.catalog`, and use
that field in both loops. Production callers and test-root behavior keep the same
catalog; tests can inject one synthetic glob permission target to drive
`_enumerateGlobTarget` through the real discovery walk. Do not add a production glob
target merely to make the test possible.

### Report mapping

Keep `_kindFromSourceKind` as the fallback. Add one small helper equivalent to:

```dart
OverviewKind _overviewKind(ConfigSourceKind kind, {required bool isPermissions}) {
  return isPermissions ? OverviewKind.permissions : _kindFromSourceKind(kind);
}
```

Check `isPermissions` first so the explicit catalog signal wins; the registry invariant
still rejects Markdown/text permission targets. Use the helper from both
`_entryFromDiscovered` and `_absentEntry`. `ConfigOverviewEntry.kind` remains the
presentation field; no consumer needs a new field.

### Deliberate boundaries

- A settings file with a `permissions` subtree is not a permission file. Claude
  `settings.json`, Codex `config.toml`, Opencode `opencode.json`, Devin `config.json`,
  Antigravity `settings.json`, and Kilo config stay `config`.
- The report still lists metadata only; it does not parse the permission file or show
  values.
- The policy cards remain authoritative for displaying stored permission content. This
  plan only fixes the file-kind badge.
- Manual paths use catalog evidence only when `RegistryPathMatching.matchPath` resolves
  a catalog target. A user-added copy at an arbitrary path has no per-tool evidence and
  stays `config`; this is intentional rather than a basename heuristic.
- A manual path that resolves to a catalog permission target can show the report's
  `permissions` badge without earning a policy card, because the adapters still require
  `fromCatalog`. That is existing adapter conservatism, not a report bug; keep report
  classification and card eligibility separate.
- `DiscoveredConfig.id` stays `kind` + normalized path. The new flag must not destabilize
  selection identity.

## Test strategy

### Model and catalog

- `ConfigTarget` default is false and equality includes the flag.
- `DiscoveredConfig.fromPath` defaults false, accepts true, `copyWith` preserves or
  updates it, and equality distinguishes it.
- Catalog test asserts the exact three targets with `isPermissions == true` and that
  every other target is false.
- Registry invariant test permits structured formats for permission targets and rejects
  Markdown/text permission targets.

### Matching and discovery

- `matchPath` returns true for Cursor user/project and Kiro user catalog matches.
- `matchPath` returns false for the unmatched manual fallback and for
  supported-extension near-miss paths (wrong directory, wrong basename, nested
  lookalikes). An unsupported-extension near miss such as `.cursor/permissions.json.bak`
  throws `ValidationException`; assert that exception rather than expecting a false
  result.
- `DiscoveryService` preserves the flag for exact user/project targets.
- Exercise the real glob construction path by injecting a synthetic catalog containing a
  glob target marked `isPermissions: true`, running `DiscoveryService` against a temporary
  project tree, and asserting the matched item carries the flag. Also assert existing
  glob-discovered non-permission entries remain false.
- A manual path that resolves to a catalog target gets the flag; the same basename
  outside a catalog target does not.
- A duplicate catalog/manual path yields one discovered item with the flag preserved.
- Existing non-permission discovery results remain false.
- A manual-only catalog match can show the report badge while the policy card remains
  unavailable; pin that separation.

### Report and UI

- `buildOverviewModel` labels present Cursor/Kiro permission rows `permissions`.
- An absent dedicated permission target is labeled `permissions` and still retains its
  existing missing/optional relevance marker.
- Composite settings files with permissions subtrees remain `config`.
- A descriptor-less manual `permissions.json` path remains `config` when unmatched.
- Markdown and HTML builders emit `**permissions**` and `badge-permissions`
  respectively.
- The overview screen renders the existing permissions badge for a permission entry.
- Extend the synthetic catalog and `found(...)` helper in
  `test/reports/config_overview_report_test.dart` with a present Kiro user
  `.kiro/settings/permissions.yaml` row and an absent Cursor user
  `.cursor/permissions.json` target. Cursor is already configured by its discovered rule,
  so the absent row stays `expectedMissing` and secret-bearing; avoid an absent Cursor
  project target because it fans out per project root, and avoid an absent Kiro target
  because it would be `notConfigured` without another Kiro discovery. Hand-edit both
  checked-in snapshots (`test/fixtures/config_overview_expected.md` and `.html`); there
  is no regeneration tool. The `badge-permissions` CSS already exists.
- Run the full suite; the Cursor and Kiro policy-card tests, selection order, and raw
  fallback must be unchanged.

## Docs and metadata

- Add a short note under **Detection and Registry** in `docs/supported-tools.md`:
  dedicated permission files are identified by catalog evidence; composite settings
  files that contain a permissions subtree remain `config`; manual paths require a
  catalog match. Do not infer from basename.
- Update `CHANGELOG.md` with the user-visible overview-report badge fix.
- Update `CHANGELOG.dev.md` with the catalog field, propagation, and test changes.
- Bump `VERSION` and `pubspec.yaml` together for the user-visible report behavior
  (PATCH, per `policies/changelog-conventions.md`), keeping the build number current.
- Keep the focused `TO_DO.md` entry open, linked to this plan, until implementation,
  validation, review, and changelog follow-through are complete.
- At implementation completion, add the cross-schema item under Phase 4's follow-up
  area in `plans/active/structured-configuration-roadmap.md` (before the
  validation/completion section). Do not check the Kiro/Devin schema boxes or mark any
  schema complete.
- Completion and archival follow the checklist below; the final archival commit must not
  leave a stale plan status or a link that only resolves from `plans/active/`.

## Validation and gates

Every implementation change must pass:

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
python3 ci/scripts/check_doc_links.py --internal-only --catalog-strict
```

No analyzer, lint, or check suppressions. The full test suite includes the existing
report goldens, discovery provenance tests, and all policy-card tests.

## Acceptance criteria

- [x] Exactly Cursor Agent's user and project `.cursor/permissions.json` targets and
      Kiro's user `.kiro/settings/permissions.yaml` target are marked as dedicated
      permission files in the catalog.
- [x] The flag is propagated through `RegistryMatchResult`, discovery, and
      `DiscoveredConfig`, including exact, glob, manual, dedupe, `copyWith`, and equality
      paths.
- [x] Glob propagation is exercised through the real `DiscoveryService` walk using an
      injected synthetic catalog, not only through path matching.
- [x] Present and absent catalog rows for those targets render the existing
      `permissions` badge; their formats, scopes, paths, secret warnings, and relevance
      markers are unchanged.
- [x] Composite settings files with a permissions subtree remain `config`, and an
      unmatched manual `permissions.json`-named file does not become `permissions`.
- [x] No file contents are read, no policy card behavior changes, and no write path is
      added.
- [x] Model, catalog, matching, discovery, report, golden, and screen tests pass.
- [x] Docs, changelogs, roadmap follow-up, `VERSION`, `pubspec.yaml`, and `TO_DO.md` are
      updated.
- [x] The final archival commit updates the plan status and parent link, links the
      roadmap item to the archived plan, removes the focused `TO_DO.md` entry, and
      re-runs the docs-link gate after the move.
- [x] Format, analyze, full tests, and docs-link pass locally; PR #96 CI is tracked on
      the implementation PR. The plan was cleared by the requested reviewers.

## Implementation steps

1. Re-check the current catalog targets and Cursor/Kiro primary documentation; record
   any drift before coding.
2. Add the catalog metadata, the defaulted `DiscoveryService` catalog injection seam,
   and model propagation with unit tests.
3. Update the report mapping and add present/absent/manual/composite regression tests,
   including a real glob-discovery test through the injected catalog.
4. Update the report golden fixture and overview-screen coverage.
5. Update docs, both changelogs, the parent roadmap follow-up, `VERSION`, `pubspec.yaml`,
   and `TO_DO.md`.
6. Run the complete validation gates and open the implementation PR.
7. After validation, review, and follow-through, complete the archival checklist below
   in the final pre-merge commit. Do not archive on `main` after merge.

## Completion and archival

Completed and archived 2026-12-01 in PR #96. The final feature-branch commit:

- recorded the implementation evidence below and updated `Last reviewed`,
  `Linked issue/PR`, `Status`, and the `Parent roadmap` link for the archived location;
- added the Phase 4 follow-up roadmap item linking this archived plan without checking
  any schema completion box;
- removed the focused `TO_DO.md` entry and moved this plan from `plans/active/` to
  `plans/archive/`;
- re-ran the docs-link gate and normal validation after the move. The parent roadmap
  remains active; this plan was not archived directly on `main`.

## Implementation record

- Implemented in PR #96. Added catalog-owned `isPermissions` metadata to `ConfigTarget`,
  `RegistryMatchResult`, and `DiscoveredConfig`; marked only the three reviewed
  Cursor/Kiro dedicated permission targets; propagated the flag through exact, glob,
  manual, and dedupe discovery; and mapped it to `OverviewKind.permissions` for present
  and absent overview rows.
- Added a defaulted `DiscoveryService` catalog injection seam used for scanning, glob,
  and manual matching, so the real glob walk and manual resolution are covered with a
  synthetic permission target. Added model, catalog, matching, discovery,
  report/snapshot, staging-fixture, and overview-screen tests.
- Preserved composite settings files as `config`; no content parsing, policy-card
  changes, or write path was added. `DiscoveredConfig.copyWith` clears path- or
  source-kind-bound classification when either changes unless a new classification is
  supplied.
- Local validation on the final implementation head: `dart format --output=none
  --set-exit-if-changed .`, `flutter analyze --fatal-infos`, `flutter test`
  (710 tests), docs-link, and pre-commit hooks passed. Pre-push and CI run when the
  implementation PR is pushed and were not run for the unpushed review commits.

## Risks and decisions

- **Composite files.** The main classification risk is marking a settings file as a
  permission file just because it contains a permissions key. The catalog flag avoids
  that; tests keep Claude, Codex, Opencode, Devin, Antigravity, and Kilo rows as
  `config`.
- **Manual paths.** Matching by basename would misclassify arbitrary copies. Manual
  paths therefore receive the flag only from a resolved catalog target; unmatched
  copies remain `config`.
- **Dedupe.** Discovery merges provenance for a path discovered both from the catalog
  and manually. The merge must not downgrade catalog evidence; test one duplicate path.
- **Source-kind conflation.** Do not add a `permissions` value to `ConfigSourceKind` for
  this slice. Permission files remain structured configs for parser and card
  eligibility; this is report metadata only.
- **No content access.** The report must not open permission files. Classification is
  metadata and works for absent paths.
- **Catalog drift.** The invariant test is the guard against a future target silently
  acquiring or losing a permission badge.
- **Catalog injection.** The new `DiscoveryService` parameter must default to
  `ToolDescriptorRegistry.catalog` and preserve production/test-root behavior; it exists
  so the real glob walk can be tested with a synthetic permission target.

## Resolved questions

1. **Which files are permissions?** Only dedicated permission files with reviewed
   catalog targets: Cursor user/project `permissions.json` and Kiro user
   `permissions.yaml`.
2. **Should Claude/Codex/Opencode/Devin/Antigravity/Kilo settings be permissions?** No.
   They are general configuration files containing a permissions section; the whole
   file is still `config`.
3. **Should absent permission targets show the badge?** Yes. The catalog target declares
   the file role, so a missing Cursor/Kiro permission file is still a missing
   permissions file.
4. **Should a manually added path with the same basename be permissions?** Only when
   `matchPath` resolves it to a catalog target. Otherwise it remains `config`.
5. **Should this use a new `ConfigSourceKind` value?** No. Keep parser/card eligibility
   behavior stable and carry an orthogonal catalog flag.
6. **Should the report parse the file or use a policy adapter?** No. The report has no
   parsed content, must classify absent files, and must remain metadata-only.
7. **Should this change badge styling or filtering?** No. The existing `permissions`
   badge and styles are reused; this fixes classification only.

## Review record

- 2026-11-30 — PLAN CLEARED: `opencode` / `opencode-go/muse-spark-1.3-contributor`;
  no blocking findings. Glob-testability, manual-card separation, identity, and exclusion
  clarifications were applied afterward.
- 2026-11-30 — PLAN CLEARED: `opencode` / `opencode/seaglass-alpha-free`; no blocking
  findings. `fromPath`, dedupe, glob-testability, golden, roadmap, and version-bump
  clarifications were applied afterward.
- 2026-11-30 — CHANGES REQUIRED, fixed, and re-cleared: `opencode` /
  `nvidia/moonshotai/kimi-k3.1-pro` found that the glob test did not exercise the real
  discovery walk, the archival step left a stale status/broken parent link, and the
  `.bak` near-miss expected the wrong `matchPath` outcome. The plan now adds a defaulted
  `DiscoveryService` catalog injection seam, an archival/completion checklist, and a
  `ValidationException` assertion; the synthetic golden rows are named explicitly.
- 2026-11-30 — FINAL PLAN CLEARED: `opencode` /
  `nvidia/moonshotai/kimi-k3.1-pro` re-reviewed `2092c0a`; all three blockers closed,
  no new blocking issues, and no non-blocking nits. Docs-link and diff checks pass.

## Implementation review record

- 2026-12-01 — IMPLEMENTATION CLEARED: `opencode` /
  `opencode-go/muse-spark-1.3-contributor` reviewed the full implementation PR at
  `bafc29b`; no blocking findings.
- 2026-12-01 — IMPLEMENTATION CLEARED: `opencode` /
  `opencode/seaglass-alpha-free` reviewed the full implementation PR at `bafc29b`; no
  blocking findings. Their non-blocking nits were applied in `970c776` and `77e3c6b`,
  and the remaining worthwhile nits were applied afterward.
- 2026-12-01 — CHANGES REQUIRED, fixed, and re-cleared before these entries were
  updated: Sourcery found that manual paths ignored the injected discovery catalog,
  that dedupe merge regressions were not covered, and that `DiscoveredConfig.copyWith`
  could retain a stale permissions flag. The manual-catalog fix landed in `970c776`,
  the dedupe regression test in `77e3c6b`, and the `copyWith` guard in `c1c0169`.
- 2026-12-01 — IMPLEMENTATION CLEARED: `opencode` /
  `opencode-go/deepseek-v4.1-flash` reviewed the local fix head `c1c0169`; no blocking
  findings.
- 2026-12-01 — IMPLEMENTATION CLEARED: `opencode` /
  `opencode/hy4-flash-free` reviewed the local fix head `c1c0169`; no blocking
  findings. The exact `opencode-go/hy4-flash-free` route was unavailable, so the
  available free Hy4 Flash route was used.
- 2026-12-01 — IMPLEMENTATION RE-CLEARED: `opencode` /
  `opencode-go/deepseek-v4.1-flash` reviewed the nit-fix head `79bdf8f`; no blocking
  findings.
- 2026-12-01 — IMPLEMENTATION RE-CLEARED: `opencode` /
  `opencode/hy4-flash-free` reviewed the nit-fix head `79bdf8f`; no blocking
  findings.
