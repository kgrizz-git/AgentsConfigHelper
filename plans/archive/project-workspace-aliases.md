# Plan: Project Workspace Aliases

Last reviewed: 2026-12-09
Date: 2026-12-08
Author: maintainers
Status: complete
Linked issue/PR: n/a
Related: [Project workspace labels (archived)](../archive/project-workspace-labels.md),
[Discovery preferences store](../../lib/services/discovery_preferences_store.dart),
[Sidebar label helper](../../lib/services/project_root_labels.dart)
Tracking: completed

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
- Re-litigating the already-shipped labels bump (`0.2.1 → 0.2.2`). See D8 for why this slice
  bumps differently.

## Current-state baseline (2026-12-09 research)

### Persistence

- `lib/models/discovery_preferences.dart` holds `version` (default `1`), `manualFilePaths`,
  `projectRoots`, `tomlStructuredSaveEnabled`, and `extraFields`. `fromJson` keeps unknown
  keys in `extraFields` and `toJson` re-emits them, so an older app build preserves keys it
  does not understand. **There is no migration machinery** — `version` is read, validated
  as an int, and otherwise unused (no branching anywhere in the store).
- `lib/services/discovery_preferences_store.dart` normalizes and deduplicates paths with
  `_pathDedupKey` (**case-insensitive on Windows only**), rejects empty/non-absolute paths
  via `_validatePath`, and confines paths to `_allowedRootPath` in macOS test-root mode
  (`lib/main.dart:92`). Mutations are chained through `_serialize`; writes go through
  `writeTextAtomically`.
- Public mutations: `addManualPath`, `removeManualPath`, `addProjectRoot`,
  `removeProjectRoot`, `enableTomlStructuredSave`, `disableTomlStructuredSave`.
- **Eight test fakes implement `IDiscoveryPreferencesStore`**: two in `test/widget_test.dart`,
  plus `test/widgets/config_overview_screen_test.dart`,
  `test/widgets/main_shell_feedback_test.dart`,
  `test/widgets/main_shell_project_labels_test.dart`, `test/state/providers_test.dart`,
  `test/screens/recovery_handler_test_harness.dart`,
  `test/screens/toml_opt_in_controller_test.dart`. This drives the one-method API decision.
- Windows CI runs a selected test list only (`file_operations_atomic_windows_test`,
  `project_root_labels_test`, `project_root_labels_windows_test`), so any
  Windows-specific alias case needs its own file added to that job.

### Plumbing

- `DiscoveryController._runDiscovery` (`lib/state/providers.dart:100-171`) loads
  preferences once, passes `prefs.projectRoots` into `DiscoveryRequest`, and returns
  `DiscoveryResult(items:, warnings:, projectRoots: prefs.projectRoots)`.
- `DiscoveryResult` (`lib/models/discovery_result.dart`) has three fields — `items`,
  `warnings`, `projectRoots` — and no serialization. It is consumed by `DiscoveryService`,
  `DiscoveryController`, and `buildOverviewModel`.
- `ConfigOverviewScreen:39-46` passes only `discovery.projectRoots` to
  `buildOverviewModel`, which normalizes them for relevance and `displayPath`. Aliases must
  not reach it. A checked-in report snapshot exists at
  `test/reports/config_overview_report_test.dart:14`.

### Labelling and rendering

- `lib/services/project_root_labels.dart` exposes `mostSpecificProjectRootFor` and
  `sidebarLabelFor({item, projectRoots})` returning `SidebarLabel(rootLabel, title)`.
  `_rootLabelFor` is **private** and escalates parent segments so distinct roots never
  render the same derived text.
- `ShellSidebar.build` (`lib/screens/shell_sidebar.dart:128-131`) calls
  `sidebarLabelFor(item:, projectRoots:)` per row.
- `SidebarItem.titlePrefix` renders above the title and **wraps** rather than ellipsizing.
- `ManageProjectRootsDialog` (`lib/screens/manage_project_roots_dialog.dart`, 67 lines)
  lists roots with a remove icon only. `AddPathDialog` collects a new root path.

### Version and policy

- `VERSION` is `0.2.2`; `pubspec.yaml` is `0.2.2+4`.
- `policies/changelog-conventions.md:43-49` maps a backward-compatible **user-visible
  feature** to **MINOR**, and `:81-84` requires the public changelog and version update in
  the same PR. Under SemVer the minor digit is the second component, so this slice goes
  **`0.2.2 → 0.3.0`**. The earlier labels slice bumped the third component
  (`0.2.1 → 0.2.2`), which is a patch increment; that precedent does not override the
  policy, and this plan follows the policy.

## Approach

Store aliases additively in the existing preferences file, resolve them through one shared,
collision-safe label resolver, and surface them in the sidebar plus the existing
project-roots dialog.

### Decisions

**D1 — Storage shape.** Add `projectRootAliases: Map<String, String>` to
`DiscoveryPreferences`, keyed by the **normalized** root path, with alias text as the value.
Serialized as a JSON object. No schema version bump: a missing key loads as `{}` (legacy
files simply have no aliases), and an older build preserves the key in `extraFields`. A
version bump would imply a migration that does not exist and cannot be tested against a
released schema.

**D2 — One store method, not two.**
`Future<void> setProjectRootAlias(String rootPath, String? alias)` — null or blank clears.
One method keeps the eight test fakes to a single stub each, and clearing is naturally
expressed. The registered-root check happens **inside** the serialized action, after `load`,
so a concurrent write cannot invalidate it.

