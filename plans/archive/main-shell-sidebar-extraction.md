# Plan: Main Shell Sidebar Extraction

Last reviewed: 2026-12-07
Date: 2026-12-07
Author: maintainers
Status: complete
Linked issue/PR: n/a
Tracking: completed

## Goal

Bring `lib/screens/main_shell.dart` back under the 700-line pre-commit cap with real
headroom, by extracting the sidebar pane and the project-roots dialog into focused
widgets. The file is the app's main shell and the pane most likely to grow next (it just
gained project-root labels); at 687 lines it has 13 lines of room, so the next edit to
it fails `hooks/scripts/check_file_length.sh` before it can land.

The widget tree, layout, and user-visible behaviour stay the same. Extracting the sidebar
into a `ConsumerWidget` that watches its own providers does narrow the rebuild scope from
the whole `Area` to the sidebar subtree — identical output, but a real structural change
worth naming rather than calling a pure move.

## Out of scope

- Any user-visible behaviour, layout, styling, or semantics change.
- Any state-management change — no new Riverpod notifiers or controllers.
- Extracting the editor/content pane or the `_MainShellState` methods (`_loadConfig`,
  `saveConfig`, `showHistoryModal`, `_showAddManualPathDialog`, and the rest). They are
  state-coupled and would need callbacks or a controller; that is a separate decision
  and is not needed to clear the cap.
- Rewriting or thinning existing tests. They must pass unchanged.
- A `TO_DO.md` **Next Up** entry. The queue is at its 3–5 cap and this item is expected
  to close as soon as it lands. A linked body entry is still added, because `AGENTS.md`
  requires every plan in `plans/active/` to have one.

## Current-state baseline (2026-12-07)

- `lib/screens/main_shell.dart` is **687 lines**; `hooks/scripts/check_file_length.sh`
  sets `MAX_LINES=700` and fails above it.
- `_controller` is a `late final MultiSplitViewController` field at line 371. Its first
  `Area(size: 250, min: 200, builder: ...)` spans **lines 373–500**; the builder body is
  **lines 377–498** (~122 lines).
- That body is a `Material` → `Column` of: the test-root banner (`testRootPathProvider`),
  `ShellSidebarHeader` with six callbacks, and an `Expanded` wrapping
  `discoveryControllerProvider`'s `when(...)` with a warning banner and a
  `ListView.builder` of `SidebarItem`.
- Sidebar dependencies: `_activeConfigId` (`String?`), `_loadConfig`
  (`Future<void> Function(DiscoveredConfig)`), `_removeManualConfig` (`Future<void>
  Function(DiscoveredConfig)`), `_toggleOverview`, `_showAddManualPathDialog`,
  `_showAddProjectRootDialog`, `_showManageProjectRootsDialog`, `_openBackupsFolder`,
  plus `discoveryControllerProvider`, `testRootPathProvider`, `sidebarLabelFor`, and
  `iconForToolId`.
- `_ManageProjectRootsDialog` is a leaf `ConsumerWidget` at **lines 634–687** (~54
  lines) taking a single `onRemove` callback.
- `ShellSidebarHeader` already lives in `lib/screens/shell_sidebar_header.dart`, so
  `lib/screens/` is the established home for shell sub-widgets.

Coverage that protects this refactor:

- `test/widget_test.dart` — **the real safety net for the moved pane.** It covers the
  test-root banner (`shows the persistent test-root mode banner`, asserting
  `TEST ROOT MODE — $testRoot`), the warning banner (`renders warnings alongside
  discovered configs`), the project-roots dialog (`removes a project root via the
  "Manage Project Roots" dialog`), plus add-manual-path, add-project-root, backups-menu,
  and removal-confirmation cases.
- `test/widgets/main_shell_project_labels_test.dart` (302 lines) — root labels, narrow
  width, scope cases, selection identity.
- `test/widgets/main_shell_feedback_test.dart` (192 lines) — empty state, add-manual-path
  snackbar, overview toggle, select-exits-overview.

The two `main_shell_*` files alone would **not** catch a dropped test-root banner, a lost
warning banner, or a broken project-roots dialog; those live in `test/widget_test.dart`.

