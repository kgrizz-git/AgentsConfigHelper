# Plan: Project Workspace Labels

Last reviewed: 2026-12-02
Date: 2026-12-02
Author: maintainers
Status: planned — no implementation yet
Linked issue/PR: n/a (plan branch; implementation PR pending)
Tracking: [TO_DO.md — Project workspace labels](../../TO_DO.md#project-workspace-labels)

## Outcome

Make project-scope sidebar entries identify which registered project root produced
them, so multiple roots no longer repeat indistinguishable tool/file labels. A
project-scoped entry such as Cursor Agent should render as
`workspace-a — Cursor Agent` rather than only `Cursor Agent`, while its full path and
file identity remain unchanged. Aliases, renaming, and preference persistence are
future follow-ups, not this slice.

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
- There is no existing pure helper for a sidebar label and no alias/rename API.
- Project-scope identity is unaffected by any proposed display prefix:
  `DiscoveredConfig.id` remains `kind:normalizedPath`.

## Scope

### In scope

- A deterministic, pure-Dart helper that produces a sidebar title for a
  `DiscoveredConfig`.
- A root-derived prefix for project-scope entries only, for example
  `workspace-a — Cursor Agent`.
- Correct selection of the most specific containing project root, including nested
  roots.
- Human-readable duplicate root basename disambiguation, for example
  `alpha/workspace — Cursor Agent`.
- Unit tests for the pure label helper.
- Widget tests for the sidebar display, including distinct roots and unchanged
  user-scope/manual behavior.
- Updating the focused `TO_DO.md` entry to link this plan and to retain the alias
  follow-up as separate deferred work.

### Out of scope

- Any implementation code in this plan branch. The production change is not started
  until the user says so.
- User-editable project aliases, rename controls, alias persistence, and migration.
- Changing `DiscoveredConfig.id`, discovery matching, `DiscoveryPreferences`,
  project-root add/remove behavior, or report/overview classification.
- New sidebar grouping, sorting, filtering, root chips, icons, or path shortening.
- Automatic inference of a root for files not discovered through the scanned roots.
- Any policy-card, parser, catalog, or permissions-kind behavior.

## Design

### Pure label helper

Add a small pure-Dart helper, for example in
`lib/services/sidebar_labels.dart`:

```dart
String sidebarTitleFor({
  required DiscoveredConfig item,
  required List<String> projectRoots,
});
```

The helper must not perform file I/O, mutate inputs, or depend on Riverpod/Flutter.

Rules:

1. If `item.scope != ConfigLocationScope.project`, return `item.sourceLabel`
   unchanged. User and manual entries must not gain a root label.
2. Normalize the item path and each project root with `package:path`, using the same
   normalized-path semantics already used elsewhere in discovery and reporting. Do not
   rewrite `DiscoveredConfig`.
3. Determine the containing roots with existing `p.isWithin` semantics and pick the
   longest normalized root as the most specific match. This matters for nested roots:
   `/tmp/root` and `/tmp/root/inner` should attribute `/tmp/root/inner/...` to
   `inner`, not `root`.
4. If the project root is `/`, has an empty basename, or otherwise has no useful final
   segment, use a stable fallback such as the normalized root string rather than
   inventing a name.
5. Build root labels from the set of unique normalized roots:
   - default label: the final path segment, e.g. `workspace-a`;
   - if two or more unique roots share the same final segment, label each with enough
     parent context, e.g. `alpha/workspace-a` and `beta/workspace-a`;
   - if parent context is unavailable, use the normalized root string.
6. Prefix the root label to the existing `sourceLabel` with an em dash:
   `workspace-a — Cursor Agent`.
7. If a project-scope item has no containing registered root, return
   `item.sourceLabel` unchanged. Do not infer a project root from the file path.

### MainShell wiring

In the sidebar item builder, compute the title through the helper:

```dart
final title = sidebarTitleFor(
  item: configItem,
  projectRoots: result.projectRoots,
);
```

Keep the `subtitle` as the canonical `configItem.filePath`. No root-derived text is
added to the subtitle, because the full path is the secondary disambiguator and should
remain stable.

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

Add `test/services/sidebar_labels_test.dart`:

- A single project root labels the item as `workspace-a — <sourceLabel>`.
- Nested roots choose the most specific root.
- Duplicate root basenames are disambiguated with parent context.
- A user-scope item returns `sourceLabel` unchanged.
- A manual/unmatched item returns `sourceLabel` unchanged.
- A project-scope item whose path is outside all roots returns `sourceLabel`
  unchanged.
- Root paths with no useful basename fall back deterministically.
- The helper does not mutate the input item or roots.
- Existing path normalization semantics cover Windows and POSIX tests; run the full
  suite on the normal CI matrix.

### MainShell widget tests

Add or extend `test/widgets/main_shell_project_labels_test.dart`:

- A fake `DiscoveryResult` with two project roots and two same-tool project-scope
  configs renders distinct sidebar titles.
- A user-scope config does not render a root prefix.
- Selecting an item still loads by its canonical `DiscoveredConfig.id`; the label does
  not affect identity.
- The full file path remains rendered.
- Narrow sidebar layout does not overflow the row.

### Regression coverage

- Existing `main_shell` tests, overview tests, discovery tests, and preference tests
  must remain green.
- No changes to `DiscoveredConfig`, `DiscoveryService`, `DiscoveryPreferences`,
  `ConfigService`, or report models are expected.

## Docs and metadata

### Plan branch

- Add this plan under `plans/active/`.
- Link the focused `TO_DO.md` entry to this plan.
- Keep the alias exploration as a separate follow-up bullet.
- Do not update user-facing or developer changelogs for a plan-only change unless
  repository convention explicitly requires it for new plan files; for implementation,
  follow the changelog policy.

### Implementation follow-through

When the user later approves implementation:

- Update `CHANGELOG.md` under Added or Changed for the user-visible sidebar behavior.
- Update `CHANGELOG.dev.md` for the helper, wiring, and tests.
- Bump `VERSION` and `pubspec.yaml` together per
  `policies/changelog-conventions.md` if the release policy requires a version bump for
  the shipped behavior.
- Keep the alias follow-up open in `TO_DO.md` unless it is separately planned and
  completed.
- Archive this plan in the final pre-merge implementation commit only after validation,
  review, and changelog follow-through are complete. Do not archive directly on `main`.

## Validation and gates

Every future implementation change must pass:

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
python3 ci/scripts/check_doc_links.py --internal-only --catalog-strict
```

No analyzer/lint/check suppressions. The plan-only branch only needs diff checks,
markdownlint/pre-commit, and docs-link coverage as applicable.

## Acceptance criteria

- [ ] The plan is reviewed and cleared.
- [ ] Project-scope sidebar entries show a project-root prefix; user-scope and manual
      entries do not.
- [ ] The most specific containing root is selected for nested roots.
- [ ] Duplicate root basenames are disambiguated.
- [ ] The full canonical path remains visible and `DiscoveredConfig.id` behavior is
      unchanged.
- [ ] Pure helper and MainShell widget tests cover the new behavior and edge cases.
- [ ] `TO_DO.md` links the active plan and records aliases as deferred follow-up.
- [ ] Format, analyze, full tests, docs-link, and CI are green after implementation.
- [ ] No production implementation is started before explicit user approval.

## Implementation steps

1. Approve the plan through review.
2. Wait for the user’s implementation approval.
3. Add the pure helper with unit tests.
4. wire `MainShell` to the helper and add widget tests.
5. Update docs/changelogs/version and `TO_DO.md`.
6. Run the full validation gates and open the implementation PR.
7. In the final pre-merge implementation commit, archive this plan and record the
   alias follow-up separately.

## Risks and decisions

- **Display-only boundary.** The root label must not imply a new identity. Keep
  `DiscoveredConfig.id` and discovery matching unchanged.
- **Ambiguous basenames.** Two roots named `workspace-a` in different parents must not
  render identically. Parent-context disambiguation is required.
- **Nested roots.** Longest-match semantics are required to avoid attributing a nested
  project file to an outer root.
- **Cross-platform paths.** Use existing `package:path` normalization and CI coverage
  rather than adding a new path abstraction or custom Windows behavior.
- **Alias scope creep.** Aliases require persistence and migration work. Keep them out
  of this display-only slice.
- **No root inference.** If an item is not under a scanned root, the helper must fail
  closed to the existing label rather than guessing a project name.
- **User approval gate.** This plan does not authorize implementation.

## Resolved questions

1. **Where should the root label go?** In the sidebar title prefix, not the subtitle.
   The tool label is the repeated ambiguity; the canonical path remains the subtitle.
2. **Should aliases be included?** No. Root labels are the bounded display slice;
   aliases remain a separate follow-up with persistence and migration requirements.
3. **Should project roots be inferred for unmatched manual paths?** No. Manual entries
   stay unchanged.
4. **Should discovery, report, or preference models change?** No. This is a display
   change only.
5. **Should this ship before review/user approval?** No. Review the plan, clear it, and
   wait for explicit implementation approval.

## Review record

- Pending plan review.