**D3 — Validation at the store boundary.**

- The root is validated with `_validatePath(rootPath, allowRootPath: true)`, matching
  `addProjectRoot`, so aliasing the test root itself is allowed when registering it is.
- It must be **currently registered** in `projectRoots`; otherwise a *set* is rejected — an
  alias for an unregistered root is an orphan by construction. A **clear** (`null` or blank)
  bypasses this check so an orphan alias that survived on disk can always be removed; it is
  idempotent when there is nothing to remove.
- Validation order is fixed, because trim and the control-character rule would otherwise
  disagree: (a) trim to decide whether the input is blank — blank clears, exactly like
  `null`; (b) reject C0/C1 control characters **anywhere in the original non-blank input**,
  so a leading or trailing tab cannot disappear into `trim()` and pass; (c) measure the
  trimmed value in **Unicode code points** (`String.runes.length`), not UTF-16 units or
  graphemes, and require 1–60.
- **Control characters** means C0 (`U+0000`–`U+001F`, which includes newline and tab) and C1
  (`U+007F`–`U+009F`), rejected by code point.

**D4 — Collision-safe resolution, computed set-wide.** Duplicates cannot be prevented
forever: validation runs against the roots present at edit time, and later adding a root can
introduce a collision. A single-pass "demote colliding aliases" rule is **not** sufficient —
for roots `x`, `y`, `z` with aliases `q`, `q`, `x`, demoting the two `q` roots yields
`x`, `y`, `x`, which collides again.

The plan therefore specifies one pure helper, shared by rendering and by the dialog's
validation so the two can never disagree:

```dart
/// Effective sidebar labels for [projectRoots], one per root, in input order.
/// Each label is unique within the returned list.
Map<String, String> effectiveRootLabels({
  required List<String> projectRoots,
  Map<String, String> projectRootAliases = const {},
});
```

Algorithm:

1. Seed each root's candidate label with its alias when one exists, else its derived label
   from the existing escalation logic (extracted so this helper can use it).
2. Compute duplicate candidate labels (compared **case-sensitively**, as displayed — `App`
   and `app` render differently and are allowed).
3. Demote **every aliased root participating in a duplicate** to its derived label.
4. Repeat from step 2 until no duplicates remain.

Termination: each pass strictly reduces the number of roots using an alias, and the
all-derived state is unique because the existing escalation already guarantees that. The
loop therefore cannot exceed the number of aliased roots.

`sidebarLabelFor` uses this helper; `ManageProjectRootsDialog` uses the same helper to
reject a new alias that would collide (it can now test the exact set including the
candidate edit, instead of approximating).

**D5 — Plumbing through `DiscoveryResult`.** Add
`projectRootAliases: Map<String, String> = const {}` to `DiscoveryResult`, populated in
`_runDiscovery` from the same loaded preferences as `projectRoots`. One source of truth per
scan; no second async provider that could disagree with the roots list.
`buildOverviewModel` ignores the field.

**D6 — Rendering.** `sidebarLabelFor` takes
`projectRootAliases: Map<String, String> = const {}` and reads its root label from
`effectiveRootLabels`. The canonical path stays the `subtitle`, and `isActive` keeps
comparing `configItem.id`, so selection identity is untouched.

**D7 — Lifecycle and load-time hygiene.** `removeProjectRoot` drops that root's alias in the
same save. `load()` then:

- Rejects a non-object `projectRootAliases` with a warning and uses `{}`.
- **Rekeys** each entry to the registered root's exact normalized spelling, matching by
  `_pathDedupKey` (case-insensitive on Windows only). When several keys map to one root, the
  key that exactly equals the root's normalized spelling wins; otherwise the first in file
  order wins. This prevents the Windows case-variant gap where an alias keyed `c:\work\app`
  matches `C:\Work\App` for registration but misses an exact map lookup.
- Applies **D3's value validation** to persisted aliases: drop non-string, blank, over-60,
  and control-character values.
- Drops aliases for roots not present in `projectRoots` (orphans) and aliases whose key is
  not an absolute path.

Warning categories, each emitted at most once per load: `projectRootAliases is not an
object`, `ignored non-string alias value`, `ignored invalid alias value` (blank/too
long/control characters), `ignored alias for an unregistered or invalid root`, and
`merged duplicate alias keys`.

**D8 — Version and changelog.** `VERSION` `0.2.2 → 0.3.0`, `pubspec.yaml`
`0.2.2+4 → 0.3.0+5`; a `CHANGELOG.md` entry under Unreleased/Added; a `CHANGELOG.dev.md`
entry recording the storage, API, resolver, and load-hygiene decisions.

### Alternatives considered