## Approach

Two extractions, one per chunk, each leaving the shell wiring as a single call site.
Move the code rather than restructure it. The split between the two state sources is
deliberate and worth stating precisely, because it differs from a plain "pass everything
in" extraction:

- The shell passes **callbacks and selection state** as constructor arguments —
  `onSelect`, `onRemoveManualConfig`, the header actions, refresh, and
  `activeConfigId` — exactly as it wires them today.
- The extracted widgets **watch the provider state they render themselves**:
  `ShellSidebar` watches discovery and test-root state, and `ManageProjectRootsDialog`
  watches the project roots. That is what narrows rebuilds to those subtrees instead of
  the whole shell, and it is the only structural change from the original inline code.

The existing tests exercise both extracted widgets end-to-end and act as the regression
net.

The alternative — a Riverpod controller owning sidebar state — was rejected: it would
change state ownership for a line-count problem, and `TO_DO.md` already records that a
split-brain controller is not worth it unless a concrete testability gap appears.

### Alternatives considered

| Option | Why not chosen |
| --- | --- |
| Move `_MainShellState` methods into a controller/notifier | Changes state ownership to solve a line-count problem; `AGENTS.md` allows widget-level orchestration, and `TO_DO.md` already records a controller as not worth it absent a testability gap. |
| Extract only the dialog (~54 lines) | Leaves the file near 633 lines — still only ~67 lines of headroom for the pane that actually grows. |
| Extract only the sidebar (~124 lines) | Works, but leaves the dialog in place and gets less headroom for the same review cost. |
| Inline `const` widgets to shrink formatting | Cosmetic, brittle, and reverses the deliberate `trailing_commas: automate` convention. |
| Raise `MAX_LINES` | Hides the growth instead of addressing it, and the cap is a deliberate repo rule. |

## Proposed file changes

```text
lib/screens/shell_sidebar.dart                — new: ShellSidebar ConsumerWidget holding the
                                                Material/Column, test-root banner, header,
                                                warning banner, and SidebarItem list
lib/screens/manage_project_roots_dialog.dart  — new: public ManageProjectRootsDialog moved
                                                verbatim (renamed from the private class)
lib/screens/main_shell.dart                   — sidebar Area builder body becomes one
                                                ShellSidebar(...) call; dialog call site
                                                updated; imports pruned
```

No test file changes are planned. If a chunk shows the extraction needs a seam the
existing tests cannot reach, that becomes a finding to raise before continuing rather
than a reason to add speculative tests.

### ShellSidebar constructor

```dart
class ShellSidebar extends ConsumerWidget {
  const new({
    required this.activeConfigId,
    required this.onSelect,
    required this.onRemoveManualConfig,
    required this.onShowOverview,
    required this.onAddManualPath,
    required this.onAddProjectRoot,
    required this.onManageProjectRoots,
    required this.onOpenBackups,
    required this.onRefresh,
    super.key,
  });

  final String? activeConfigId;
  final Future<void> Function(DiscoveredConfig item) onSelect;
  final Future<void> Function(DiscoveredConfig item) onRemoveManualConfig;
  final VoidCallback onShowOverview;

  // Nullable to match `ShellSidebarHeader`, which hides the corresponding menu
  // item when a callback is null. The shell passes non-null today, so this
  // preserves the existing seam rather than closing it inside the new wrapper.
  final VoidCallback? onAddManualPath;
  final VoidCallback? onAddProjectRoot;
  final VoidCallback? onManageProjectRoots;
  final VoidCallback? onOpenBackups;
  final VoidCallback onRefresh;
}
```

The shell keeps every `unawaited(...)` wrapper it has today — `onAddManualPath`,
`onAddProjectRoot`, `onOpenBackups`, and `onRefresh` are passed already wrapped, exactly
as `ShellSidebarHeader` receives them now. `onTap`/`onRemove` inside the list keep the
current `() async { await ... }` and `() => ...` shapes.

## Review record

