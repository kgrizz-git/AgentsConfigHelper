# Plan: Project Workspace Labels

Last reviewed: 2026-12-03
Date: 2026-12-02
Author: maintainers
Status: implemented and archived 2026-12-03 — project workspace root labels implemented on `feat/project-workspace-labels`
Linked issue/PR: #97 (plan merged); implementation merged in #98
Tracking: [TO_DO.md — Project workspace aliases](../../TO_DO.md#project-workspace-aliases)

## Outcome

Make project-scope sidebar entries identify which registered project root produced
them, so multiple roots no longer repeat indistinguishable tool/file labels. A
project-scoped entry should render its root label on a separate line above the existing
tool/file label, while its canonical path and file identity remain unchanged. Aliases,
renaming, and preference persistence are future follow-ups, not this slice.

## Why this slice

The discovery model already carries the scanned project roots, but the sidebar does not
surface root attribution. When two project roots contain similarly named or same-tool
configuration files, the compact sidebar title repeats the same tool label and forces
the user to compare long, potentially truncated paths. A small display-only label slice
fixes the immediate ambiguity without changing discovery identity, matching, or
preferences.

## Current-state baseline (2026-12-02)

- `DiscoveryResult.projectRoots` carries the scanned normalized project roots.
  `DiscoveryController` populates it from `DiscoveryPreferences.projectRoots`
  (`lib/state/providers.dart`).
- `MainShell` builds each sidebar row from:
  - `title: configItem.sourceLabel` (`lib/screens/main_shell.dart`, sidebar
    `ListView.builder`).
  - `subtitle: configItem.filePath`.
  - no project-root-derived title logic.
- `sourceLabel` is the owning tool display name for catalog-backed configs, not the
  project root or usually the file name. It is `Unknown configuration` only for some
  unmatched manual paths.
- `DiscoveryPreferencesStore` already normalizes and deduplicates project roots and
  stores them as canonical path strings. Matching behavior depends on those canonical
  paths.
- There is no existing sidebar label helper and no alias/rename API.
- The overview report already contains the exact “most specific root wins” matching logic
  in `lib/reports/config_overview_report.dart`: `_findProjectRoot`
  (`lib/reports/config_overview_report.dart:239-250`) chooses the longest containing
  root so nested files are not attributed to an outer root. Existing coverage lives at
  `test/reports/config_overview_report_test.dart:572-625`.
- The overview report also already renders project-scope display paths as
  `<root-basename>/<relative-path>` in `_displayPath`
  (`lib/reports/config_overview_report.dart:205-223`). The sidebar’s proposed separate
  `<root-label>` line above `<tool-label>` convention is intentionally different and is
  a compact sidebar affordance, not a replacement for the report’s display path;
  unifying them is out of scope.
- Project-scope identity is unaffected by any proposed display label:
  `DiscoveredConfig.id` remains `kind:normalizedPath`.

## Scope

### In scope

- A deterministic, pure-Dart label model that produces a sidebar display label for a
  `DiscoveredConfig`.
- An optional `SidebarItem` root-label slot so root and tool labels render as separate
  lines at narrow sidebar widths.
- A pure-shared project-root matcher used by both the sidebar label helper and the
  overview report’s existing nested-root logic, extracted without behavior change.
- A root-derived separate line for project-scope entries only, for example
  `workspace-a` above `Cursor Agent`.
- Correct selection of the most specific containing project root, including nested
  roots.
- Human-readable duplicate root label disambiguation with escalating parent segments.
- Unit tests for the pure label helper and extracted root matcher.
- Widget tests for the sidebar display, including distinct roots and unchanged
  user-scope/manual behavior.
- A CI change to add the new path-sensitive helper test file to the Windows job, as
  described under Validation and gates.
- Updating the focused `TO_DO.md` entry to link this plan and to retain the alias
  follow-up as separate deferred work.

### Out of scope

- Any implementation beyond the approved display-only slice in this branch. User approval
  was given; implementation proceeds in reviewed chunks.
- User-editable project aliases, rename controls, alias persistence, and migration.
- Changing `DiscoveredConfig.id`, discovery matching, `DiscoveryPreferences`,
  project-root add/remove behavior, or report/overview classification.
- New sidebar grouping, sorting, filtering, root chips, icons, or path shortening.
- Automatic inference of a root for files not discovered through the scanned roots.
- Any policy-card, parser, catalog, or permissions-kind behavior.

## Design

### Pure label and root-matching helpers

Add small pure-Dart helpers, for example in
`lib/services/project_root_labels.dart`:

```dart
class SidebarLabel {
  const SidebarLabel({this.rootLabel, required this.title});

  /// Null for entries that are not project-root attributed.
  final String? rootLabel;

  /// The existing tool/file label to render under the root label.
  final String title;
}

SidebarLabel sidebarLabelFor({
  required DiscoveredConfig item,
  required List<String> projectRoots,
});
```

`sidebarLabelFor` must not concatenate the root and tool label into one ellipsized
string. It returns the root derivation and tool label separately so `SidebarItem` can
render them as separate lines. `mostSpecificProjectRootFor` remains the shared matcher
and must replace the private `_findProjectRoot` matcher in
`lib/reports/config_overview_report.dart` as a behavior-preserving extraction. The
existing nested-root report test remains the regression guard; the report must not
change behavior. This avoids two divergent longest-match implementations.

The helpers must not perform file I/O, mutate inputs, or depend on Riverpod/Flutter.
`mostSpecificProjectRootFor` accepts raw roots and normalizes them internally, which is
idempotent. The overview report currently passes already-normalized roots, so replacing
`_findProjectRoot` does not move the report’s normalization boundary.

Rules:

1. If `item.scope != ConfigLocationScope.project`, return `item.sourceLabel`
   unchanged. User-scope entries and manual-scope paths without a catalog project
   match must not gain a root label. A manually added file whose registry match has
   `scope: project` follows the project rule, because discovery persists
   `fromManual: true` even for project-scope catalog matches.
2. Normalize the item path and each project root with `package:path`, using the same
   normalized-path semantics already used elsewhere in discovery and reporting. Do not
   rewrite `DiscoveredConfig`.
3. Determine the containing roots with existing `p.isWithin` semantics and pick the
   longest normalized root as the most specific match. This matters for nested roots:
   `/tmp/root` and `/tmp/root/inner` should attribute `/tmp/root/inner/...` to
   `inner`, not `root`. List order in tests must be outer-first to prove this rule.
4. Build root labels from the set of unique normalized roots, not from the item path:
   - start with the final path segment, e.g. `workspace-a`;
   - if the root has no useful final segment, such as `/`, use the normalized root
     string as the fallback label, even if that renders as `/`;
   - if two or more labels are still identical, progressively prepend one more parent
     segment, e.g. `src/app` then `alpha/src/app`, until every label is unique or the
     full normalized root is reached; escalation terminates at the full normalized root;
   - deduplicate identical normalized roots before labeling.
   Display segments must be joined with a canonical `/` separator, independent of host
   path style, so `alpha/src/app` is the same label on POSIX and Windows. Root-fallback
   strings remain host-normalized path strings.
   For example, `/x/alpha/src/app` and `/y/beta/src/app` become
   `alpha/src/app` and `beta/src/app`, not `src/app`.
5. Return a `SidebarLabel` whose `rootLabel` is the derived unique root label and whose
   `title` is `item.sourceLabel`. Do not concatenate them into one string.
6. If a project-scope item has no containing registered root, return
   `SidebarLabel(rootLabel: null, title: item.sourceLabel)`. Do not infer a project
   root from the file path.

### SidebarItem narrow-width strategy

`SidebarItem` must gain an optional root/title-prefix slot, for example
`titlePrefix`, rendered as a separate line above `title`. This is required so a long
root label cannot hide the tool/file label and cannot truncate two distinct roots to the
same visible string.

Rules:

- The root label line must wrap rather than silently end-ellipsize whenever it does not
  fit the sidebar width. It may use a bounded number of lines if necessary, but the
  minimum-width widget test must prove distinct root labels are not collapsed to the
  same visible text.
- The tool/file label (`title`) remains its own line below the root label and may use
  normal ellipsization independently.
- The full canonical `configItem.filePath` remains the `subtitle` value, but the
  subtitle may ellipsize at narrow widths. Preserving full path visibility is not
  required unless the implementation also specifies bounded subtitle wrapping and a
  corresponding minimum-width test.
- If the product later wants a full-text hover/semantics affordance, expose the complete
  root label, tool label, and path there; this plan only requires visible distinction at
  the minimum width.

### MainShell wiring

In the sidebar item builder, compute the display label through the helper:

```dart
final label = sidebarLabelFor(
  item: configItem,
  projectRoots: result.projectRoots,
);

return SidebarItem(
  titlePrefix: label.rootLabel,
  title: label.title,
  subtitle: configItem.filePath,
  // ...
);
```

Keep the `subtitle` as the canonical `configItem.filePath`. No root-derived text is
added to the subtitle, because the full path is the secondary disambiguator and should
remain stable. The subtitle may ellipsize at narrow widths; full path visibility is not
a minimum-width assertion in this slice.

The builder may compute the label inline per item. The number of project roots and
sidebar items is small; no caching or indexing is needed. If future profiling shows
path-prefix matching is hot, hoist root matching out of the builder, but that is not
part of this slice.

### Deferred alias follow-up

User-editable aliases remain deferred. If promoted later, aliases must:

- be keyed by the canonical normalized project root path, never by alias text;
- preserve canonical path matching and discovery identity;
- store alias data additively in `DiscoveryPreferences` with explicit `null`/empty
  handling;
- handle duplicate aliases unambiguously;
- include migration/default tests and widget coverage before any rename control is
  exposed.

This plan ships root labels only and keeps aliases as durable `TO_DO.md` follow-up.

## Test strategy

### Pure helper tests

Add `test/services/project_root_labels_test.dart`:

- `mostSpecificProjectRootFor` and `sidebarLabelFor` cases:
  - a single project root returns `SidebarLabel(rootLabel: 'workspace-a', title: '<sourceLabel>')`;
  - nested roots choose the most specific root, with the outer root listed first to
    prove longest-match rather than list order;
  - duplicate final segments disambiguate with progressively prepended parent segments,
    including a case where one parent context still collides, e.g. `/x/alpha/src/app`
    and `/y/beta/src/app`;
  - sibling-style roots such as `/root` and `/root2` do not match by naive prefix
    comparison;
  - an empty `projectRoots` list returns `sourceLabel`;
  - a project-scope item outside every root returns `sourceLabel`;
  - a project root with no useful final segment deterministically falls back to its
    normalized root string.
- `sidebarLabelFor(...).title` scope cases:
  - a user-scope item returns `sourceLabel`;
  - a manual-scope item returns `sourceLabel`;
  - a project-scope catalog match that also has `fromManual: true` follows the project
    rule, matching real `RegistryPathMatching` behavior;
  - explicit `isPermissions`-style unrelated model flags do not affect labels.
- Normalization/idempotence:
  - already-normalized roots are not rewritten;
  - the helper does not mutate the item or roots.

`package:path` uses the host path style, so these tests exercise the host semantics on
the runner. Expected root strings must be derived with `p.normalize`, `p.relative`, or
another host-style-aware helper rather than POSIX literals, so the same file can pass on
Windows when added to the Windows job. Windows coverage requires adding this test file to
the Windows job; see Validation and gates.

### MainShell widget tests

Add `test/widgets/main_shell_project_labels_test.dart`:

- Override `discoveryPreferencesStoreProvider` to return a fake store whose
  `DiscoveryPreferences.projectRoots` contains two roots, because
  `DiscoveryController._runDiscovery` rebuilds `DiscoveryResult.projectRoots` from
  preferences and ignores the service result’s `projectRoots`. Use the existing fake
  store pattern from `test/widget_test.dart` rather than relying on a fake
  `DiscoveryResult` with roots.
- Stub the discovery service to return two same-tool project-scope configs under those
  roots and assert both full root labels render as distinct `titlePrefix` lines while
  both tool/file labels remain visible.
- Assert a user-scope config does not render a root prefix.
- Assert a manual-scope/non-catalog config does not render a root prefix.
- Assert selecting a row still loads by `DiscoveredConfig.id` and
  `configItem.filePath` remains the rendered subtitle value. Do not assert that the
  entire path is visible at minimum width.
- At the sidebar’s concrete minimum width, assert that distinct root labels are not
  collapsed into the same visible text and the tool/file label is not hidden by the
  root label. Assert the layout does not throw an overflow. The implementation must not
  rely on a single ellipsized title containing both the root and tool label.

### Regression coverage

- Existing `main_shell`, overview report, discovery, and preferences tests must remain
  green after the behavior-preserving `mostSpecificProjectRootFor` extraction.
- The existing nested-root overview test remains the regression guard for report root
  matching.
- No changes are expected to `DiscoveredConfig`, discovery matching,
  `DiscoveryPreferences`, `ConfigService`, or policy cards beyond the display-only
  helper, the optional `SidebarItem` root-label slot, and the behavior-preserving report
  matcher extraction.

## Docs and metadata

### Plan branch

- Add this plan under `plans/active/`.
- Link the focused `TO_DO.md` entry to this plan.
- Keep the alias exploration as a separate follow-up bullet.
- Add a developer-changelog entry under `CHANGELOG.dev.md` for plan-only additions,
  following the existing precedent that records new focused plans as plan-only entries.

### Implementation follow-through

When the user later approves implementation:

- Update `CHANGELOG.md` under Added or Changed for the user-visible sidebar behavior.
- Update `CHANGELOG.dev.md` for the helper, extraction, wiring, tests, and any CI change.
- Bump `VERSION` and `pubspec.yaml` together per
  `policies/changelog-conventions.md` for the shipped user-visible behavior.
- Keep the alias follow-up open in `TO_DO.md` unless it is separately planned and
  completed.
- In the final pre-merge implementation commit, after validation, review, and changelog
  follow-through:
  1. move this plan from `plans/active/` to `plans/archive/`;
  2. remove the completed root-labels `TO_DO.md` entry and retain the alias follow-up;
  3. record the plan archival in `CHANGELOG.dev.md`.
- Do not archive directly on `main`.

## Validation and gates

Every future implementation change must pass:

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
flutter pub run dart_code_linter:metrics analyze lib --set-exit-on-violation-level=warning
python3 ci/scripts/check_doc_links.py --internal-only --catalog-strict
```

CI enforces a minimum 80% coverage floor when running `flutter test --coverage` and
checking `coverage/lcov.info`; the new pure helper must be fully covered by
`test/services/project_root_labels_test.dart`.

The full `flutter test` suite runs on `ubuntu-latest` in CI. The Windows job originally
ran only `test/services/file_operations_atomic_windows_test.dart`. Because
`package:path` is platform-sensitive, the implementation PR had to add
`test/services/project_root_labels_test.dart` to the Windows job so the helper assertions
run with Windows path semantics; this was required, not optional. It shipped, and a later
post-push follow-up added `test/services/project_root_labels_windows_test.dart` for
drive-letter and UNC roots.

No analyzer/lint/check suppressions. The plan-only branch only needs diff checks,
markdownlint/pre-commit, and docs-link coverage as applicable.

## Acceptance criteria

- [x] The plan is reviewed and cleared.
- [x] Project-scope sidebar entries show a project-root label above the tool/file label;
      user-scope and manual-scope/non-catalog entries do not gain one.
- [x] At the minimum sidebar width, distinct root labels do not collapse to the same
      visible text and the tool/file label remains visible.
- [x] The most specific containing root is selected for nested roots.
- [x] Duplicate root labels disambiguate by escalating parent segments, not merely one
      parent segment.
- [x] `configItem.filePath` remains the `subtitle` value and `DiscoveredConfig.id`
      behavior is unchanged. The full canonical path is not guaranteed to remain fully
      visible when the sidebar is at its minimum width.
- [x] Pure helper and MainShell widget tests cover the new behavior and edge cases,
      including preference-sourced roots in widget tests.
- [x] The shared root matcher extraction preserves overview report behavior.
- [x] `TO_DO.md` links the archived plan and records aliases as deferred follow-up.
- [x] `CHANGELOG.dev.md` records this plan-only addition.
- [x] Format, analyze, full tests, metrics, docs-link, coverage, and CI are green after
      implementation.
- [x] Every implementation chunk is reviewed by the requested reviewers before the next
      chunk starts.

## Implementation steps

1. Approve the plan through review.
2. Implement in reviewed chunks after user approval; each chunk is reviewed by the
   requested reviewers before the next chunk starts.
3. Add the pure root matcher and label helper with unit tests.
4. Replace the overview report’s private nested-root matcher with the shared helper as
   a behavior-preserving extraction.
5. Wire `MainShell` and `SidebarItem` to the sidebar label helper with a separate
   root-label line, and add widget tests that source roots from preferences.
6. Add the new helper test file to the Windows CI step.
7. Update docs/changelogs/version and `TO_DO.md`.
8. Run the full validation gates and open the implementation PR.
9. In the final pre-merge implementation commit, move the plan to `plans/archive/`,
   remove the completed root-labels `TO_DO.md` entry, keep the alias follow-up, and
   record the archival in `CHANGELOG.dev.md`.

## Risks and decisions

- **Display-only boundary.** The root label must not imply a new identity. Keep
  `DiscoveredConfig.id` and discovery matching unchanged.
- **Ambiguous basenames.** Roots with the same final segment, and roots whose one-parent
  context still collides, must not render identically. Escalating parent segments with a
  normalized-root fallback is required.
- **Narrow-width truncation.** A single ellipsized title cannot preserve both distinct
  root labels and the tool label. Root and tool labels must render separately, and the
  root label must wrap enough to preserve visible distinction at the sidebar’s minimum
  width.
- **Nested roots.** Longest-match semantics are required to avoid attributing a nested
  project file to an outer root.
- **Duplicate matcher drift.** The sidebar helper must use the same longest-match
  matcher as the overview report, extracted without report behavior change.
- **Cross-platform paths.** Use existing `package:path` semantics and run the new helper
  tests on Windows through CI; do not add a new path abstraction or custom Windows
  behavior. The full suite itself remains Linux-hosted, so Windows coverage is an
  explicit required CI step, not an implicit side effect.
- **macOS case-folding.** Project-root deduplication only folds case on Windows, so two
  spellings of one directory on case-insensitive macOS storage can remain distinct and
  produce near-identical labels. That is pre-existing discovery behavior and is out of
  scope for this display-only slice.
- **Alias scope creep.** Aliases require persistence and migration work. Keep them out
  of this display-only slice.
- **No root inference.** If an item is not under a scanned root, the helper must fail
  closed to the existing label rather than guessing a project name.
- **Approval gate.** Production implementation proceeded only after explicit user approval,
  in reviewed chunks.

## Resolved questions

1. **Where should the root label go?** On its own line above the tool/file label, not
   concatenated into the title and not in the subtitle. The tool label is the repeated
   ambiguity; the canonical path remains the subtitle.
2. **Should aliases be included?** No. Root labels are the bounded display slice;
   aliases remain a separate follow-up with persistence and migration requirements.
3. **Should project roots be inferred for unmatched manual paths?** No. Manual-scope
   entries and user-scope entries stay unchanged. A manually added file whose catalog
   registry match has project scope follows the project rule.
4. **Should discovery, report, or preference models change?** No. This is a display
   change only. The report’s private root matcher is replaced by a shared pure matcher
   without behavior change.
5. **Should Windows path behavior be asserted?** Yes for this helper. The implementation
   PR adds the new test file to the Windows CI step, rather than claiming universal
   coverage from a Linux-only suite.
6. **Should production implementation proceed?** Yes, in reviewed chunks after explicit
   user approval; each chunk is reviewed before the next chunk starts.

## Review record

- 2026-12-02 — CHANGES REQUIRED, fixed, and re-cleared: `opencode` /
  `opencode-go/deepseek-v4.1-flash` initially found widget-test root sourcing, duplicate
  label escalation, shared matcher extraction, validation-gate/cross-platform, and
  changelog/archival blockers. The fix pass at `971caa4` was re-cleared with no blocking
  findings.
- 2026-12-02 — CHANGES REQUIRED, fixed, and re-cleared: `kilo` /
  `kilo/baidu/ernie-5.5-flash-preview:free` initially found the cross-platform coverage
  contradiction. The fix pass at `971caa4` was re-cleared with no blocking findings.
- 2026-12-02 — PLAN CLEARED: `opencode` /
  `nvidia/nvidia/nemotron-3.5-super-vl-120b-a12b` reviewed the current plan-only PR; no
  blocking findings. Its naming nit was applied afterward.
- 2026-12-02 — PLAN CLEARED: `kilo` /
  `kilo/baidu/ernie-5.5-flash-preview:free` re-reviewed the current plan-only PR; no
  blocking findings.
- 2026-12-02 — PLAN CLEARED: `cursor` /
  `cursor/composer-2.5` after removing the remaining combined-title wording in `584681f`;
  no blocking findings.
- 2026-12-02 — IMPLEMENTATION CHUNK 1 CLEARED: `opencode` /
  `opencode/hy4-flash-free` reviewed the pure root-label helper and report matcher
  extraction, including the hardening and nit-fix passes at `b2d9b35`. The requested
  `opencode-go/hy4-flash-free` route was unavailable, so the available free Hy4 Flash
  route was used.
- 2026-12-02 — IMPLEMENTATION CHUNK 1 CLEARED: `opencode` /
  `opencode/nemotron-3.5-super-vl-free` reviewed the same chunk and confirmed the nit
  fixes at `b2d9b35`. The requested Kilo Nemotron route was credit-blocked, so the
  available free Nemotron 3.5 Super route was used.
- 2026-12-02 — IMPLEMENTATION CHUNK 2 CLEARED: `opencode` /
  `opencode/hy4-flash-free` reviewed the sidebar wiring, root-prefix wrapping, minimum
  width, scope cases, and selection identity at `77a93f7`; no blocking findings.
- 2026-12-02 — IMPLEMENTATION CHUNK 2 CLEARED: `opencode` /
  `opencode/nemotron-3.5-super-vl-free` reviewed the same chunk at `77a93f7` and confirmed
  the prior wrapping/minimum-width/missing-case blockers were fixed; no blocking
  findings.
- 2026-12-03 — IMPLEMENTATION CHUNK 3 CLEARED: `opencode` /
  `opencode/hy4-flash-free` found the Windows pwsh backslash-continuation blocker; the
  single-line fix at `472b176` was re-cleared with no blocking findings.
- 2026-12-03 — IMPLEMENTATION CHUNK 3 CLEARED: `opencode` /
  `opencode/nemotron-3.5-super-vl-free` independently found the same Windows blocker; the
  single-line fix at `472b176` was re-cleared with no blocking findings.
- 2026-12-03 — FINAL DOCS/VERSION/ARCHIVAL CHUNK CLEARED: `opencode` /
  `opencode/nemotron-3.5-super-vl-free` reviewed the final docs-only chunk at `0a3d316`
  and re-cleared the wording fixes at `4c7a5ed`; no blocking findings.
- 2026-12-03 — FINAL DOCS/VERSION/ARCHIVAL CHUNK CLEARED: `opencode` /
  `opencode/seaglass-alpha-free` reviewed the final docs-only chunk at `4c7a5ed` as the
  alternate free reviewer after Hy4 Flash Free hit its provider usage limit; no blocking
  findings. Remote CI was confirmed green after the implementation PR was pushed, and
  PR #98 has since been merged into `main`.
- 2026-12-03 — POST-PUSH FOLLOW-UP: Greptile reported one non-blocking P2 — the Windows
  test run only used `/`-prefixed paths, so drive-letter roots, UNC share roots, and
  identical suffixes across drives or shares were unverified. Added
  `test/services/project_root_labels_windows_test.dart` (Windows-only) and included it
  in the Windows CI test command. Re-review routes: `opencode/hy4-flash-free` errored on
  a provider free-usage limit before producing a verdict, so
  `opencode/seaglass-alpha-free` substituted for it; `kilo/nvidia/nemotron-3.5-super-vl:free`
  supplied the Nemotron slot after the paid `kilo` Nemotron route was credit-blocked.
  Both cleared the follow-up; the one worthwhile test-name nit and the drive-vs-share
  equal-depth gap were fixed before pushing. Sourcery posted a reviewer's guide only —
  no findings. Greptile was not retriggered; the finding arrived from its existing review.
- 2026-12-03 — FULL-PR REVIEW CLEARED: `cursor/grok-4.7` reviewed the whole PR at
  `0c3ca21` in `plan` mode with `auto_accept: true`, as a full-PR audit rather than a
  chunk review. It independently traced `package:path` 1.9.1 internals, verified the
  Windows expectations against the real Windows context rather than the CI log alone,
  read the Windows CI job log to confirm the new tests executed, ran the local gates, and
  read the whole diff against `main`. No correctness bugs; verdict CLEARED. It found no
  issue in the display-only scope, matcher/label logic, report extraction, sidebar
  wiring, or selection identity, and found no overclaims about local Windows runs, remote
  CI, or the manual windowing smoke matrix. Its two non-blocking nits are applied here:
  the stale "Windows job runs only the atomic test" validation sentence, and the
  previously unchecked acceptance criteria that disagreed with the archived status. Its
  own verdict reached the parent only because the Cursor deliverable was recovered from
  the agent trace after a `CreatePlan` call swallowed the final message.

## Implementation record

- Implemented in reviewed chunks on `feat/project-workspace-labels`:
  1. `lib/services/project_root_labels.dart`, report matcher extraction, and helper tests.
  2. `SidebarItem.titlePrefix`, `MainShell` wiring, and widget tests.
  3. Windows CI coverage with a pwsh-compatible single-line command.
  4. docs, developer/public changelogs, `VERSION`/`pubspec.yaml`, `TO_DO.md`, and archival.
- The shared matcher preserves overview report behavior; no discovery, preferences,
  report-model, alias, or write-path changes.