| Option | Why not chosen |
| --- | --- |
| Separate `projectRootAliases.json` file | A second preferences file means a second atomic-write path, a second corrupt-file story, and an ordering hazard against `projectRoots`. |
| Bump schema to `version: 2` with a migration | No migration framework exists, and there is nothing to migrate: a missing key is a valid empty map. |
| Persist aliases without a preferences round-trip | Aliases must survive restart; they are user preferences, not scan output. |
| A `projectRootAliasesProvider` instead of extending `DiscoveryResult` | Two async reads can disagree mid-edit and the sidebar would need a second loading state. |
| Key aliases by alias text or by list index | Index breaks on removal/reorder; text keys lose the association on rename. The canonical normalized path is the only stable key. |
| Single-pass "demote colliding aliases" | Provably unsound (D4's `q`, `q`, `x` example): demotion can create a new collision. |
| Reject duplicate aliases only at input | Cannot prevent collisions introduced later by adding a root, so a render-time resolver is required regardless. |
| Rename inline in the sidebar row | The sidebar is a selection surface; an inline editor invites mis-taps and complicates `onTap`. The dialog already owns root management. |

## Proposed file changes

```text
lib/models/discovery_preferences.dart             — projectRootAliases map, JSON round-trip,
                                                    copyWith, props; keep knownKeys in sync
lib/services/discovery_preferences_store.dart     — setProjectRootAlias(root, alias?); drop alias in
                                                    removeProjectRoot; rekey + validate + prune on
                                                    load with defined warnings
lib/models/discovery_result.dart                  — add projectRootAliases (default const {})
lib/state/providers.dart                          — populate projectRootAliases; add setProjectRootAlias
                                                    mutation that writes then refreshes
lib/services/project_root_labels.dart             — public effectiveRootLabels helper (extracting the
                                                    existing escalation), alias-aware sidebarLabelFor
lib/screens/shell_sidebar.dart                    — pass result.projectRootAliases to sidebarLabelFor
lib/screens/manage_project_roots_dialog.dart      — show canonical path, alias + edit/reset actions,
                                                    validate through effectiveRootLabels
lib/widgets/project_alias_dialog.dart             — new: editor dialog (labelled field, hint, inline
                                                    errors, Reset/Clear); keep well under the
                                                    700-line cap
VERSION, pubspec.yaml                             — 0.3.0, 0.3.0+5
CHANGELOG.md, CHANGELOG.dev.md                    — user-facing entry + developer decisions
TO_DO.md                                          — linked entry stays until completion, then removed
.github/workflows/ci.yml                          — add the alias Windows test to the Windows selection
test/services/discovery_preferences_store_test.dart      — set/clear/validate/prune/remove-root cases
test/services/discovery_preferences_alias_windows_test.dart — new: case-variant rekey (Windows only)
test/models/discovery_preferences_test.dart       — new: JSON round-trip, unknown-key preservation
test/services/project_root_labels_test.dart       — alias override, resolver collisions, scopes
test/widgets/manage_project_roots_dialog_test.dart — new: edit, reset, duplicate/length rejection
test/widgets/main_shell_project_labels_test.dart  — sidebar shows alias; path stays subtitle;
                                                    selection identity unchanged
test/{widget,state,screens,widgets}/*             — eight existing fakes gain one stub method
```

## Review record

- 2026-12-09 — PLAN REVIEW: `opencode/nvidia/moonshotai/kimi-k3.1-pro` CHANGES REQUIRED,
  three blocking findings, all valid:
  1. The single-pass duplicate fallback was **unsound** — with roots `x`, `y`, `z` and
     aliases `q`, `q`, `x`, demoting the colliding aliases yields `x`, `y`, `x`, a new
     collision. Replaced with a set-wide iterative resolver behind one public helper shared
     by rendering and dialog validation, so the two cannot disagree.
  2. Load hygiene was under-specified: on Windows an alias key could match a root by
     `_pathDedupKey` yet miss an exact map lookup, and persisted blank/oversized values were
     not validated, so a blank alias would render an empty prefix. Rekeying and full value
     validation on load are now specified, with defined warnings and a Windows-only test.
  3. The version bump was wrong: the policy's MINOR applies to the second SemVer component,
     so `0.2.2 → 0.3.0`, not `0.2.3`. The earlier labels slice's `0.2.1 → 0.2.2` was a patch
     increment and does not override the policy.
  Nits folded in: `allowRootPath: true` on the alias path validation, a precise length and
  control-character definition, warning categories, awaited rename callbacks with visible
  write-failure handling, accessibility requirements for the new control, and the two
  missing CI gates (dart_code_linter metrics, doc-link checker unit tests).

- 2026-12-09 — PLAN REVIEW CLEARED: `opencode/nvidia/moonshotai/kimi-k3.1-pro` cleared the
  rewritten plan, verifying the D4 termination argument case by case (any duplicate set must
  contain an aliased root, so each non-final pass demotes at least one), `_rootLabelFor`'s
  extractability without changing no-alias output, and the D7 rekey tie-break under
  case-variant, differently-normalized, and orphan keys. Four non-blocking nits applied:
  split "reject 0" from clear-on-blank, define the `effectiveRootLabels` key/input contract
  and how the dialog detects rejection without a tautology, fix the trim-vs-control-character
  order, and restore `TO_DO.md` to the file-changes block.
- 2026-12-09 — PLAN REVIEW CLEARED: `cline/particle-ai/particle-1:free` (substitute; Kilo's
  ERNIE free route is credit-blocked and Kilo has no free particle-1) also cleared it.
  Applied nits: `knownKeys` is a local `const` inside `fromJson`, a clear bypasses the
  registered-root check so orphans stay removable, and the new dialog's length cap is named.
  Its claim of a ninth fake store was checked and is a false positive — there are **eight**
  implementers; `_LabelPreferencesStore` (`test/widgets/main_shell_project_labels_test.dart:151`)
  extends `_StaticRootsStore` and inherits that stub.

- 2026-12-09 — IMPLEMENTATION CHUNK 1 PENDING REVIEW: preferences model gains
  `projectRootAliases` (additive JSON map, `knownKeys` updated in place); the store gains
  `setProjectRootAlias(root, alias?)` with the D3 validation order (trim → blank clears →
  C0/C1 anywhere in the original input → 1–60 code points), drops the alias inside
  `removeProjectRoot`, and applies D7 load/save hygiene (rekey by `_pathDedupKey` with
  exact-spelling tie-break, value validation, orphan pruning, five warning categories).
  All eight fakes stubbed with `UnsupportedError`. New tests: model round-trip/`extraFields`
  isolation/immutability, store cases including rekey and exact-wins on POSIX, and a
  Windows-only case-folding file added to the Windows CI list.

- 2026-12-09 — IMPLEMENTATION CHUNK 1 CLEARED: both reviewers forced real fixes, then cleared
  it. `cline/particle-ai/particle-1:free` found the merged-keys warning was order-dependent
  (a case variant written first dropped it) — fixed structurally by deriving the flag from a
  per-root candidate count. Fixing that exposed a second order dependency: exactness was
  tested against the *normalized* key, so `<root>/.` landed in the exact bucket and the last
  write won; exactness is now compared on the trimmed written spelling, with a POSIX test
  asserting both insertion orders. `opencode/nvidia/moonshotai/kimi-k3.1-pro` (reviewing the
  pre-fix snapshot) found the same two defects plus an analyzer line-length failure, and its
  nits were applied: supplementary-plane tests proving the cap is measured in code points
  rather than UTF-16 units (verified by sabotage), a C1 control case, a persisted
  non-absolute-key prune case, and "code points" in the message. Final state: analyze/format/docs-link
  clean, file-length passing.

- 2026-12-09 — IMPLEMENTATION CHUNK 2 PENDING REVIEW: `project_root_labels.dart` gains
  `derivedRootLabels` (the escalation logic extracted so labels can be computed set-wide)
  and `effectiveRootLabels` (seed alias-or-derived, demote every aliased root in a
  duplicate, repeat), with `sidebarLabelFor` taking `projectRootAliases` and resolving
  through the helper. The old private single-root helper is gone; its output is preserved,
  evidenced by the pre-existing label tests passing unchanged. Tests cover the three-way
  collision, the demotion cascade (an alias colliding with a demoted root's derived label
  is itself dropped), alias-equals-own-derived, collision introduced by adding a root,
  case-differing aliases, unnormalized alias keys, nested roots, and scope fallbacks.
  Sabotage check: returning after a single demotion pass fails both collision tests.

- 2026-12-09 — CHUNK 2 REVIEW FIX: `opencode/nvidia/moonshotai/kimi-k3.1-pro` found a
  real defect the POSIX suite could not see: the `derivedRootLabels` fallback used the
  deepest segment label instead of the full normalized root, so two roots whose relative
  segments are identical (a Windows drive and a UNC share, both ending `project-a`) would
  render the same text. That also broke the uniqueness invariant `effectiveRootLabels`
  relies on. The fallback now returns the full normalized root. Verified that the buggy
  version still passes the entire POSIX label suite — identical segments imply identical
  paths on POSIX — so the guard is the Windows-only test, extended to assert
  `derivedRootLabels` directly. Nits applied: exact expected-label assertions instead of
  "non-empty and unique", and a case proving a collision does not demote unrelated
  aliases (guarding against "demote everything").

- 2026-12-09 — IMPLEMENTATION CHUNK 3 PENDING REVIEW: `DiscoveryResult` carries
  `projectRootAliases` (default `const {}`, included in `props`), populated in
  `_runDiscovery` from the same preferences as `projectRoots`;
  `DiscoveryController.setProjectRootAlias` writes then refreshes; `ShellSidebar` forwards
  the map to `sidebarLabelFor`. The overview report and `ConfigOverviewScreen` are
  untouched and the report snapshot still passes. Widget tests prove an alias renders above
  the tool label, the canonical path stays the subtitle, an aliased row still activates by
  config id, and other roots keep their derived labels. Controller tests prove the map
  reaches the result and that the mutation writes then refreshes.

- 2026-12-09 — IMPLEMENTATION CHUNK 3 CLEARED: both reviewers verified the single-`prefs`
  plumbing, `props` equality, the display-only boundary (a repo-wide grep shows the alias
  map only in the preferences model/store, result model, controller, label helper, and
  sidebar — not in `DiscoveryRequest`, `DiscoveredConfig`, matching, dedupe, or the
  report), and that no pre-existing test relied on the throwing stub. Kimi noted a
  non-blocking test limitation: the aliased-selection test asserts an active row but not
  the specific id, so with one row activation-by-label would also satisfy it; the same
  limitation exists in the pre-existing selection test, and production compares by id in
  `ShellSidebar`. Kimi also asked that chunk 4 add a genuinely mutable store fake for
  dialog write-through tests rather than weakening the render-only ones.

- 2026-12-09 — IMPLEMENTATION CHUNK 4 PENDING REVIEW: added
  `lib/widgets/project_alias_dialog.dart` (labelled field, derived label as hint, Reset,
  inline errors for length and collisions, autofocus, canonical path shown, explanatory
  copy that the path stays the identity) and extended `ManageProjectRootsDialog` to show
  the effective label plus the canonical path with an edit action. Writes go through
  `DiscoveryController.setProjectRootAlias` with the messenger captured before the await
  and failures surfaced as a snackbar; derived labels are computed once per build rather
  than per row. Collision validation compares effective labels before and after the
  pending edit, so it rejects exactly what rendering would demote. New
  `test/widgets/manage_project_roots_dialog_test.dart` uses a genuinely mutable store fake
  (per Kimi's request) and covers listing, rename, reset, duplicate rejection without a
  write, over-length rejection, write failure, empty state, and removal. Sabotage: disabling
  the collision check fails the duplicate test.

- 2026-12-09 — IMPLEMENTATION CHUNK 4 CLEARED: both reviewers traced the collision logic
  (alias-equals-own-derived accepted, clearing bypasses validation, collision with an
  aliased root or a derived label rejected, pre-existing collisions not blocking unrelated
  edits), the pre-await messenger capture, and that duplicate rejection leaves `writes`
  empty. Their shared nits are applied: the limit is now one public
  `maxProjectRootAliasLength` constant shared by store and dialog (no duplicated 60, no
  "characters" vs "code points" drift), the rename button carries an explicit `Semantics`
  label with the tooltip preserved, and dialog tests now cover a C1 control character and
  the 60/61 supplementary-plane boundary — verified by sabotage that a `.length`-based
  dialog check fails the boundary test.

- 2026-12-09 — CHUNK 4 REVIEW FIX: Kimi caught an accessibility regression I introduced.
  Wrapping the rename `IconButton` in `ExcludeSemantics` removed its semantic tap action,
  and the outer `Semantics` node had no `onTap`, so assistive technology saw a labelled
  button it could not activate. The node now carries `onTap` itself, with an explicit
  `container: true` so it is a single node, and a semantics test asserts
  `SemanticsAction.tap` and the button flag — verified by sabotage that dropping `onTap`
  fails it. Also referenced `maxProjectRootAliasLength` in the doc comments so prose cannot
  drift either.

- 2026-12-09 — IMPLEMENTATION CHUNK 4 CLEARED (final): both reviewers verified the restored
  semantic tap action, the single contained node, and that the test discriminates. Nits
  applied: one `rename` closure shared by `onTap` and `onPressed` so the two cannot drift,
  and the semantics handle is disposed in a `finally` so a failing assertion still cleans
  up.
- 2026-12-09 — PHASE 5 COMPLETE: public changelog entry describing names as display-only
  with collision handling and fallback; developer entry recording the storage shape, the
  one-method API, the validation order, load hygiene, and the iterative resolver;
  `VERSION` 0.3.0 and `pubspec.yaml` 0.3.0+5 (MINOR, per policy, correcting the earlier
  slice's patch-digit bump); `docs/supported-tools.md` unchanged, since it does not
  document sidebar labelling. Plan archived as the last commit on the branch.

- 2026-12-09 — FINAL STATE (at that commit): 821 tests pass; analyze, format, and docs-link clean;
  coverage 87.11% (4305/4942, vendor excluded); file-length hook passes. Nits from the last
  review folded in: one shared `rename` closure for `onTap`/`onPressed`, and semantics
  disposal in a `finally`.

- 2026-12-09 — FULL-BRANCH REVIEW: `opencode-go/subq-savant-1.4-free` returned CHANGES
  REQUIRED on one blocking item: `CHANGELOG.md` still said user-editable aliases "remain
  deferred", contradicting the new entry — fixed by pointing it at the shipped entry. Its
  nits are applied: the developer-changelog plan bullet now targets the archive in past
  tense; the empty `TO_DO.md` aliases section is gone and the archived labels plan's
  tracking is `completed`; the weak clear test now seeds and inspects an orphan; the
  persisted-invalid-value test asserts the "Ignored invalid alias values" warning; the
  selection test now uses two rows and asserts exactly one is active, so label-based
  activation cannot pass it. Savant's semantics/focus note is recorded as accepted
  divergence: the tooltip sets a tooltip property rather than a label, so an explicit node
  is required, and it carries the tap action itself — verified by a test that fails when
  `onTap` is removed. Savant judged the branch clean enough to open a PR provided the
  Windows job is green before merge, and did not require the Windows-only paths to be made
  locally testable.

- 2026-12-09 — FULL-BRANCH REVIEW CLEARED: `opencode-go/subq-savant-1.4-free` verified the
  documentation fixes, the strengthened clear test (seeding a real orphan and reading the
  saved JSON), the two-row selection assertion, the display-only boundary, the resolver and
  store reasoning, and the version bump. It confirmed from the Flutter 3.50.1 source that
  `Tooltip` emits a *tooltip* property and `IconButton` emits `button: true` but neither
  sets a label, so the explicit labelled node is justified. Its remaining nits are recorded
  as accepted: the selection test cannot fully distinguish id-based from label-based
  activation because labels are unique by construction (comment corrected to say so), the
  archived labels plan keeps its historical deferred section as history, and
  `MergeSemantics` remains an optional alternative to the excluded-wrapper structure.
  Savant judged the branch clean enough to open a PR provided the Windows CI job is green
  before merge.

- 2026-12-10 — POST-PR REVIEW (Greptile + Sourcery), four of six findings fixed:
  - Greptile: the dialog rejected a rename that would *restore* another root's hidden
    alias, because it rejected any change to another root's label. The rule now rejects
    only when another root would stop using its alias (a real hiding), so repairs are
    allowed. Test added for the repair path.
  - Sourcery: two stale dialogs could each save a colliding name and both vanish. The
    store now re-checks set-wide uniqueness inside the serialized write against freshly
    loaded preferences and rejects a demoted name. Test added.
  - Sourcery: a failing or in-flight scan made the dialog claim "No project roots
    configured". It now distinguishes loading/error from an actually empty list. Test
    added with a throwing discovery service.
  - Analyzer nits in the touched files fixed.
  Recorded as `TO_DO.md` follow-ups rather than fixed here: cross-instance preferences
  writes (needs an interprocess lock; affects manual paths and roots equally and predates
  this slice) and Unicode-normalization alias collisions (needs an NFC dependency; a
  combining-mark hack would merge genuinely different names).

- 2026-12-10 — POST-PR REVIEW FOLLOW-UP: Kimi found the error-state fix still ordered
  `result == null` before `hasError`, so a failed rebuild that retained the previous
  success would render stale roots as if the scan had succeeded. The check is now
  `hasError` first. The test drives that real path — a service that succeeds once then
  fails, with `invalidate` forcing a rebuild — rather than constructing an error by hand
  (`copyWithPrevious` is internal API). Verified the test fails against the old ordering.

- 2026-12-10 — POST-PR REVIEW (CodeRabbit), all six findings applied:
  - Alias keys are classified exact by the **raw** key, so a padded key is recognized but
    never outranks the unpadded spelling; order no longer matters.
  - The alias mutations refuse to save over a preferences file that could not be read
    (`loadFailed` on the load result, `PreferencesUnreadableException`), while recoverable
    malformed entries are still cleaned up by the save.
  - The store now applies the dialog's preservation rule: reject an edit that would hide
    another root's visible name, allow one that restores a hidden name.
  - Both widget fixtures normalize alias keys with `p.normalize`, so they hold on Windows
    where roots normalize to backslashes.
  - The archived plan's checkboxes are ticked; all phase work was completed and reviewed.
  Sabotage checks: classifying on the trimmed key fails the padded-key test, and removing
  the fatal guard fails the unreadable-file test. The alias tests moved to
  `test/services/discovery_preferences_alias_test.dart` because the store suite crossed
  the 700-line cap.

- 2026-12-10 — POST-PR NITPICK (CodeRabbit), applied: the preservation-loop test was passing
  through the earlier target-demotion check, not the loop — removing the loop left it
  green. Replaced with the suggested fixture (`first` aliased `x`, `second` aliased
  `first`, renaming `first` to `first`, where the target's derived label equals the
  requested name so only the loop can reject), and the old fixture kept as a collision
  case. That exposed a second gap: removing the target check left the collision test green
  because the loop caught it, so a derived-label collision case (other root has no alias)
  now isolates the target check. Both branches fail when their guard is removed.

- 2026-12-10 — FULL-PR REVIEW CLEARED: `opencode-go/muse-spark-1.3-contributor` (xhigh;
  substitute for `tinsel-alpha-free`, which reported model unavailable) verified the
  display-only boundary, resolver termination and uniqueness, store hygiene, dialog/store
  validation parity, accessibility, Windows coverage, and bookkeeping. Four nits applied:
  the fatal-read guard is now wired into **every** mutation (not just aliases), so no path
  can save defaults over an unreadable file; `removeProjectRoot` normalizes alias keys on
  both sides when dropping them; the dialog's dead alias-lookup fallback is removed; and
  the archived record no longer states a stale test count as current.

- 2026-12-10 — CALLER REVIEW (CodeRabbit) applied: the fatal-read guard widened in the previous
  round made preference mutations able to throw, so three call sites now handle that refusal.
  `_removeManualConfig` restores the selected config id alongside the config on a failed
  removal; `_removeProjectRoot` catches a refused removal and reports it instead of dropping
  the error from an `unawaited` future; and `ConfigEditor._toSetState` reports a failed
  enable/disable instead of letting the exception escape an async callback, leaving the mode
  unchanged. Each has a widget test that fails when its fix is removed.

- 2026-12-10 — CALLER FIX REVIEW: two independent reviewers. `opencode-go/subq-savant-1.4-free`
  CLEARED WITH NITS: verified all three fixes and all three new tests were load-bearing by
  reverting each fix in a scratch copy (never the shared tree), confirmed the fakes extraction
  preserved behaviour with no lost tests, and ran every gate. `opencode/seaglass-alpha-free`
  returned CHANGES REQUIRED for one race the commit did not introduce: `_removeManualConfig`
  awaited the discard prompt and then snapshotted/cleared whatever config was active, so a
  concurrent selection change during the prompt could clear an unrelated config. Fixed by
  re-checking `_activeConfigId == configItem.id && _hasUnsavedChanges` after the prompt; the
  window is only reachable by concurrent async completion (the modal blocks taps), so the
  guard is covered by inspection rather than a widget test. Both reviewers independently
  flagged `RecoveryHandler`'s silent removal failure as out of scope; recorded in `TO_DO.md`
  under the aliases review deferrals.

- 2026-12-12 — DRAFT-PRESERVATION REVIEW (CodeRabbit) applied: the removal flow used to clear
  the editor as soon as the discard prompt was confirmed, so the editor died while the
  preference write was in flight and a refusal came back to an emptied editor — the draft
  was already gone, and the previous round's test only passed because it completed the
  future before a frame rendered. The editor now stays mounted until the removal settles,
  wrapped in an `AbsorbPointer` (always present, so toggling it cannot remount the editor
  and drop the draft it is meant to keep) and is cleared only after a successful removal.
  The recovery dialog's removal path now reports a refused removal and restores the prior
  selection instead of swallowing it, which closes the deferral recorded in `TO_DO.md`.
  Tests assert the draft survives a rendered pending frame, that the editor is inert while
  pending, and that the recovery failure surfaces and restores.

- 2026-12-12 — DRAFT-PRESERVATION NITS applied after `opencode-go/subq-savant-1.4-free`
  cleared the fix: the recovery restore now only runs when the same load generation is
  current and no newer selection appeared, the pending flag became a counter so overlapping
  removals cannot re-enable the editor early, the "read-only" comment became the accurate
  "pointer-inert" (AbsorbPointer does not stop typing into a focused field, and there is no
  keyboard save shortcut), and the recovery failure test now models production state (the
  failed load clears the selection before the dialog), so it asserts the reported failure
  rather than a synthetic restore. A second reviewer was substituted after
  `opencode/seaglass-alpha-free` and `particle-1:free` both reported unavailable; the free
  slug is now paid-only, so it was not spawned.
- 2026-12-12 — DELTA REVIEW follow-up: Savant's re-check found that the counter's decrement was
  ungated, so a non-active-row removal could release a hold it never took and re-enable the
  editor while an active removal was still in flight. Each call now records whether it took
  the hold (`heldRemoval`) and releases only its own, and the guarded restore branch gained a
  harness test (a selection that existed is put back) so it cannot rot. The mixed-overlap path
  gained a widget test: two manual rows, the non-active one's removal finishing first, asserting
  the active removal's hold still absorbs the editor. The shared fake store now takes per-path
  gates so one removal can be completed while another is pending; the test fails when the
  decrement is ungated.

- 2026-12-12 — HOLD SCOPING REVIEW (CodeRabbit) applied: the removal hold was a shell-wide
  counter, so opening a different config while a removal was pending left the new editor
  inert too. It is now a per-config count (`Map<String, int>`) keyed by config id, and the
  `AbsorbPointer` only absorbs when the displayed config is the one with a pending removal;
  each invocation still releases only its own hold. Added `a pending removal only freezes the
  config it belongs to` (open B while A is pending, assert B's editor is usable and survives
  A's completion); it fails when the absorb condition is made shell-wide. The overlap test's
  fixtures now normalize their paths through `p.normalize` for the store list, gate keys,
  removal arguments, and row finders, since the Windows CI job is the only place that path
  handling can actually be exercised. Follow-up within the same commit: `p.normalize('/tmp/…')`
  still yields the driveless `\tmp\…` under the Windows style, so the fixtures are now built
  with `p.normalize(p.join(Directory.systemTemp.path, …))` instead of normalizing a POSIX
  literal. The two hold-scoping/overlap tests moved to
  `test/widgets/manual_removal_test.dart` to stay under the 700-line file cap.

## Phases & checklist

### Phase 1: Persistence and store API

- [x] Add `projectRootAliases` to `DiscoveryPreferences`: field, default, `fromJson`
      (string→string only, `Map.unmodifiable`), `toJson`, `copyWith`, `props`, and the
      `knownKeys` set — that set is a **local `const` inside `fromJson`**
      (`lib/models/discovery_preferences.dart:19-24`), not a class member, so it must be
      edited in place or promoted; forgetting it files aliases into `extraFields`.
- [x] Add `setProjectRootAlias(String rootPath, String? alias)` to
      `IDiscoveryPreferencesStore` and `DiscoveryPreferencesStore`; validate per D3 inside
      the serialized action, after `load`.
- [x] Make `removeProjectRoot` drop the alias in the same save.
- [x] Implement load-time hygiene per D7: non-object fallback, rekeying by `_pathDedupKey`
      with the documented tie-break, value validation, orphan pruning, and the five warning
      categories.
- [x] Update all eight fakes with a stub that throws `UnsupportedError` so an accidental call
      fails loudly rather than silently no-oping.
- [x] Tests: set and read back; **null and blank input clear** (not reject); reject
      non-absolute, outside-test-root, and unregistered roots for a set; clearing an orphan
      succeeds; trim leading/trailing whitespace; reject 61 code points and C0/C1 control
      characters including leading/trailing tabs and newlines; a **persisted** blank value is
      dropped on load while a blank setter clears; removing a root removes its alias; legacy
      file without the key loads `{}` with no warnings; malformed values dropped with the
      right warning; orphan alias dropped; duplicate keys merged; unknown top-level keys still
      survive a save.
- [x] New Windows-only test for case-variant alias keys, added to the Windows CI test list.

### Phase 2: Collision-safe label resolution

- [x] Extract the existing derived-label escalation so it is callable, then add the public
      `effectiveRootLabels` helper implementing D4's iterate-until-unique algorithm.
- [x] Extend `sidebarLabelFor` with `projectRootAliases` and resolve through the helper;
      keep the derived-label output byte-identical when no aliases exist.
- [x] Tests: alias replaces the derived label; no alias keeps current output exactly; alias
      applies only to its root including nested roots; **three-way collision**; **demotion
      that creates a secondary collision**; alias equal to another root's derived label;
      collision introduced by adding a root; case-differing aliases both render; the returned
      map is always unique and in input order; user/manual scopes still get no prefix.

### Phase 3: Plumbing and sidebar rendering

- [x] Add `projectRootAliases` to `DiscoveryResult` (default `const {}`, included in `props`).
- [x] Populate it in `DiscoveryController._runDiscovery`; add a `setProjectRootAlias`
      mutation that writes then refreshes, matching the other preference edits.
- [x] Pass it through `ShellSidebar` into `sidebarLabelFor`.
- [x] Confirm `buildOverviewModel` and `ConfigOverviewScreen` are untouched and the report
      snapshot still passes.
- [x] Widget tests: a project-scope row renders the alias above the tool label; the subtitle
      stays the canonical path; selection still activates by `id`; narrow width wraps the
      alias rather than ellipsizing.

### Phase 4: Rename controls

- [x] Add `lib/widgets/project_alias_dialog.dart`: a **labelled** text field prefilled with
      the current alias, the derived label as hint text, Reset/Clear, and inline errors for
      length, control characters, and collisions (validated through `effectiveRootLabels`
      including the pending edit).
- [x] Extend `ManageProjectRootsDialog`: show the canonical path on each row (so a renamed
      root stays identifiable), display the current alias, and add an edit action with a
      tooltip and semantic label.
- [x] Wire save/clear through `DiscoveryController.setProjectRootAlias` with **awaited**
      callbacks and visible failure handling (error snackbar on write failure), rather than
      leaving store errors to an unawaited future.
- [x] Focus behaviour: opening the editor focuses the field; validation errors are announced
      via the field's error text, not colour alone.
- [x] Widget tests: edit applies; clear restores the derived label; duplicate and
      over-length input are blocked with visible messages; write failure surfaces an error;
      the canonical path stays visible.

### Phase 5: Docs, version, and archival

- [x] `CHANGELOG.md` — user-facing entry: aliases, where they appear, and that the canonical
      path and discovery behaviour are unchanged.
- [x] `CHANGELOG.dev.md` — storage shape, one-method API, resolver algorithm, load hygiene,
      and the eight-fake cost.
- [x] `VERSION` → `0.3.0`, `pubspec.yaml` → `0.3.0+5`.
- [x] Confirm `docs/supported-tools.md` needs no change (it does not document sidebar
      labelling today).
- [x] Record chunk clearances, set status `complete`, remove the `TO_DO.md` entry, and
      archive this plan as the **last** commit on the feature branch.

## Verification

- [x] `flutter analyze --fatal-infos` — clean
- [x] `dart format --output=none --set-exit-if-changed .` — clean
- [x] `flutter pub run dart_code_linter:metrics analyze lib --set-exit-on-violation-level=warning`
- [x] `flutter test` — full suite, including the eight updated fakes
- [x] `flutter test --coverage` plus the `Tests` job's `Check coverage (min 80%, excluding
      vendor)` step from `.github/workflows/ci.yml`
- [x] `python3 ci/scripts/check_doc_links.py --internal-only --catalog-strict` and
      `python3 ci/tests/test_check_doc_links.py`
- [x] `bash hooks/scripts/check_file_length.sh` on every changed Dart file
- [x] Windows job runs the new alias case-variant test
- [x] Reasoning check: grep proves the alias map is referenced only by the store, the label
      helper, the controller, `DiscoveryResult`, and the alias UI — not by
      `DiscoveryRequest`, `DiscoveredConfig`, dedupe, or the report
- [x] Legacy-file check: a preferences file written before this change loads with no aliases,
      no warnings, and unchanged roots

## Open questions

None outstanding. Resolved during review:

- Alias length cap: **60 Unicode code points**, measured with `String.runes.length`.
- Duplicate policy: **set-wide iterative demotion** (D4), not single-pass.
- Edit affordance: a per-row pencil in the project-roots dialog; not inline in the sidebar.

## Risks

| Risk | Likelihood | Impact | Mitigation |
| --- | --- | --- | --- |
| An alias leaks into matching or identity | low | high | Aliases never enter `DiscoveryRequest`, `DiscoveredConfig`, or the report; a verification grep and tests assert `id`/`filePath` are unchanged. |
| Resolver fails to terminate or still yields duplicates | low | high | Demotion strictly shrinks the alias set and the all-derived state is unique; tests cover three-way and secondary collisions. |
| Windows case-variant keys desync from `projectRoots` | medium | medium | Rekey on load by `_pathDedupKey` to the registered spelling, with a dedicated Windows test in the Windows CI job. |
| Hand-edited blank/oversized alias renders an empty or absurd prefix | medium | low | The same value validation runs on load, dropping invalid values with a warning. |
| Eight fakes drift and mask a real interface change | medium | low | One interface method; stubs throw `UnsupportedError` so an accidental call fails loudly. |
| Rename control mistaken for a filesystem rename | low | medium | The dialog shows the canonical path and the action is worded as a display name; docs state the path is unchanged. |
| Legacy or hand-edited files fail to load | low | high | Additive, tolerant parsing mirroring the existing path-list handling, with an explicit legacy-file test. |
| Scope creep into file-level aliases or report changes | medium | medium | Out of scope above; raise as a finding instead of expanding a chunk. |

## Completion steps (when status = complete)

1. Update plan status to `complete`, recording chunk clearances, the alias API, the resolver
   behaviour, and the full-branch review verdict.
2. Log in `CHANGELOG.md` (user-facing) and `CHANGELOG.dev.md` (decisions).
3. Bump `VERSION` and `pubspec.yaml` to `0.3.0` / `0.3.0+5`.
4. Remove the linked `TO_DO.md` entry.
5. Move this file from `plans/active/` to `plans/archive/` as the **last** commit on the
   feature branch, so the archival rides in the implementation PR.