- 2026-12-07 — PLAN REVIEW: `opencode-go/subq-savant-1.4-free` CHANGES REQUIRED at the
  first pass. Blocking: the plan attributed the safety net to the two `main_shell_*` test
  files, which do not cover the test-root banner, the warning banner, or the
  project-roots dialog — all of which live in `test/widget_test.dart`; a dropped banner
  would have passed. Also caught that the plan-only commit had not actually landed
  (a markdownlint hook rejected the `TO_DO.md` anchor placement).
- 2026-12-07 — PLAN REVIEW CLEARED: `opencode-go/subq-savant-1.4-free` re-reviewed at
  `19aa622` and cleared all ten corrections, verifying the constructor contract against
  the real call sites. Three non-blocking nits applied before implementation: use the
  repo's `const new(...)` shorthand, mirror `ShellSidebarHeader`'s nullable callbacks,
  and name the runnable coverage step instead of describing it.

- 2026-12-07 — IMPLEMENTATION CHUNK 1 CLEARED: `opencode-go/subq-savant-1.4-free`
  verified the extracted `ShellSidebar` is equivalent to the deleted block — widget
  order, banner conditions and text, warning-banner styling, empty-state fallback,
  `SidebarItem` mapping, and the loading/error branches all match; every `unawaited`
  wrapper stayed in the shell. `main_shell.dart` went from 687 to **575** lines; the new
  file is 176. 755 tests pass with no test edits, analyze and format clean, coverage
  86.52% (4096/4734, vendor excluded). The plan's builder range was off by one — the body
  is lines 377–498, not 376–499 — corrected here. Two nits noted, both no-ops: the only
  code differences are `dart format` reflows, and the unused `builder: (context, area)`
  parameter predates this work.

- 2026-12-07 — IMPLEMENTATION CHUNK 2 CLEARED: `opencode-go/subq-savant-1.4-free`
  compared the moved dialog's build body against the deleted class and found it
  identical (provider read, empty state, `width: 500`, `shrinkWrap`, `ListTile` styles,
  `IconButton` wiring, actions row, colours); the call site differs only by the class
  rename. The public `super.key` deviation is confirmed necessary.
- 2026-12-07 — IMPLEMENTATION CHUNK 2: extracted
  `lib/screens/manage_project_roots_dialog.dart` (`ManageProjectRootsDialog`), deleting
  the private class from `main_shell.dart` and updating the `showDialog` call site.
  `main_shell.dart` went from 575 to **521** lines. One necessary deviation from
  "verbatim": the class is now public, so it takes `super.key` to satisfy
  `use_key_in_widget_constructors`. 755 tests, analyze and format clean, file-length hook
  and docs-link clean.

- 2026-12-07 — PHASE 3 COMPLETE: final `main_shell.dart` is **521** lines (was 687), with
  `shell_sidebar.dart` at 176 and `manage_project_roots_dialog.dart` at 67. Full gate
  list run on the final state: analyze, format, 755 tests with no test edits, coverage
  86.52% (4096/4734, vendor excluded), docs-link, and the file-length hook. Plan archived,
  `TO_DO.md` entry removed, and the change logged in `CHANGELOG.dev.md`.

- 2026-12-07 — FULL-BRANCH REVIEW: `opencode/opencode/tinsel-alpha-free` CLEARED the
  extraction itself — the moved sidebar and dialog are equivalent to the deleted code,
  the shell wiring is faithful, and no dead code or unused imports remain — but returned
  CHANGES REQUIRED on three documentation inaccuracies: a stale "plan-only at this time"
  changelog entry that is false now that the plan is archived and implemented, a
  `Tracking:` link to a `TO_DO.md` anchor this branch deleted, and a "byte-equivalent"
  claim that overstates a move the formatter reflowed. All three are fixed by amending
  the archival commit; no code change was required.

- 2026-12-07 — POST-PR CORRECTION: Sourcery flagged that the Approach section claimed the
  extracted widgets take "the state they need as constructor arguments", which contradicted
  this plan's own constructor and rebuild-scope sections and the shipped code: callbacks and
  `activeConfigId` are injected, but `ShellSidebar` watches discovery and test-root state and
  `ManageProjectRootsDialog` watches the project roots. Both reviewers of the plan and the
  archived text missed it. Corrected to state the split explicitly.

## Phases & checklist

### Phase 1: Extract the sidebar pane

