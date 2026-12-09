# Plan: Project Workspace Aliases

Last reviewed: 2026-12-08
Date: 2026-12-08
Author: maintainers
Status: draft
Linked issue/PR: n/a
Related: [Project workspace labels (archived)](../archive/project-workspace-labels.md),
[Discovery preferences store](../../lib/services/discovery_preferences_store.dart),
[Sidebar label helper](../../lib/services/project_root_labels.dart)
Tracking: [TO_DO.md — Project workspace aliases](../../TO_DO.md#project-workspace-aliases)

## Goal

Let a user give each registered project root a short, human name, so the sidebar shows
`acme-api` instead of the derived segment label `services/acme-api` or a truncated path.
The root label landed in the previous slice; this is the other half the user actually
wants: the ability to choose what that label says.

Aliases are **display-only**. The canonical normalized root path stays the matching key for
discovery, identity, deduplication, and the overview report. Renaming a root must never
change which configurations belong to it.

## Out of scope

- Changing discovery, matching, deduplication, or `DiscoveredConfig.id` in any way. The
  canonical path remains the identity everywhere.
- Aliasing individual configuration files (only project **roots** are aliased).
- Aliasing user-scope or manual-scope entries. The previous slice left them unlabelled and
  this one does too.
- Changing the overview report's `displayPath`. It keeps deriving from the root basename;
  aliases are a sidebar concern.
- Cloud sync, cross-machine alias sharing, or team-shared alias files. Aliases persist
  locally in the existing preferences file.
- Editing any agent/IDE configuration file. Nothing here touches a tool's config.

## Current-state baseline (2026-12-08 research)

### Persistence

- `lib/models/discovery_preferences.dart` holds `version` (default `1`), `manualFilePaths`,
  `projectRoots`, `tomlStructuredSaveEnabled`, and `extraFields`. `fromJson` keeps unknown
  keys in `extraFields` and re-emits them on save, so an older app build preserves keys it
  does not understand. **There is no migration machinery** — `version` is read, validated
  as an int, and otherwise unused (no branching anywhere in the store).
- `lib/services/discovery_preferences_store.dart` normalizes and deduplicates paths with
  `_pathDedupKey` (case-insensitive on Windows only), rejects empty/non-absolute paths via
  `_validatePath`, and confines paths to `_allowedRootPath` in macOS test-root mode
  (`lib/main.dart:92`). Mutations are chained through `_serialize`, and writes go through
  `writeTextAtomically`.
- Public mutations: `addManualPath`, `removeManualPath`, `addProjectRoot`,
  `removeProjectRoot`, `enableTomlStructuredSave`, `disableTomlStructuredSave`.
- **Eight test fakes implement `IDiscoveryPreferencesStore`** and would each need a stub
  when the interface grows: `test/widget_test.dart` (two), `test/widgets/config_overview_screen_test.dart`,
  `test/widgets/main_shell_feedback_test.dart`, `test/widgets/main_shell_project_labels_test.dart`,
  `test/state/providers_test.dart`, `test/screens/recovery_handler_test_harness.dart`,
  `test/screens/toml_opt_in_controller_test.dart`. This is the main cost driver behind the
  one-method API decision below.

### Plumbing

- `DiscoveryController._runDiscovery` (`lib/state/providers.dart:100-167`) loads
  preferences and passes `prefs.projectRoots` into `DiscoveryRequest`, then returns
  `DiscoveryResult(items:, warnings:, projectRoots: prefs.projectRoots)`.
- `DiscoveryResult` (`lib/models/discovery_result.dart`) has exactly three fields —
  `items`, `warnings`, `projectRoots` — and is consumed by `DiscoveryService`,
  `DiscoveryController`, and `buildOverviewModel`.
- `ConfigOverviewScreen` passes `discovery.projectRoots` to `buildOverviewModel`, which
  normalizes and uses them for target relevance and `displayPath`. Aliases must not reach
  it.

### Labelling and rendering

- `lib/services/project_root_labels.dart` exposes `mostSpecificProjectRootFor` and
  `sidebarLabelFor({item, projectRoots})` returning `SidebarLabel(rootLabel, title)`.
  `_rootLabelFor` escalates parent segments so distinct roots never render the same text.
- `ShellSidebar.build` (`lib/screens/shell_sidebar.dart:128-131`) calls
  `sidebarLabelFor(item:, projectRoots:)` per row.
- `SidebarItem.titlePrefix` renders above the title and **wraps** rather than ellipsizing,
  deliberately, so labels cannot collapse.
- `ManageProjectRootsDialog` (`lib/screens/manage_project_roots_dialog.dart`, 67 lines)
  lists roots with a remove icon only. `AddPathDialog` collects a new root path.

### Version and policy

- `VERSION` is `0.2.2`; `pubspec.yaml` is `0.2.2+4`.
- `policies/changelog-conventions.md` maps a backward-compatible **user-visible feature** to
  a MINOR bump. Repo history bumps the second digit for feature slices
  (`0.1.0 → 0.2.0`, `0.2.1 → 0.2.2`), so this lands as `0.2.3` / `0.2.3+5`.

## Approach

Store aliases additively in the existing preferences file, resolve them in the label
helper, and surface them in the sidebar plus the existing project-roots dialog.

### Decisions

**D1 — Storage shape.** Add `projectRootAliases: Map<String, String>` to
`DiscoveryPreferences`, keyed by the **normalized** root path, with the alias text as the
value. Serialized as a JSON object. No schema version bump: a missing key loads as `{}`
(legacy files just have no aliases), and an older build preserves the key in
`extraFields`. A version bump would imply a migration that does not exist and cannot be
tested against a released schema.

**D2 — One store method, not two.**
`Future<void> setProjectRootAlias(String rootPath, String? alias)` — a null or
blank/whitespace alias clears it. One method keeps the eight test fakes to a single stub
each, and clearing is naturally expressed rather than needing a second method.

**D3 — Validation at the store boundary.** The root must be absolute, inside
`_allowedRootPath` when confined, and **currently registered** in `projectRoots`;
otherwise the write is rejected (an alias for an unregistered root is an orphan by
construction). Alias text is trimmed, must be 1–60 characters after trimming, and must not
contain newlines or other control characters. Blank input clears.

**D4 — Duplicate aliases are rejected at input and degraded at render.** Two roots showing
the same text defeats the purpose. The rename dialog validates against the **effective
labels of all other roots** (alias if set, else derived) and blocks the save with an
inline message. Because a hand-edited file can still contain a collision, the label helper
also defends: if a root's alias duplicates any other root's effective label, that root
falls back to its derived label for rendering. Validation makes collisions rare; the
fallback makes them harmless.

**D5 — Plumbing through `DiscoveryResult`.** Add
`projectRootAliases: Map<String, String> = const {}` to `DiscoveryResult`, populated in
`_runDiscovery` from the same loaded preferences as `projectRoots`. This keeps one source
of truth per scan and avoids a second async provider that could disagree with the roots
list. `buildOverviewModel` ignores the field.

**D6 — Rendering.** `sidebarLabelFor` takes
`projectRootAliases: Map<String, String> = const {}`. When a matching root has an alias,
that alias becomes `rootLabel`; otherwise the existing derived/escalated label is used
unchanged. The canonical path stays the `subtitle`, and `isActive` keeps comparing
`configItem.id`, so selection identity is untouched.

**D7 — Lifecycle.** `removeProjectRoot` also drops that root's alias in the same write.
On load, aliases whose key is not an absolute path or is not present in `projectRoots` are
dropped with a warning, and non-string entries are dropped with a warning — the same
tolerance the store already applies to path lists. This is what "migration" means here:
legacy compatibility and orphan cleanup, not a schema transform.

**D8 — Version and changelog.** `VERSION` `0.2.2 → 0.2.3`, `pubspec.yaml`
`0.2.2+4 → 0.2.3+5`; a `CHANGELOG.md` entry under Unreleased/Added; a `CHANGELOG.dev.md`
entry recording the storage and API decisions.

### Alternatives considered

| Option | Why not chosen |
| --- | --- |
| Separate `projectRootAliases.json` file | A second preferences file means a second atomic-write path, a second corrupt-file story, and an ordering hazard against `projectRoots`. The existing file already holds per-root data. |
| Bump schema to `version: 2` with a migration | There is no migration framework and nothing to migrate: a missing key is a valid empty map. A version bump with no transform is noise that future readers would have to reason about. |
| Put aliases in `DiscoveryRequest`/`DiscoveryResult` only (no persistence) | Aliases must survive a restart; they are user preferences, not scan output. |
| A `projectRootAliasesProvider` instead of extending `DiscoveryResult` | Two async reads can disagree mid-edit, and the sidebar would need to handle a second loading state. Extending the existing result keeps roots and aliases atomic per scan. |
| Store aliases keyed by alias text, or by index | Index breaks on removal/reorder; text keys make renames lose the association. The canonical normalized root path is the only stable key. |
| Allow duplicate aliases and rely on parent escalation | Escalation cannot fix an exact duplicate alias; two rows would read identically. Rejecting at input is clearer. |
| Rename inline in the sidebar row | The sidebar is a selection surface; an inline editor invites mis-taps and complicates the row's tap handler. The project-roots dialog already owns root management. |

## Proposed file changes

```text
lib/models/discovery_preferences.dart             — add projectRootAliases map, JSON round-trip,
                                                    copyWith, props; keep knownKeys in sync
lib/services/discovery_preferences_store.dart     — setProjectRootAlias(root, alias?); drop alias in
                                                    removeProjectRoot; load-time alias validation,
                                                    normalization, orphan pruning, warnings
lib/models/discovery_result.dart                  — add projectRootAliases (default const {})
lib/state/providers.dart                          — populate projectRootAliases from preferences
lib/services/project_root_labels.dart             — alias map parameter, effective-label resolution,
                                                    duplicate fallback
lib/screens/shell_sidebar.dart                    — pass result.projectRootAliases to sidebarLabelFor
lib/screens/manage_project_roots_dialog.dart      — show canonical path, alias edit + reset actions,
                                                    inline duplicate/length validation
lib/widgets/project_alias_dialog.dart             — new: small editor dialog (text field, hint, validate)
VERSION, pubspec.yaml                             — 0.2.3, 0.2.3+5
CHANGELOG.md, CHANGELOG.dev.md                    — user-facing entry + developer decisions
TO_DO.md                                          — this plan's existing entry stays until completion
test/services/discovery_preferences_store_test.dart — alias set/clear/validate/prune/remove-root cases
test/services/project_root_labels_test.dart       — alias override, fallback, nested roots, scopes
test/models/discovery_preferences_test.dart       — new: JSON round-trip and unknown-key preservation
test/widgets/manage_project_roots_dialog_test.dart — new: edit, reset, duplicate rejection, path shown
test/widgets/main_shell_project_labels_test.dart  — sidebar shows alias; path stays subtitle;
                                                    selection identity unchanged
test/{widget,state,screens,widgets}/*             — eight existing fakes gain one stub method
```

## Phases & checklist

### Phase 1: Persistence and store API

- [ ] Add `projectRootAliases` to `DiscoveryPreferences`: field, default, `fromJson`
      (string→string only, `Map.unmodifiable`), `toJson`, `copyWith`, `props`, and
      `knownKeys`.
- [ ] Add `setProjectRootAlias(String rootPath, String? alias)` to
      `IDiscoveryPreferencesStore` and `DiscoveryPreferencesStore`; implement validation per
      D3 and the clear-on-null/blank rule.
- [ ] Make `removeProjectRoot` drop the alias for the removed root in the same save.
- [ ] Implement load-time alias hygiene: normalize keys, dedupe case-insensitively on
      Windows via `_pathDedupKey`, drop non-string entries and keys that are non-absolute or
      absent from `projectRoots`, and warn once per category.
- [ ] Update all eight test fakes with a one-line stub so the suite compiles.
- [ ] Tests: set an alias and read it back; clear with null and with blank; reject a
      non-absolute root, an outside-test-root root, and an unregistered root; trim; reject
      over-60 chars and control characters; removing a root removes its alias; a legacy file
      without the key loads `{}`; orphan and non-string aliases are dropped with warnings;
      unknown top-level keys still survive a save.

### Phase 2: Label resolution

- [ ] Extend `sidebarLabelFor` with `projectRootAliases` and resolve the effective label per
      D6: alias when present and unique, derived label otherwise.
- [ ] Implement the duplicate fallback per D4 so a hand-edited collision degrades to the
      derived label instead of rendering two identical rows.
- [ ] Tests: alias replaces the derived label; no alias keeps current behaviour; alias
      applies only to the matching root (including nested roots); a colliding alias falls
      back for the colliding root only; user/manual scopes still get no prefix; trimming and
      case of the key behave as specified.

### Phase 3: Plumbing and sidebar rendering

- [ ] Add `projectRootAliases` to `DiscoveryResult` with a `const {}` default and include it
      in `props`.
- [ ] Populate it in `DiscoveryController._runDiscovery` from the loaded preferences.
- [ ] Pass it through `ShellSidebar` into `sidebarLabelFor`.
- [ ] Confirm `buildOverviewModel` and `ConfigOverviewScreen` are untouched and their
      snapshots still pass.
- [ ] Widget tests: a project-scope row renders the alias above the tool label; the subtitle
      remains the canonical path; selecting a row with an alias still activates by `id`;
      narrow width still wraps the alias rather than ellipsizing.

### Phase 4: Rename controls

- [ ] Add `lib/widgets/project_alias_dialog.dart`: a text field prefilled with the current
      alias, the derived label shown as a hint, a Reset/Clear action, and inline validation
      for length and duplicates.
- [ ] Extend `ManageProjectRootsDialog`: show the canonical path (so the root is
      identifiable while renamed), add an edit action per row, and show the current alias on
      the row.
- [ ] Wire save/clear through `DiscoveryController` (new `setProjectRootAlias` that writes
      then refreshes), keeping the mutation-then-refresh pattern used by the other
      preference edits.
- [ ] Widget tests: edit an alias and see it applied; clear it and see the derived label
      return; a duplicate alias is blocked with a visible message; a 61-character alias is
      blocked; the canonical path remains visible in the dialog.

### Phase 5: Docs, version, and archival

- [ ] `CHANGELOG.md` — user-facing entry describing aliases, where they appear, and that the
      canonical path is unchanged.
- [ ] `CHANGELOG.dev.md` — storage shape, the one-method API, the duplicate policy, and the
      eight-fake cost.
- [ ] `VERSION` → `0.2.3`, `pubspec.yaml` → `0.2.3+5`.
- [ ] Update `docs/supported-tools.md` only if it describes sidebar labelling; otherwise
      leave it alone.
- [ ] Record chunk review clearances here, set status `complete`, remove the `TO_DO.md`
      entry, and archive this plan as the **last** commit on the feature branch.

## Verification

- [ ] `flutter analyze --fatal-infos` — clean
- [ ] `dart format --output=none --set-exit-if-changed .` — clean
- [ ] `flutter test` — full suite, including the eight updated fakes
- [ ] `flutter test --coverage` plus the `Tests` job's `Check coverage (min 80%, excluding
      vendor)` step from `.github/workflows/ci.yml`
- [ ] `python3 ci/scripts/check_doc_links.py --internal-only --catalog-strict` — clean
- [ ] `bash hooks/scripts/check_file_length.sh` on every changed Dart file — passes
- [ ] Manual reasoning check: no code path uses an alias for matching, identity, dedupe, or
      reporting (grep for the alias field outside the label/UI/store files)
- [ ] Legacy-file check: a preferences file written before this change loads with no
      aliases, no warnings, and unchanged roots

## Open questions

- [ ] **Alias length cap.** 60 characters is proposed to keep the wrapped sidebar row
      readable. If a reviewer prefers no cap, validation shrinks to trim + control-character
      rejection.
- [ ] **Exact-duplicate policy vs. derived collisions.** D4 rejects an alias equal to
      another root's effective label. The alternative is to allow it and always show the
      canonical path as a tiebreaker, which is more permissive but noisier.
- [ ] **Where the edit affordance lives.** A per-row pencil in the project-roots dialog is
      proposed; renaming directly from the sidebar row is rejected above but worth
      confirming.

## Risks

| Risk | Likelihood | Impact | Mitigation |
| --- | --- | --- | --- |
| An alias leaks into matching or identity | low | high | The alias never enters `DiscoveryRequest`, `DiscoveredConfig`, or the report; a verification grep checks this, and tests assert `id`/`filePath` are unchanged. |
| Eight fakes drift and mask a real interface change | medium | low | One interface method only; each fake gets an explicit "not supported here" stub so an accidental call fails loudly in tests. |
| Duplicate aliases produce two identical rows | medium | medium | Rejected at input, and the render fallback degrades collisions to derived labels. |
| Orphan aliases accumulate in the file | low | low | `removeProjectRoot` prunes; load drops orphans with a warning. |
| Legacy or hand-edited files fail to load | low | high | Alias parsing is additive and tolerant, mirroring the existing path-list handling; explicit legacy-file test. |
| Rename control mistaken for a filesystem rename | low | medium | The dialog shows the canonical path and labels the action as a display name; docs say the path is unchanged. |
| Scope creep into file-level aliases or report changes | medium | medium | Out of scope above; raise as a finding instead of expanding a chunk. |

## Completion steps (when status = complete)

1. Update plan status to `complete` and record chunk clearances, the alias API shape, and
   the full-branch review verdict.
2. Log in `CHANGELOG.md` (user-facing) and `CHANGELOG.dev.md` (decisions).
3. Bump `VERSION` and `pubspec.yaml`.
4. Remove the linked `TO_DO.md` entry.
5. Move this file from `plans/active/` to `plans/archive/` as the **last** commit on the
   feature branch, so the archival rides in the implementation PR.