- [x] Add `lib/screens/shell_sidebar.dart` with `ShellSidebar` using the constructor above.
- [x] Move the `Material`/`Column`/banner/header/warning/list body verbatim — same widget
      order, same styles, same labels, same `sidebarLabelFor` call.
- [x] Replace the builder body (lines 377–498) with a single `ShellSidebar(...)` call,
      keeping `Area(size: 250, min: 200, builder: ...)` in place.
- [x] Prune imports that moved out and leave the rest untouched.

### Phase 2: Extract the project-roots dialog

- [x] Add `lib/screens/manage_project_roots_dialog.dart` with `ManageProjectRootsDialog`
      moved verbatim (plus `super.key`, required once the class became public).
- [x] Update the `showDialog` call site in `main_shell.dart` and delete the private class.
- [x] Prune imports that moved out.

### Phase 3: Verification and archival

- [x] Confirm `wc -l lib/screens/main_shell.dart` and record the actual figure: **521**.
- [x] Confirm the two new files are each well under 700 lines (176 and 67).
- [x] Run the full gate list below.
- [x] Record chunk review clearances in this plan as each chunk lands.
- [x] On completion: set status to `complete`, log in `CHANGELOG.dev.md`, remove the
      `TO_DO.md` entry, and move this file to `plans/archive/` as the last commit on the
      feature branch so the archival rides in the PR.

## Verification

Run on the committed branch state, not on a dirty tree.

- [x] `flutter analyze --fatal-infos` — clean
- [x] `dart format --output=none --set-exit-if-changed .` — clean
- [x] `flutter test` — full suite passes with **no test edits**, including the test-root
      banner, warning banner, and project-roots dialog cases in `test/widget_test.dart`
      (chunk 1 and chunk 2: 755 passing, including the dialog case now rendering through
      `ManageProjectRootsDialog`)
- [x] `flutter test --coverage`, then the `Tests` job's `Check coverage (min 80%,
      excluding vendor)` step from `.github/workflows/ci.yml` (the inline Python check
      over `coverage/lcov.info`) — 86.52% (4096/4734) on the final state
- [x] `python3 ci/scripts/check_doc_links.py --internal-only --catalog-strict` — clean
- [x] `bash hooks/scripts/check_file_length.sh lib/screens/main_shell.dart lib/screens/shell_sidebar.dart lib/screens/manage_project_roots_dialog.dart` — passes on the final state
- [x] `wc -l lib/screens/main_shell.dart` — **521** on the final state, materially below 700

## Open questions

None. Resolved during review:

- The sidebar lives in `lib/screens/shell_sidebar.dart`, matching the existing
  `shell_sidebar_header.dart` rather than `lib/widgets/`.
- `ShellSidebar` watches `discoveryControllerProvider` and `testRootPathProvider` itself,
  matching how `ShellSidebarHeader` already reads providers and keeping the shell wiring
  to one line.

## Risks

| Risk | Likelihood | Impact | Mitigation |
| --- | --- | --- | --- |
| Behaviour or tree drift during the move | low | high | Move verbatim, no restructuring; `flutter test` must pass with no test edits, including the `test/widget_test.dart` banner and dialog cases. |
| Rebuild scope narrows in a way that changes timing | low | low | Output is identical; `ShellSidebar` watches the same providers the pane reads today. |
| Callbacks passed fresh each build cause extra rebuilds | low | low | Pass the same instance methods the shell uses today. |
| Coverage floor (80%) drops because moved code looks uncovered | low | low | The code stays exercised through `MainShell` tests; `flutter test --coverage` is in Verification and CI gates it. |
| Scope creep into the editor pane or state layer | medium | medium | Out of scope above; raise as a finding instead of expanding the chunk. |

## Completion steps (when status = complete)

1. Update plan status to `complete` and record chunk clearances, the final
   `main_shell.dart` line count, and the full-branch review verdict.
2. Log the change in `CHANGELOG.dev.md` (developer-only, no product behaviour change).
3. Remove the linked `TO_DO.md` entry.
4. Move this file from `plans/active/` to `plans/archive/` as the **last** commit on the
   feature branch, so the archival rides in the implementation PR.
