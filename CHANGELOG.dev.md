# Developer Changelog

Internal / developer-facing changes that do not belong in the public
[`CHANGELOG.md`](CHANGELOG.md). See [`policies/changelog-conventions.md`](policies/changelog-conventions.md).

## Unreleased

### Changed
- **Removed the unused `markdown` direct dependency.** Nothing in `lib/`, `test/`, or
  `ci/` imports `package:markdown`; the `args` package it pulled in is still needed
  elsewhere, so only `markdown` leaves the lock.
- **Direct dependency patches:** `material_ui` 1.11.1 → 1.13.0 (Material 3 Expressive
  button variants and dropdown, refresh-indicator, and app-bar fixes, plus a reachable
  `OutlineInputBorder` corner fix), `screen_retriever` 0.4.1 → 0.4.2 (its `lib/` is
  byte-identical; only the nativeapi constraint moves), and `window_manager` 0.7.1 →
  0.7.2 (both now require nativeapi 0.6.3; window_manager also drops its `material_ui`
  dependency from its widgets, which this app does not use). None of the three direct
  packages announces a breaking change. The transitive nativeapi 0.6.3 does announce one
  for exhaustive `ApplicationEvent` switches; this app never switches on a nativeapi event
  enum — it forwards `WindowEvent` to `WindowManager.addListener` as a callback type and
  switches only on its own enums and sealed types — so it is unaffected. The only
  transitive movement is nativeapi/nativeapi_flutter/cnativeapi 0.6.2 → 0.6.3.
- **Dialog barrier pinned to the legacy 54% black.** `material_ui` 1.12 moved the Material 3
  default dialog barrier to `ColorScheme.scrim` at 32%, which is lighter than this app's
  designed backdrop. Both themes now set `dialogTheme.barrierColor` to `Colors.black54`
  explicitly, with a theme test locking it, so the upgrade keeps the existing look.

## [0.3.0] - 2026-12-12

### Added
- **Project workspace aliases plan:** added the now-archived
  `plans/archive/project-workspace-aliases.md` and rewrote the `TO_DO.md` entry to link it.
  The plan stores aliases additively in `DiscoveryPreferences` keyed by the normalized root
  path (no schema bump, since a missing key is a valid empty map), exposes one store method
  `setProjectRootAlias(root, alias?)` to keep the eight existing test fakes to a single
  stub, validates at the store boundary, and resolves aliases only in the sidebar label
  helper so the canonical path keeps owning matching and identity. Resolution is a set-wide
  iterative demotion behind one shared helper, so rendering and dialog validation cannot
  disagree, and load rekeys and re-validates persisted aliases. Planned as `0.3.0`, a MINOR
  bump per policy. Plan-only at the time; the implementation is recorded below.
- **Main shell sidebar extraction plan:** added the now-archived
  `plans/archive/main-shell-sidebar-extraction.md` and its focused `TO_DO.md` entry for
  the shell file that had reached 687 lines against the 700-line pre-commit cap. The plan
  extracts the sidebar pane and the project-roots dialog into focused widgets with no
  behaviour change. Plan-only at the time; the implementation is recorded below.
- **Project workspace labels plan:** added the now-archived
  `plans/archive/project-workspace-labels.md` and a focused `TO_DO.md` entry for
  distinguishing project-scope sidebar entries by their project root. The plan is
  display-only, uses a shared longest-match root helper, defers user-editable aliases,
  and was implemented in reviewed chunks on `feat/project-workspace-labels`; the retained
  `TO_DO.md` entry is the alias follow-up.
- **Project workspace labels:** project-scope sidebar entries now render a
  distinct project-root label above the existing tool/file label. Added
  `lib/services/project_root_labels.dart`, extracted the overview report’s
  `_findProjectRoot` logic to the shared `mostSpecificProjectRootFor`, added a
  wrapping `SidebarItem.titlePrefix`, wired `MainShell` to preference-sourced
  project roots, and covered matcher/label/scope/narrow-width/selection behavior.
  Labels escalate parent segments for duplicate roots; user-scope and manual-scope entries stay
  unchanged. Added the helper test to the Windows CI job using a pwsh-compatible
  command.
- **Project workspace labels Windows coverage:** `_displaySegments` strips
  drive-letter and UNC prefixes, so drive/share roots and colliding suffixes across
  drives or shares were previously untested. Added
  `test/services/project_root_labels_windows_test.dart`, run by the Windows CI job along
  the existing helper tests.
- **Project workspace labels test hardening:** the sibling-prefix and
  duplicate-final-segment assertions only checked the matching side, so a string-prefix
  matcher or a uniform collision label would still pass. Added the non-matching sibling
  root and the second root's label to those assertions.
- **Archived project-workspace-labels plan corrected post-merge:** the plan still claimed
  the implementation PR was pending and that remote CI still needed confirmation. Both
  are now false — PR #98 is merged into `main` and its checks were green — so the header
  and review record were corrected. Docs-only; no behavior change.
- **Permissions-kind classification plan:** added the now-archived
  `plans/archive/permissions-kind-classification.md` and its focused `TO_DO.md` entry for
  the deferred overview-report `permissions` badge. The plan uses catalog-owned
  dedicated-permission metadata for Cursor/Kiro, propagates it through discovery and the
  report without content parsing or basename guessing, and covers present, absent,
  manual, dedupe, and glob paths. Plan-only at the time; the implementation is recorded
  below.
- **Permissions-kind classification:** `ConfigTarget`, `RegistryMatchResult`, and
  `DiscoveredConfig` now carry catalog-owned `isPermissions` metadata for the three
  dedicated Cursor/Kiro permission targets; `DiscoveryService` accepts a defaulted
  injectable catalog used for scanning, glob, and manual matching; and the overview report
  maps the flag to the existing `permissions` badge for present and absent rows.
  Composite settings remain `config`, and unmatched manual copies stay unclassified.
  `DiscoveredConfig.copyWith` clears path- or source-kind-bound classification when
  either changes unless a new classification is supplied. Added model, catalog, matching,
  discovery, report/snapshot, and overview-screen coverage.
- **Kiro permissions card:** new pure-Dart `KiroPermissionsAdapter` for the
  catalog-discovered user `.kiro/settings/permissions.yaml`, a read-only
  `KiroPermissionsCard`, registry wiring, and adapter/widget/ConfigEditor
  coverage. A shared `PolicyCardSelection.suppressGenericRulesSection` flag
  lets the adapter suppress the misleading legacy YAML Rules `StringListEditor`
  for Kiro without changing the other cards. Added token-free staging and
  edge fixtures, including map-shaped-rule no-edit serialization coverage and
  fail-closed `sandbox_network` host-effect validation.
- **Relative launcher invocation:** guarded child shells source the launcher by
  its absolute repository path, allowing first-time builds from another directory.
- **Launcher lock review follow-through:** serialize stale-lock claiming and
  publication with a kernel-managed guard; cover the paused-claim race and close
  stdin for shell probes so failure traps cannot wait for interactive input.
- **macOS launcher icon plumbing.** New `scripts/ensure_launcher_icon.sh`:
  idempotent, always-exit-0 association of the app icon with
  `Launch_AgentsConfigHelper.command` via JXA `NSWorkspace.setIcon`;
  "already associated" requires both the `com.apple.ResourceFork` payload and
  the Finder `kHasCustomIcon` flag, plus a gitignored stamp of that payload
  for the repo launcher (a different custom icon is replaced; partial states
  re-associate). Each icon source is tried before a failed attempt writes
  `.agents-config-helper-launcher-icon-failed` (delete to retry). The sentinel
  is not written when the icon is already associated. Wired into
  `scripts/setup.sh` (step 6) and `dev.sh` startup; static and stubbed
  launcher checks live in `tests/test_launcher_command.py`.
- **CI: weekly dependency vulnerability audit** (`.github/workflows/dependency-audit.yml`):
  runs `google/osv-scanner-action` (pinned v2.7.0 SHA) with `scan-args: -r ./` against
  every lockfile in the repo (today only `pubspec.lock`) on a Monday 06:17 UTC cron,
  on `workflow_dispatch`, and on PRs that touch `pubspec.lock`/`pubspec.yaml` or the
  workflow itself. `permissions: contents: read`; the job fails on any known OSV
  advisory, closing the gap where Dependabot only opened monthly update PRs and CI
  never went red on a new advisory. Gitignored paths (`build/`, `.dart_tool/`,
  `tmp/`) are skipped. Estimated cost: ~4–6 runs/month × ~1 Linux minute.
- **CI: known-vulnerable GitHub Actions check** (`vulnerable-actions` job in
  `.github/workflows/dependency-audit.yml`, same triggers): pinned zizmor 1.31.0 runs its
  `known-vulnerable-actions` audit, resolving each SHA-pinned action to its tag and checking
  GitHub's advisory database. Dependabot alerts only cover actions referenced by semver tag,
  never SHA pins, so a vulnerable pinned action was otherwise unmonitored. Fails on any such
  finding or if zizmor itself errors; other zizmor audits are ignored. `contents: read`.
  Estimated cost: ~1 extra Linux minute per run (~4–6 minutes/month).
- **CI: dependency-audit hardening:** the zizmor step now fails closed when `GH_TOKEN`
  is empty (zizmor would otherwise silently skip its online audits and pass), and
  per-finding location parsing tolerates findings without a local path instead of
  raising `KeyError`. `osv-scan` gained `timeout-minutes: 10`. AGENTS.md's key-files
  table now lists `dependency-audit.yml` and `catalog-advisory.yml`, and `ci/README.md`
  notes that vendored `lib/vendor/json_ast` has no manifest so OSV cannot cover it.
- **CI: dependency-audit PR coverage and report location:** the `pull_request` `paths`
  filter now matches `.github/workflows/**` and `.github/actions/**` (replacing the explicit
  `dependency-audit.yml` entry), so PRs that change action pins in any workflow or composite
  action run `vulnerable-actions`. The zizmor JSON report is written to `$RUNNER_TEMP` instead
  of the checkout, so a PR-committed `zizmor.json` symlink cannot make the redirect truncate a
  workflow file before zizmor scans it.
- **Overview relevance model:** `ConfigTarget` now carries `platform` and
  `optional` metadata with a pure platform-applicability helper, and
  `buildOverviewModel` classifies absent targets as expected, optional,
  other-platform, or not-configured from the host platform plus discovered
  configuration. Markdown/HTML builders gained optional view/hidden-count
  provenance text; catalog, report, and widget tests updated, including a new
  `test/reports/config_overview_relevance_test.dart`. The host platform is read
  from an overridable `hostConfigPlatformProvider` so widget tests inject a
  fixed platform instead of depending on the test runner OS.
- **Config write-safety coverage ([plan](plans/archive/config-write-safety.md)):**
  new `test/services/file_operations_atomic_test.dart`,
  `test/services/config_service_write_safety_test.dart`,
  `test/widgets/save_conflict_flow_test.dart`, and
  `test/widgets/serialized_preview_test.dart` cover atomic text/byte writes,
  permission preservation, symlink handling, stale-load and
  post-preview conflicts, deliberate overwrite, fallback-rewrite previews,
  and the review/confirm UI. Existence tracking covers empty-file deletion and
  external empty-file creation; preview-unavailable and failed overwrite
  re-preview tests assert zero writes. The editor commits the displayed
  `SavePreview` verbatim and blocks editing before the freshness recheck. The
  macOS test-root bridge applies the exact destination mode with `fchmod` on
  the open descriptor, so umask cannot narrow it. The macOS test-root bridge
  refuses symlink destinations and preserves modes. Test fixtures no longer
  write into the real home directory. The exact-preview commit path shares the
  shell's post-save active-config, recovery-mode, and backup-list bookkeeping.

### Changed
- **Agent tooling catalog:** refreshed `inventory/agent-tooling-efficiency.md` (reviewed
  2026-12-12). All six listed projects verified live and active; Serena's application
  licence move to GPL-3.0-or-later (v2.0.0; SolidLSP stays MIT) is recorded; TokenSave now
  links its canonical `tokensave-dev/tokensave-cli` repository; and `codebase-memory-mcp`
  is recorded as evaluated but not added, because it duplicates the structural-graph role
  the menu deliberately caps at one tool.
- **Project root aliases:** `DiscoveryPreferences` carries a `projectRootAliases` map
  keyed by the normalized root path. It is additive — no schema bump, because a missing
  key is a valid empty map and `extraFields` preserves it across older builds. The store
  exposes one method, `setProjectRootAlias(root, alias?)`, where a null or blank value
  clears; that keeps the existing test fakes to a single stub each. Validation order is
  fixed: trim to detect blank, reject C0/C1 control characters anywhere in the original
  input so an edge tab cannot hide in `trim()`, then cap the trimmed value at
  `maxProjectRootAliasLength` (60) **code points**, not UTF-16 units. Setting requires a
  registered root; clearing bypasses that so an orphan alias stays removable.
  `removeProjectRoot` drops the alias in the same write, and load/save share a hygiene pass
  that rekeys keys onto the registered spelling (case-insensitive on Windows only) with an
  exact-spelling tie-break, re-validates values, prunes orphans, and warns once per
  category. Label resolution is a set-wide iterative demotion behind
  `effectiveRootLabels`: seed alias-or-derived, demote every aliased root in a duplicate,
  and repeat, because one pass can create a fresh collision. `DiscoveryResult` carries the
  map so a sidebar row and its roots come from one scan, and the overview report is
  untouched. No change to discovery, identity, or reporting behaviour.
- **Main shell sidebar extraction:** `lib/screens/main_shell.dart` went from 687 to
  **521** lines, restoring real headroom under the 700-line pre-commit cap that the
  sidebar-label work had left at 13 lines. The removal-flow fixes later in this release
  brought it to 553, still well under the cap. The sidebar pane moved to
  `lib/screens/shell_sidebar.dart` (`ShellSidebar`) and the project-roots dialog to
  `lib/screens/manage_project_roots_dialog.dart` (`ManageProjectRootsDialog`). The
  widget tree, styles, labels, and callbacks are output-equivalent apart from
  `dart format` reflows. Two structural changes are deliberate: `ShellSidebar` watches
  discovery and test-root state itself, narrowing rebuilds to the sidebar subtree, and
  the now-public dialog needed `super.key`.
  No test edits; the full suite, analyze, format, docs-link, and coverage (86.52%,
  4096/4734, vendor excluded) all pass. No product-behaviour change.
- **Case-insensitivity override hardened against review findings.** The first cut had
  three real defects, all found in review and all fixed:
  - **The strict override was ignored on Windows.** Exact matching delegated to
    `p.equals`, which follows the host platform and stays case-insensitive on Windows,
    so `caseInsensitive: false` silently matched case variants. Exact matching now
    coerces both operands against the current directory *before* folding case, then
    compares case-sensitively when the override says so.
  - **Case-insensitive globs missed files on case-sensitive filesystems.** Glob
    enumeration checked the pattern's fixed directory component before per-file
    matching could apply the override, so a case-mismatched directory was never
    enumerated. Added `RegistryPathMatching.resolveGlobDirectory`, which walks the
    path segment by segment and folds directory-name case when asked.
  - **Unicode `toLowerCase` falsely matched catalog targets.** Folding the whole path
    mapped a Kelvin sign (U+212A) to an ASCII `k`, so a manual `.Kiro` path matched
    the catalog's `.kiro` target. Folding is now ASCII-only, matching `package:path`'s
    documented Windows behavior; every catalog target is ASCII.
  - Relative exact matching lost coercion when case was folded first, so equivalent
    relative and absolute paths stopped matching on a mixed-case working directory;
    coercion now happens before the fold, with a regression test.
  Test fixtures were also made platform-correct: they built case variants with
  `String.replaceAll` over a normalized path, which is a no-op on Windows where
  `p.normalize` emits backslashes, so several tests would have reused one path.

  Follow-up from CodeRabbit on the same PR, all four findings valid:
  - **Glob enumeration was unbounded when resolving a case-variant directory.**
    `resolveGlobDirectory` now takes the remaining visit budget, counts the
    entries it enumerates against it, and reports exhaustion so the existing
    truncation warning covers resolution too.
  - **A same-named regular file could shadow a case-variant directory.** Segment
    resolution now accepts only entries that resolve to directories, keeping
    links that resolve to directories working.
  - **The glob arm used the regex engine's own case folding**, which differs from
    the exact arm's ASCII-only fold. Both arms now fold with `foldAsciiCase` and
    build a case-sensitive regex, so they cannot disagree on one path. Note the
    empirical scope: Dart's case-insensitive regex happened to agree with ASCII
    folding on every reachable input, so this is a consistency hardening that no
    test can discriminate; the exact arm's Unicode hazard *is* discriminating and
    is covered, along with a direct `foldAsciiCase` unit test.
  - **The discovery dedup key used full `toLowerCase`**, carrying the same
    Unicode hazard into dedup. It now uses `foldAsciiCase`.
- **Windows case-insensitivity now testable on any runner.** Path matching and
  discovery dedup read `Platform.isWindows` directly, so the case-folded arms only
  ever ran on `windows-latest`. Added an optional `caseInsensitive` override threaded
  through `DiscoveryService`, `ToolDescriptorRegistry.isMatch`/`matchPath`, and
  `RegistryPathMatching.isMatch`: null keeps the platform default, and an explicit
  value lets ubuntu CI exercise both arms. Tests added in
  `test/catalog/tool_descriptor_registry_case_test.dart` and
  `test/services/discovery_service_phase10_test.dart` cover glob, recursive-glob, and
  exact matching in both directions, plus catalog/manual dedup merging. The
  case-sensitive dedup test creates the second spelling only when missing, because a
  case-insensitive filesystem (default macOS APFS) already resolves both paths to one
  file — without that guard the assertion would depend on the host FS. No
  product-behavior change.
- **SonarCloud coverage reporting: decided against.** The `TO_DO.md` entry asking for a
  CI `sonar-scanner` step plus `sonar.dart.lcov.reportPaths` was dropped rather than
  worked. The SonarCloud dashboard shows 0.0% coverage on every branch because Automatic
  Analysis cannot ingest `lcov.info`, but the repo already enforces coverage for real:
  the `Tests` job runs `flutter test --coverage` and fails below 80% line coverage with
  `vendor/` excluded (measured 86.52%, 4037/4666). Adopting the scanner would have added
  a secret, a network-dependent job, and a mode switch that changes how every other
  Sonar metric is computed, in exchange for a historical graph of coverage numbers that
  only SonarCloud can build; CI reports the current run's number and line counts in its
  log, which is enough for the gate to act on.
  The CI gate stays the sole enforcement; no new gate is added on the SonarCloud side.
  Scope risk to note if this is ever revisited: the scanner's exclusions must match the
  CI gate's `vendor/` exclusion, or the dashboard and the gate will disagree.
- **Formatter convention: `trailing_commas: automate` adopted.** The `analysis_options.yaml`
  override pinning `formatter.trailing_commas: preserve` is removed, so the repo now
  follows the `very_good_analysis` v11 default. `dart format .` reformatted 92 Dart files
  (+1596/−2431, whitespace only), and the PR removes 4 lines from
  `analysis_options.yaml`. Verified safe:
  `flutter analyze --fatal-infos` clean, full suite 734/734, and the longest line the
  reformat introduces is 81 characters (measured on `git diff` added lines with the `+`
  marker stripped) — no deeply nested widget collapses onto one line.
  This retires the v11-migration follow-up, which had deferred the reflow because a
  62-file whitespace diff would have buried that migration's constructor rewrites. No
  product-behavior change and no `VERSION`/`pubspec.yaml` bump. `main_shell.dart`
  drops from 698 to 687 lines, so the sidebar extraction still needs to happen — the cap is
  700. The deferred `TO_DO.md` dependency-maintenance entry is removed and the migration
  plan's follow-up is marked completed, so this no longer reads as open work in the
  maintenance queue.
- **Config write-safety hardening:** POSIX atomic saves now use a libc-FFI descriptor
  writer: the destination mode is applied with `fchmod` before content, the file is
  fsynced, the parent directory is opened before the rename, and parent fsync/close are
  logged best-effort after publication; an unreadable parent skips only that
  optional fsync and still saves. The Dart path remains for Windows and the
  deterministic ownership/close seams. H3 adds foreign-temp and non-`FileSystemException`
  close tests; H1 adds focused Windows replace/deny-share tests.
- **Native windowing (windowing plan Phase 2/3):** `window_manager` 0.7.1 and
  `screen_retriever` 0.4.1 now resolve nativeapi 0.6.2. `main.dart` delegates to
  `DesktopWindowStartup` and `DesktopWindowBoundsListener` adapters: startup resolves
  the current/deferred window, resets full-screen/maximized/minimized state, applies
  size/minimum/bounds-or-center and title before showing, and registers the listener
  before `show()`. Bounds writes are debounced, serialized through a FIFO chain, and
  latched on close. Close normally waits for the chain to drain before returning, but
  the wait is bounded to five seconds; if it expires, close logs and proceeds, so a
  timed-out save is not guaranteed to persist. New tests cover null-primary fallback,
  deferred window resolution, clamping, startup suppression, debounce, state
  suppression, close-before-startup, and in-flight/queued close ordering. The Linux
  Tests and Build jobs install nativeapi's GTK/X11/Xi prerequisites.
- **Config editor save orchestration:** the save/preview callback signatures
  live as typedefs in `structured_save_flow.dart`, the save orchestration is a
  `config_editor_save_flow.dart` part extension, and the save-point diff
  builders live in the flow; `config_editor.dart` stays within the 700-line
  hook cap.
- **Flutter 3.50.1 / Dart 3.14.0 toolchain ([windowing plan Phase 1](plans/active/native-windowing-and-sdk-upgrade.md)):** all three CI jobs
  pin Flutter 3.50.1 and `pubspec.yaml` declares `sdk: ^3.14.0`. The lockfile is
  regenerated on the new pin: `test_api` returns to 0.7.14 because 3.50.1's `flutter_test`
  pins it (superseding Phase 0's temporary 0.7.12 for the 3.47.1 pin) and `sdks.dart`
  moves to `>=3.14.0`; `sdks.flutter` stays `>=3.47.0` because it tracks the highest
  dependency floor, not the CI pin. README badge and prerequisites updated.
- **Material import migration:** the `package:flutter/material.dart` import has been
  deprecated since Flutter 3.47 and is now a fatal info under `--fatal-infos`, so 42 files
  move to `package:material_ui/material_ui.dart` and `material_ui` becomes a direct
  dependency (already transitive through `flutter_riverpod`); `lib/state/providers.g.dart`
  is regenerated hash-only. `dart_code_linter` also moves from the deprecated
  `analyzer: plugins:` list to the top-level `plugins:` map; no `dart_code_linter.rules`
  were configured in either form, so no check is disabled and the CI metrics gate is
  unchanged. Dart 3.14's analyzer additionally reports the already-configured
  `unnecessary_unawaited` and `avoid_types_on_closure_parameters` lints; those findings are
  cleared.
- **Dependabot windowing carve-out:** `window_manager` and `screen_retriever` are excluded
  from `pub-minor-patch` and grouped separately as `pub-windowing-nativeapi`
  (`.github/dependabot.yml`). Their 0.x minor bumps are breaking and the pair must move
  together, so an unresolvable bump must not drag unrelated patch updates into the broad
  grouped PR. The upgrade itself is tracked in
  `plans/active/native-windowing-and-sdk-upgrade.md` and `TO_DO.md`.
- **Stale lockfile corrected for the 3.47.1 pin:** the committed `pubspec.lock` was
  resolved under Flutter 3.44, so `flutter pub get` on the pinned toolchain rewrote
  `sdks.flutter` from `>=3.44.0` to `>=3.47.0` and `test_api` from 0.7.14 to 0.7.12. The
  pre-commit metrics hook runs `flutter pub get` on every commit, so the stale entry made
  every commit on the pinned SDK fail the hook. No direct dependency changed.
- **Dependabot:** grouped patch/minor pub updates into `pub-minor-patch` and
  GitHub Actions patch/minor updates into `actions-bumps` (`.github/dependabot.yml`)
  so monthly bumps produce fewer PRs/emails. Major version updates remain one PR per
  dependency (pub and Actions).
- Widgets use `AppColors` tokens instead of `Colors.*` constants; error
  snackbars share a `_showErrorSnackBar` helper; empty-state and diff-label
  styles covered by widget tests.
- **Doc-link checker:** `file:` link skipping is now scoped to `test/fixtures/` only; generated report snapshots legitimately contain absolute `file:` URIs, but hand-written docs still get full link coverage. Added regression tests for both paths.
- `docs/supported-tools.md` Copilot JetBrains and Kilo path tables refreshed
  (macOS/Windows Copilot split; optional Kilo alternates; Kilo's model catalog
  recorded as a cache). Removed the incorrect
  `~/.config/kilo/models.json` catalog target after tracing it to a
  mis-forwarded OpenCode models.dev cache path (`~/.cache/kilo/models.json`).
- **Riverpod family lockstep (Dependabot follow-up):** after the merged
  `flutter_riverpod 3.4.3` update resolved the whole family in `pubspec.lock`,
  tightened the direct constraints to match — `riverpod_annotation` to `^4.0.7`
  and `riverpod_generator` to `^4.0.9` (Dependabot had closed the
  annotation/generator PRs as already applied). Regenerated
  `lib/state/providers.g.dart` with `riverpod_generator` 4.0.9: the provider
  source-hash value changes, no behavior change. Verified with `flutter pub get`,
  `dart format`, `flutter analyze --fatal-infos`, and `flutter test`.
- **very_good_analysis 11 migration:** bumped the dev dependency from `^10.3.0`
  to `^11.0.0` with a deliberate `formatter.trailing_commas: preserve` override
  of the v11 `automate` default to avoid a repo-wide whitespace reflow; applied
  95 `dart fix` constructor rewrites to Dart 3.13's `new(...)` shorthand across
  57 files and added `await` to the 14 `return`ed futures flagged by
  `async_return_with_no_await`. Developer/tooling-only, no product-behavior
  change. Verified with `flutter analyze --fatal-infos` (0 issues),
  `flutter test` (548 passing), `dart format`, and the `dart_code_linter` metrics
  gate. See the migration plan in
  [`plans/archive/very-good-analysis-11-migration.md`](plans/archive/very-good-analysis-11-migration.md).

### Fixed
- **macOS launcher review follow-up.** The double-click launcher treats a
  bundle as present only when `Contents/MacOS/agents_config_helper` is an
  executable file and `Contents/Info.plist` parses as that app's property
  list, so an incomplete Release directory falls through to Debug
  or a Release rebuild. Concurrent launches take a gitignored build lock and
  re-check for a finished bundle before running `flutter build`. The lock's
  owner is published by linking a private directory into place, a stale lock
  is claimed by renaming it aside before deletion, and a live lock taken by
  that claim is linked back only when the public name is still free. Cleanup
  removes the public lock only when that link still points at this process. The exit trap
  ignores command-substitution subshells so a bundle check cannot drop a lock
  another launcher still holds. Stubbed
  unittest coverage runs those paths without starting the app.
  `scripts/setup.sh` uses `[[ ]]` for the macOS icon step (Sonar S7688).

## [0.2.0] - 2026-09-10

### Added

- **Shared policy-card adapter registry (Phase 0):** extracted the Claude-only
  permissions-card wiring out of `ConfigEditor` into a pure-Dart
  `PolicyCardAdapter` interface + `PolicyCardRegistry` (selection) with a
  Flutter-side `PolicyCardWidgetRegistry` (rendering). `ClaudeCodePermissionsAdapter`
  now implements the interface; `ConfigEditor` renders cards via the registries
  (injectable for tests) and preserves the generic non-Claude / manual-path
  nested-permissions and flat-editor fallbacks. Behavior-preserving; adds
  registry/widget/ConfigEditor regression tests. See the archived
  [policy-card adapter registry plan](plans/archive/policy-card-adapter-registry.md).
- **Cursor permissions card (Phase 4A):** added `CursorPermissionsAdapter` +
  `CursorPermissionsPresentation` + reviewed help (pure Dart) and a read-only
  `CursorPermissionsCard` widget, registered in the shared registries so the card
  renders with no `ConfigEditor` change (the Phase 0 seam). The adapter guards the
  catalog path with a component-boundary check, preserves omitted-vs-explicit-`[]`,
  and is raw-editor-first for malformed recognized fields. On-disk fixtures under
  `test/fixtures/cursor_home` and `edge_cases` plus adapter/card/registry/
  ConfigEditor tests; the Cursor-nested ConfigEditor test was rewritten to
  `ToolId.lmStudio`. Full suite green (400 tests). See the archived
  [Cursor permissions card plan](plans/archive/cursor-permissions-card.md).
- **Opencode permissions card (Phase 4, item 1):** added `OpencodePermissionsAdapter` +
  `OpencodePermissionsPresentation` + reviewed help (pure Dart) and a read-only
  `OpencodePermissionsCard` widget, registered in the shared registries so the card
  renders with no `ConfigEditor` change (the Phase 0/4A seam). The adapter guards the
  catalog path (jsonc on both sides via `loadDiscoveredConfig`, basename
  `opencode.json`), models a scalar action or per-tool simple/granular rules, and is
  raw-editor-first for malformed shapes. On-disk fixtures under
  `test/fixtures/edge_cases` plus adapter/card/registry/ConfigEditor tests. Full suite
  green (437 tests). See the archived
  [Opencode permissions card plan](plans/archive/opencode-permissions-card.md).
- **Codex permissions card (Phase 4, item 2):** added `CodexPermissionsAdapter` +
  `CodexPermissionsPresentation` + reviewed help (pure Dart) and a read-only
  `CodexPermissionsCard` widget, registered in the shared registries. The adapter
  guards the catalog path (toml on both sides, basename `config.toml` with a
  `.codex` parent dir, excluding profile files), models legacy keys plus named
  profiles with filesystem/network rules, and is raw-editor-first for malformed
  shapes. Tool-agnostic companions: the read-only card renders under the TOML
  structured-save opt-out, non-list `rules` shows a nested notice instead of an
  editable editor, and the TOML serializer preserves non-list `rules`/`permissions`
  tables instead of silently deleting them. On-disk fixtures under
  `test/fixtures/edge_cases` plus adapter/card/registry/ConfigEditor/parser tests.
  Full suite green (485 tests). See the archived
  [Codex permissions card plan](plans/archive/codex-permissions-card.md).
- **Formatting-fidelity plan archived:** `plans/active/formatting-fidelity-disclosure.md`
  moved to `plans/archive/` after merge (PR #40) completed Phases 1-4; roadmap Phase 0.5
  boxes checked and the TO_DO entry narrowed (broader structured-card work stays open).
  The TOML lossless-round-trip follow-up remains open in TO_DO.md.
- **Serialization-outcome seam and YAML alias crash fix:** parsers expose
  `serializeWithOutcome` (`SerializeOutcome.content` + `usedFallback`);
  `ConfigService.saveConfig`/`saveRawConfig` take `allowRewrite` (default false)
  and throw `SerializationFallbackException` instead of silently rewriting.
  `YamlConfigParser` now catches `yaml_edit`'s `AssertionError` on
  anchor/alias shapes so the fallback path is reachable instead of propagating
  an unhandled error. New `test/parsers/yaml_fidelity_fixture_test.dart`
  documents per-shape evidence (adjacent comments/nested maps preserved;
  in-map comments dropped; block scalars rewritten; anchors/aliases fall back).
- **Fixture-level test-root save/restore coverage:** Added
  `test/services/fixture_test_root_save_restore_test.dart`, which seeds a disposable marked
  root from `staging_home/.claude/settings.json`, wires ConfigService/BackupService like
  test-root startup (home resolver + `application-support/backups`), and proves save creates
  a contained backup. Portable `LocalFileOperations` cases cover recreate and
  restore-over-existing (MainShell order). A second group uses a root-bounded
  `FileOperations` stand-in that rejects outside-root save/backup/restore the same way
  production test-root mode does before the native bridge. Completes the remaining
  safe-testing fixture-boundary service slice; macOS no-follow bridge tests stay separate.

- **Tool-catalog advisory fresh-dispatch acceptance:** Manually dispatched
  `.github/workflows/catalog-advisory.yml` on `main` (run 33089003536, 2026-08-27). Offline
  checker reported `0 broken, 0 advisory`; the warning-annotation step was skipped
  (`result=fresh`). The future stale-path re-dispatch remains the only Phase 4 follow-through.

- **Safe-testing regression coverage:** Extracted the startup service graph so ordinary startup
  can be tested without launching a desktop window, preserving window initialization before
  fallible backup-directory resolution. Added an unsupported nested Claude permissions fixture
  that proves raw fallback remains editable through save, and documented sanitized fixture intake.

- **TO_DO queue and plan lifecycle:** Added a capped 3–5-item "Next Up" queue that links to
  the detailed backlog entries and explains how to replenish it. Recorded direct TO_DO links for
  every active plan, and clarified in `AGENTS.md` plus `best_practices.md` that a plan remains
  active (and its TO_DO entry remains) until implementation, validation, review, and recorded
  follow-through are complete. Moved the long tool-support discovery candidate inventory into
  the active Future Enhancements plan, leaving a concise linked selection item in the TO_DO body.
  Raised the living-backlog soft warning threshold from 150 to 250 lines while retaining the
  300-line hard limit, so the new queue and plan links remain advisory-managed rather than noisy.

- **Tool-catalog integrity Phase 3 (monthly advisory/reminder):** Added
  `.github/workflows/catalog-advisory.yml`, a scheduled GitHub Actions workflow that runs the
  checker's existing offline/advisory capabilities monthly (cron `0 6 1 * *`) plus on
  manual `workflow_dispatch`. It runs `python3 ci/scripts/check_doc_links.py --offline`
  (internal links + catalog staleness, **no network**) and the checker's unittest suite, and
  when the `Catalog reviewed through:` date is stale (120-day window) it writes an actionable
  reminder to the run summary and emits a `::warning` annotation on `docs/supported-tools.md`.
  **No-write by design:** the plan originally proposed `issues: write` plus an idempotent
  create/update of one `documentation-review` issue. Opening issues needs a write token and is
  over-broad for an automated schedule, so this uses a no-write alternative — the workflow
  runs with `permissions: contents: read` only, probes no external links, and never writes to
  the repo or the Issues API; the reminder is advisory and surfaces only in the Actions run
  summary. It never blocks PRs or releases (the PR gate stays the Phase 2 `--catalog-strict`
  job in `ci.yml`, where only an invalid review marker or an incomplete evidence-table row set fails).
  Plan checkboxes/status, `prompts/maintenance-loop.md` §6, and `ci/README.md` updated to
  document the schedule, no-write mechanism, manual rerun, and review/refresh steps. No logic
  or test changes (reuses the checker's existing offline/advisory behavior).


- **Tool-catalog integrity Phase 2 close-out (catalog marker + strict-CI activation):** Added the
  truthful `Catalog reviewed through: 2026-08-25` marker to `docs/supported-tools.md` (all 17
  registered tools already had a recorded evidence/status row; none were pending) and wired the
  implemented `--catalog-strict` gate into the offline docs PR CI job (`ci.yml` "Docs integrity",
  now `--internal-only --catalog-strict`). External network probing remains disabled — only a
  invalid review marker and incomplete evidence-table row set are strict failures; a stale review date
  stays advisory (Phase 3 monthly). Also applied three evidence clarity fixes: rephrased the
  GitHub Copilot precedence chain in words (removed the unescaped `>` that rendered as a nested
  blockquote); qualified the `lmstudio-ai/configs` schema as legacy/pre-0.3 (repository archived by
  LM Studio in 2024) in the evidence table, changelog, and plan prose; and added an evidence/follow-up
  note to the detailed LM Studio Config paths section flagging that the registered
  `~/.lmstudio/hub/presets/*.json` path conflicts with the current documented
  `~/.lmstudio/config-presets/` location (no runtime discovery change). Plan checkboxes/status and
  CI-wiring note updated.
  Substantively reviewed and recorded **GitHub Copilot**, **LM Studio**, and **AGENTS.md (shared)**
  rows in the `docs/supported-tools.md` evidence table against current vendor/convention sources.
  GitHub Copilot: primary evidence from docs.github.com — configuring Copilot CLI, CLI configuration
  directory, the `/settings` slash command, custom instructions support; schema evidence
  "primary docs only" — `settings.json` (user-editable JSONC) full key table is published in the CLI
  configuration directory reference, but the schema is source-defined in `github/copilot-cli` and there
  is no standalone JSON-schema document; `config.json` is auto-managed application state; repo
  `.github/copilot/settings.json` + `settings.local.json` are documented with MDM, then user, repo,
  local, environment, and flags precedence; `permissions-config.json` documents the saved-per-location approval schema
  (`tool_approvals[].kind`: `commands`/`read`/`write`/`mcp`/`mcp-sampling`/`memory`/`custom-tool`/
  `extension-management`/`extension-permission-access` + `allowed_directories`) but is auto-managed.
  No token-free fixture exercising the structured config exists. LM Studio: primary evidence from the
  archived/legacy `lmstudio-ai/configs` `schema.json` (last updated pre-0.3, repository archived by LM Studio
  in 2024; documents the legacy preset JSON structure — `load_params` with `n_ctx`/`n_gpu_layers`/
  `cache_type_k`/`cache_type_v` enums/etc., `inference_params` with `temp`/`top_k`/`top_p`/`repeat_penalty`/
  `grammar`/`logit_bias`/etc.) and lmstudio.ai/docs (model.yaml open spec, presets); schema evidence
  "paths recorded; schema needs verification" — the published legacy preset schema exists, but LM Studio
  documents current presets at `~/.lmstudio/config-presets/`, **not** `~/.lmstudio/hub/presets/*.json` as
  registered in the registry; the app-level `~/.lmstudio/settings.json` exists but LM Studio does **not**
  publish its JSON schema. Follow-up: does the registry's `.lmstudio/hub/presets/*.json` path reflect an
  older/alternate location, or should it be corrected to `~/.lmstudio/config-presets/*.json`? AGENTS.md (shared): primary evidence from
  [agents.md](https://agents.md/) (stewarded by the Agentic AI Foundation under the Linux Foundation);
  schema evidence "not published" — AGENTS.md is explicitly an open, schema-free Markdown convention
  (the standard states "AGENTS.md is just standard Markdown" with no required fields). The existing
  `test/fixtures/staging_home/.agents/AGENTS.md` and `test/fixtures/staging_home/workspace/AGENTS.md`
  are token-free synthetic fixtures that exercise discovery of the convention, so both are cited as
  fixture references. All three rows annotate vendor-documented scopes that are **not** registered
  discovery targets. Plan and this changelog updated for the partial slice.

- **Tool-catalog integrity Phase 1 (fixture-intake checklist):** Added a concise,
  operational fixture-intake checklist to `docs/testing-strategies.md` covering source
  provenance, synthetic rewrite/redaction, secret scanning (gitleaks), token-free and
  environment-independent content, validation/parsing expectations (Dart test coverage),
  and the raw-editor fallback expectation for unsupported structures. Linked from the
  checklist to `docs/macos-test-root.md` and `docs/supported-tools.md`. Plan checkbox
  and this changelog updated.

- **Tool-catalog integrity Phase 1 (partial evidence slice):** Established the
  evidence-table pattern in `docs/supported-tools.md` with the plan's contract fields
  (Tool, Discovery coverage, Primary evidence, Schema evidence, Fixture/reference, Reviewed).
  Added substantively reviewed rows for **Claude Code** (primary evidence: code.claude.com
  docs/settings, permissions, claude-md; verified example via existing token-free staging
  fixture) and **Codex** (primary evidence: developers.openai.com codex/config-basic,
  codex/permissions; verified example via existing token-free staging fixture). All other
  registered tools are recorded as **pending** review. `Catalog reviewed through:` is
  intentionally withheld until the full catalog is reviewed. Updated
  `docs/research/README.md` to clarify that raw dated research supports the catalog while
  `supported-tools.md` is the reviewed curated reference. Plan and this changelog updated
  for the partial slice.

- **Tool-catalog integrity Phase 1 (Cursor + Opencode evidence slice):** Substantively
  reviewed and recorded **Cursor Agent**, **Cursor IDE**, and **Opencode** rows in the
  `docs/supported-tools.md` evidence table against current vendor sources. Cursor Agent:
  primary evidence from cursor.com/docs/reference/permissions (published `permissions.json`
  schema), cursor.com/docs/rules, cursor.com/docs/cli/reference/configuration +
  permissions; schema evidence "primary docs only" (no fixture). Cursor IDE: paths recorded
  against cursor.com/docs; schema evidence "paths recorded; schema needs verification"
  (IDE `settings.json` is the inherited VS Code format — Cursor publishes no dedicated
  settings-schema reference). Opencode: primary evidence from opencode.ai/docs/config,
  opencode.ai/docs/permissions, and the published JSON schema at opencode.ai/config.json;
  verified example via the existing token-free
  `test/fixtures/staging_home/.config/opencode/opencode.json` fixture. Remaining registered
  tools stay pending; `Catalog reviewed through:` still withheld. Plan and this changelog
  updated for the partial slice.

- **Tool-catalog integrity Phase 1 (Kiro + Devin evidence slice):** Substantively reviewed
  and recorded **Kiro** and **Devin** rows in the `docs/supported-tools.md` evidence table
  against current vendor sources. Kiro: primary evidence from kiro.dev/docs/configuration,
  kiro.dev/docs/permissions, kiro.dev/docs/custom-agents, kiro.dev/docs/steering; schema
  evidence "primary docs only" — the `permissions.yaml` `rules:` array
  (`capability`/`match`/`effect`/`exclude`) is documented with the full capability list and
  deny-overrides semantics. The pre-existing
  `test/fixtures/staging_home/.kiro/settings/permissions.yaml` is a **non-conforming
  placeholder shape** and is not a verified example, so no fixture is claimed for Kiro.
  Devin: primary evidence from docs.devin.ai/cli/reference/configuration/config-file,
  docs.devin.ai/cli/reference/permissions, docs.devin.ai/cli/extensibility/rules; schema
  evidence "primary docs only" — the `config.json` (JSON-with-comments) schema and the
  `Read/Write/Exec/Fetch(pattern)` plus tool-based and `mcp__*` permission matchers
  (deny-wins precedence) are documented; no fixture exercising the structured config exists.
  Remaining registered tools stay pending; `Catalog reviewed through:` still withheld. Plan
  and this changelog updated for the partial slice.

- **Tool-catalog integrity Phase 1 (Kilo + Cline evidence slice):** Substantively reviewed
  and recorded **Kilo** and **Cline** rows in the `docs/supported-tools.md` evidence table
  against current vendor sources. Kilo: primary evidence from
  kilo.ai/docs/contributing/architecture/config-schema (canonical Effect Schema source of
  truth), kilo.ai/docs/getting-started/settings, kilo.ai/docs/automate/mcp/using-in-kilo-code,
  kilo.ai/docs/customize/custom-rules, and the cloud editor schema endpoint
  `https://app.kilo.ai/config.json`; schema evidence "primary docs only" — documented
  top-level keys (`model`, `provider`, `mcp`, `permission` per-tool allow/ask/deny,
  `instructions`, `agent`, `sandbox` with `enabled`/`network`/`writable_paths`/`allowed_hosts`,
  `formatter`, `lsp`, `experimental`) with the cross-repo runtime/schema contract. The
  pre-existing `test/fixtures/staging_home/.config/kilo/kilo.jsonc` is a **non-conforming
  placeholder** (`permissions.{filesystem,network}` is not a documented key — the schema uses
  `permission` + `sandbox`), so no fixture is claimed for Kilo. Cline: primary evidence from
  docs.cline.bot/getting-started/config, docs.cline.bot/customization/cline-rules,
  docs.cline.bot/mcp/adding-and-configuring-servers, docs.cline.bot/cli/configuration;
  schema evidence "primary docs only" — `cline_mcp_settings.json` `mcpServers` map (STDIO +
  streamableHttp/sse transports) and `global-settings.json` are documented; the
  `GlobalSettingsSchema` is a source-defined Zod surface and Cline does **not** publish a
  single JSON-schema document, so the full key list is not vendor-documented (one concrete
  confirmed key is `disabledTools`; `providers.json` is secret-bearing API-key config). No
  fixture exercising the structured config exists.
  Both rows annotate vendor-documented scopes that are **not** registered discovery targets:
  Kilo's `tui.jsonc`, `.kilocode/`, and org/managed config; Cline's hooks, skills, agents,
  plugins, cron, workflows, `.clineignore`, CLI-only `mcp.json`, and the
  `~/Documents/Cline/{Hooks,Plugins,Workflows}` compatibility directories. Remaining
  registered tools stay pending; `Catalog reviewed through:` still withheld. Plan and this
  changelog updated for the partial slice.

- **Tool-catalog integrity Phase 1 (Antigravity CLI + IDE + App evidence slice):** Substantively
  reviewed and recorded **Antigravity CLI**, **Antigravity IDE**, and **Antigravity App** rows
  in the `docs/supported-tools.md` evidence table against current vendor sources
  (antigravity.google). Antigravity CLI: primary evidence from
  antigravity.google/docs/cli/using, antigravity.google/docs/cli/permissions,
  antigravity.google/docs/cli/settings, and antigravity.google/docs/cli/reference, which
  documents the full `settings.json` schema (top-level keys `colorScheme`, `altScreenMode`,
  `toolPermission`, `artifactReviewPolicy`, `notifications`, `showTips`, `showFeedbackSurvey`,
  `editor`, `editorMode`, `vimInsertFirst`, `allowNonWorkspaceAccess`, `enableTerminalSandbox`,
  `useG1Credits`, `enableTelemetry`, `verbosity`, `runningLightSpeed`; plus
  `permissions.{allow,deny,ask}` arrays of `action(target)` strings — `read_file`, `write_file`,
  `read_url`, `execute_url`, `command`, `unsandboxed`, `mcp` — with deny>ask>allow precedence
  and write-implies-read); the `~/.gemini/antigravity-cli/settings.json` path and
  `keybindings.json` are vendor-documented. Schema evidence "primary docs only" — no token-free
  fixture exercising the structured config exists. Antigravity IDE: a host-editor extension (VS
  Code, Visual Studio, JetBrains, Zed) — its settings live in the host editor's settings and
  Antigravity does **not** publish a dedicated `~/.gemini/antigravity-ide/settings.json` path or
  schema; schema evidence "paths recorded; schema needs verification" with a follow-up question
  (does the IDE write a dedicated `settings.json` under `~/.gemini/antigravity-ide/`, or do all
  persisted settings map to the host editor's `settings.json`?). Antigravity App (Antigravity
  2.0): a standalone desktop app with in-app hierarchical settings (Global/Project/Conversation
  scopes via Cmd+,) — Antigravity does **not** publish a `~/.gemini/antigravity-app/settings.json`
  path or JSON schema; schema evidence "paths recorded; schema needs verification" with a
  follow-up question (does the App write a dedicated `settings.json` under
  `~/.gemini/antigravity-app/`, or are all settings persisted in the app's internal state?).
  Both the IDE and App rows retain their registered discovery targets but flag the undocumented
  paths. No fixtures exist for any of the three. Per-tool sections for IDE and App updated with
  evidence notes. Remaining registered tools stay pending; `Catalog reviewed through:` still
  withheld. Plan and this changelog updated for the partial slice.

- **Tool-catalog integrity Phase 1 (Paseo + Agy-ACP evidence slice):** Substantively reviewed
  and recorded **Paseo** and **Agy-ACP** rows in the `docs/supported-tools.md` evidence table
  against current vendor sources. Paseo: primary evidence from the published JSON Schema
  draft-07 at `paseo.sh/schemas/paseo.config.v1.json` and `paseo.sh/docs`; schema evidence
  "primary docs only" — the full schema is published (top-level keys `version`, `daemon`, `app`,
  `worktrees`, `providers`, `agents`, `features`, `log`) but no token-free fixture exercising the
  structured config exists in-repo, so no fixture is claimed. Agy-ACP: primary evidence from the
  `kgrizz-git/agy-acp` README (branch `main` — the `mine` branch referenced in docs does not exist
  on the fork); schema evidence "paths recorded; schema needs verification" — the README documents
  the `~/.openab/agy-acp/sessions.json` path but does not publish its JSON schema, which is defined
  only in the Rust source (`SessionStore` → `StoredSession` `{conversation_id, last_step_idx,
  model_id}` in `src/types.rs`). Follow-up: should the README publish the `sessions.json` JSON
  schema, or is the Rust `StoredSession` struct the authoritative schema? (The documented README
  example matches the source struct exactly, but no public JSON-schema document exists.) No fixture
  exercising the structured config exists. Remaining registered tools stay pending; `Catalog
  reviewed through:` still withheld. Plan and this changelog updated for the partial slice.

- **Flutter hook worktree portability:** Added `hooks/scripts/flutter_env.py`, a
  stdlib-Python wrapper that runs approved Flutter hook tasks with `GIT_DIR`/`GIT_WORK_TREE`
  cleared from the child environment. In a linked git worktree, `git commit`
  exports those vars, which redirect Flutter's SDK git detection at the app
  checkout and break pub resolution (`Flutter SDK version 0.0.0-unknown`). Wired
  the `dart-code-linter`, `flutter-analyze`, and `flutter-test` pre-commit hooks
  through it via `language: python` (portable macOS/Linux/Windows; no `python3`
  PATH assumption). Added `tests/test_flutter_env.py` covering env filtering,
  approved-task/exit-code handling, and a linked-worktree regression guard.

- **Tool-catalog integrity Phase 2 (foundation):** Refactored
  `ci/scripts/check_doc_links.py` so catalog scope is explicit —
  `docs/supported-tools.md` is always catalog-checked (not just `inventory/`).
  Added a `--catalog-strict` gate (deferred activation) that will require a valid
  `Catalog reviewed through: YYYY-MM-DD` marker plus presence of every registry
  tool display name once a Phase 0/1 evidence change truthfully adds the marker.
  Added stdlib-unittest tests (`ci/tests/test_check_doc_links.py`) covering tmp/
  exclusion, catalog inclusion, valid/stale/malformed dates, internal links,
  non-fatal external outcomes, and a registry-displayName drift check. Added a
  lightweight offline `docs` CI job running the deterministic internal-link
  check (`--internal-only --strict`) plus the unittest suite. External-link
  liveness remains advisory and is not part of PR CI; date staleness remains
  advisory (Phase 3 monthly), not a strict failure.

- **Claude Code permission help coverage:** Added pure-Dart reviewed help metadata and widget
  coverage for its keyboard-accessible explanatory dialog; recorded the schema-help review
  convention in the structured-configuration roadmap and supported-tools reference.

- **Claude Code permissions acceptance:** Recorded the successful 2026-08-24 macOS test-root
  smoke for the read-only Claude policy card; its implementation plan is now archived.

- **Claude Code permissions coverage:** Added token-free recognized, malformed, unknown-key,
  missing-policy, and comment-bearing fixtures with adapter, card, and editor-integration
  tests for the new read-only Claude Code policy presentation.

- **Structured-configuration roadmap:** Added the staged architecture and safety plan for
  schema-aware cards, reviewed help, per-schema expansion, and regression coverage, plus a
  ready-to-implement read-only Claude Code `allow`/`ask`/`deny` permissions vertical slice.
- **Tool-catalog integrity plan:** Added a scoped plan for per-tool source/schema evidence,
  deterministic catalog checks in PR CI, and a then-proposed quarterly advisory GitHub review
  issue (later superseded by the no-write monthly advisory workflow).

- **macOS test-root containment (in progress):** Added a test-only,
  exact-marker-validated `--test-root=<absolute-path>` startup mode. It uses a native,
  descriptor-relative no-follow bridge for config I/O, backups, restores, and preferences;
  rejects symlink escapes; confines discovery paths; and shows a persistent test-mode
  banner. Native and Dart tests cover normal operations, symlink cases, startup validation,
  preferences, external `COPILOT_HOME`, and the banner. Added token-free fixtures plus
  macOS-only staging/validated-cleanup scripts. Linux and Windows reject the mode pending
  their own implementations; the initial macOS staging smoke passed on 2026-08-22. Added
  `docs/macos-test-root.md` and the interactive/flagged root `dev.sh` entrypoint for the
  documented local workflow. Test-root startup failures render an explicit error screen rather
  than a blank window. Restore buttons now explicitly use white foreground text for contrast.
- **Desktop usability coverage:** Added widget coverage for visible History & Backups restore
  actions and unit coverage for adaptive display sizing, saved-bounds validation, and contained
  test-root preference storage.
- **Test-root containment plan:** Recorded Phase 0 source evidence that a `HOME` override
  cannot prove backup or preference containment, and split the no-follow, cross-platform
  implementation decision into `plans/active/test-root-containment.md`.
- **`plans/active/safe-testing-foundation.md`:** Implementation plan for synthetic
  fixture coverage and a write-confined staging-home smoke workflow.
- **`plans/archive/dependency-upgrades.md`:** Separate staged package-upgrade
  plan with local and CI verification gates; Flutter SDK upgrades are kept out
  of package-only work.


- **`docs/PRODUCT_IDEAS.md`:** Long-form product/exploration notes; markdownlint-ignored
  (same class as CHANGELOG — intentional long lines).
- **Phase 10 plan completion notes** in `plans/archive/phase_10_new_tools.md` and
  related `TO_DO.md` backlog for GitHub workflows / review-tool configs.
- **Registry invariant tests.** Added `test/catalog/registry_invariants_test.dart` to verify that `ConfigFormat.markdown` and `ConfigFormat.text` are never routed to the structured parser.
- **RecoveryHandler widget tests.** Added `test/screens/recovery_handler_test.dart`
  (12 cases) covering the corrupt-file recovery dialog via a harness mixin widget;
  filesystem setup and I/O flushes use `WidgetTester.runAsync` because `dart:io`
  futures do not complete in the widget test fake-async zone. Harness helpers
  live in `recovery_handler_test_harness.dart` so each file stays under the
  700-line pre-commit limit. The raw-editor
  read-failure case swaps the file for a directory after the dialog appears so
  `readAsString()` throws on Windows as well as POSIX (no `chmod 000`).
  Recovery action tests poll a harness completion flag (flush I/O + pump)
  instead of a fixed 250 ms delay, because awaiting the dialog Future inside
  `runAsync` deadlocks with fake-async.
- **Phase 5.5 docs-accuracy follow-ups.** Fixed broken relative doc links
  in `ci/README.md`, `hooks/README.md`, and `policies/commits-and-branches.md`;
  removed `inventory/medical-data-security.md`,
  `hooks/phi-security-approvals.json.example`,
  `prompts/strict-phi-agent-guidance.md`, and the strict sensitive-data scripts
  (`hooks/scripts/check_sensitive_data.py` and
  `hooks/scripts/check_commit_message_sensitive_data.py`); cleaned up all
  references across docs, prompts, policies, hooks, and tests; aligned
  `docs/supported-tools.md` display names with `ToolDescriptorRegistry`; added a
  test that asserts every catalog display name appears in
  `docs/supported-tools.md`; reconciled stale claims in
  `.context/project-profile.md`; and removed the resolved
  `changelog-conventions` item from `TO_DO.md`.
- **Semgrep SAST in CI (2026-08-16).** New non-blocking `semgrep` job runs
  `semgrep scan --config p/default --metrics off` (installed with
  `pip install --only-binary :all:` so no dependency setup scripts run —
  Sonar S8541) and uploads SARIF to the
  Security tab (category `semgrep`), covering Dart plus the Python/shell/YAML
  that CodeQL default setup (Python + Actions only) leaves uncovered. Actions
  pinned to commit SHAs; a `.semgrepignore` excludes vendored and generated
  platform code. Also hardened `ci/scripts/check_doc_links.py` to restrict the
  `urllib` scheme to http/https at the sink (Semgrep `dynamic-urllib-use`
  audit finding).
- **Code-scanning alert resolution (2026-08-18).** Shipped changes in PR #8 to
  address open GitHub code-scanning alerts #2, #3, and #5. Dependabot: added
  `cooldown` with `default-days: 7` to `pub` and `github-actions` ecosystems
  (alerts #2, #3). Semgrep: changed bare `# nosemgrep` to rule-specific
  `# nosemgrep: dynamic-urllib-use-detected` on the `urllib.request.urlopen`
  call in `check_doc_links.py` (alert #5); runtime http/https scheme guard
  remains as defense-in-depth. Closure of alerts #2, #3, #5 pending CI and
  Security-tab confirmation.
- **Phase 6A: parse-error recovery (2026-08-18).** Recovery dialog for corrupt
  config files (`RecoveryHandler` mixin in `lib/screens/recovery_handler.dart`).
  Line/column diagnostics on `ConfigParseException` (JSON from offset, YAML from
  `SourceSpan`, TOML from `TomlParserException`). JSONC fallback warning via
  `ToolConfig.parseWarnings`. Restore safety: backup-before-restore with
  exists-guard. `RawDiffView` extracted to `lib/widgets/raw_diff_view.dart`.
- **Nitpick resolution round (2026-08-16).** Tests: `discovered_config_test` drops the const-identical equality check for a real props
  comparison plus inequality and `fromPath` id/normalization coverage;
  `text_config_parser_test` covers the `originalContent` argument and
  uppercase `.MD` extension detection; `history_modal_test` captures
  `restoredPath` outside the callback and asserts it after the confirm flow;
  `discovery_preferences_store_test` asserts the atomic write leaves only the
  preferences file behind (no temp-file residue); `backup_service_test`
  covers per-path pruning past `maxBackupsPerPath`. Refactors:
  `DiscoveryPreferences` preserves unknown JSON keys in `extraFields`;
  `DiscoveryPreferencesStore` extracts a shared
  `_normalizeAndFilterPaths` helper; `ConfigService` uses `listEquals` from
  `foundation`; `BackupService` sorts backups by parsed filename timestamp
  and prunes per-path retention; `ConfigEditor`'s raw diff view truncates at
  20 lines with an expand toggle.
- **Bootstrap follow-through.** The checklist existed but nothing recorded progress, so a
  compacted or resumed session had no way to know where it stopped. Adds stable phase IDs
  (`P0`–`P8`, `PS`); `templates/bootstrap-state.md` → `.context/bootstrap-state.md` for
  per-phase status (`pending`/`in-progress`/`done`/`skipped — reason`) plus a `Next action`;
  and `scripts/check-bootstrap.sh`, which verifies phases by **repo evidence** rather than by
  claims (profile fields, remote repointed, root pre-commit config + installed hook, workflows,
  `.envrc.example`, `.env` not tracked, `.agent-state/` ignored, PS gates when the
  classification is `regulated`). Advisory by default; `--strict` exits non-zero.
  `new-agent-session.md` gained a step 1.5 that resumes an unfinished bootstrap or reads a
  pending handoff.
- **`prompts/bootstrap/` decision cards** — short scripts (ask → answer/action branch table →
  artifacts → done-when) for the five phases with a real branch: data classification, CI tier,
  environment, orchestration, agent tooling. Phases with one obvious path stay single lines in
  the checklist. The checklist previously linked only to reference policies, leaving the agent
  to invent the interview.
- **`inventory/agent-tooling-efficiency.md`** — token-efficient tooling menu distilled from the
  Notes_and_Ideas guide (Context7, Serena, code-review-graph, Graphify, TokenSave,
  chrome-devtools-mcp): role assignment, the overlap warning, CLI-vs-MCP table, adoption
  sequence, and an evidence standard that ranks local evaluation above vendor token claims.
  Default for a fresh scaffold is **install nothing**. Distilled here rather than only linked,
  so the guidance is actionable on its own; the private source is cited for agents with access.
- **`policies/agent-tooling-contract.md`** — the pastable `AGENTS.md` policy block, `.agent-state/`
  untracked, one code-intelligence tool per role, per-tool smoke test, native fallback. New
  bootstrap phase P5.5 and an "Agent tooling" section in the project profile record adopted
  **and rejected** tools, so rejections are not re-litigated.
- **`templates/handoff.md`** — cross-agent/cross-IDE handoff packet (goal, changed files,
  decisions, verified-vs-assumed, next action). Bootstrap §8 now *writes* `.context/handoff.md`
  instead of leaving the handoff in chat, where it evaporates.
- **`ci/scripts/check_doc_links.py`** — three staleness checks for a repo whose entire value is
  cross-linked guidance:
  1. *Internal links* — every relative markdown link resolves. Mechanical and offline, so it
     runs in `template-checks` as a gate (`--internal-only --strict`); `docs/**` and `scripts/**`
     were added to the workflow path filters so doc-only changes trigger it. This immediately
     found five long-standing broken links (`templates/adrs/`, `briefs/`, `plans/`, `designs/`
     in `docs/NAVIGATION.md`, and a wrong `../` depth in `.devin/skills/README.md`), all fixed.
  2. *Link liveness* — external links in `inventory/` still resolve; a GitHub redirect means the
     project was renamed or transferred. Network-dependent, so it stays out of CI.
  3. *Catalog review* — `Last reviewed` asserts the prose is accurate but cannot catch a tool
     whose project was archived while the text still reads fine. Adds an opt-in
     `Catalog reviewed through:` marker with a 120-day window, tighter than the 180-day prose
     window.

  Checks 2 and 3 are deliberately advisory: a rename or a quiet project is a prompt to
  re-evaluate an entry, not grounds to auto-delete it. Wired into `policies/doc-freshness.md`
  and the maintenance loop's inventory review.
- Structural sensitive-data gates: `hooks/scripts/check_gitignore_protected.py` (blocks
  removal of required `.gitignore` rules), `check_forbidden_paths.py` (blocks tracking
  files under never-commit paths), and `check_scan_contract.py` (a git-blob-hash ledger
  that blocks when a required heavy scanner — Presidio text/image, local OCR,
  dicom-phi-scan, phi-scan, HoundDog local, or a local SonarQube CE scan — has not been
  re-run since the files it covers changed). Each is inert until its root config exists.
  Ships `hooks/{gitignore-protected,forbidden-paths}.example` and
  `hooks/scan-contract.json.example`, `policies/sensitive-data-scan-gates.md`, commented
  `.pre-commit-config.yaml` blocks, and smoke tests. Wired into the bootstrap
  medical/regulated trigger, `strict-phi-agent-guidance.md`, `AGENTS.md`,
  `inventory/medical-data-security.md` (also adds a SonarQube CE row), and both READMEs.
- `prompts/bootstrap-checklist.md`: a phase-by-phase tick-list companion to
  `bootstrap-project.md`, including the conditional sensitive-data branch (Phase S).
- `inventory/medical-data-security.md`: added ExifTool (metadata detect/strip),
  Poppler (PDF text/page-image/attachment extraction backend), and pypdf (pure-Python
  text-layer extraction; the strict guard's optional PDF pass) as the extraction/
  sanitization backends feeding the OCR → Presidio redaction chain, plus an
  "extract before you scan" step and cross-references in `hooks/scan-contract.json.example`.
- `template-checks` GitHub Actions workflow: path-filtered validation for maintained
  Markdown, Actions examples, shell hooks, Python policy scripts, and committed secrets.
- `prompts/sensitive-data-leak-prevention.md`: runtime/dev leak-prevention guidance
  (logs, temp files, test/CI output, caches, telemetry, third-party/AI egress) with
  a leak-surface control table, awareness/easy-clearance practices, and verification
  steps. Wired into the bootstrap medical/regulated trigger, `AGENTS.md`,
  `strict-phi-agent-guidance.md`, and `inventory/medical-data-security.md`.
- `policies/sensitive-data-runtime-leaks.md`: registers the runtime-leak rule with
  tiered enforcement (gitignore artifact dirs + strict guard, `make clean-sensitive`,
  log-scanning tests, telemetry-egress review, HoundDog data-flow scan) and clear
  remediation; intentionally no false "redaction" hard gate. Listed in
  `policies/README.md`, `AGENTS.md`, and the bootstrap wiring step.
- `inventory/cloud-and-infra.md`: **Observability & error monitoring** section —
  self-hosted Sentry (`getsentry/self-hosted`), managed Sentry free tier, GlitchTip,
  and OpenTelemetry, with the keep-event-data-on-your-infra / no-BAA-on-free-tiers
  caveat cross-linked to the runtime-leak policy and prompt.

### Changed

- **Tool-catalog integrity advisory follow-up:** Changed the no-write catalog advisory to a
  monthly schedule (cron `0 6 1 * *`) while retaining manual dispatch and offline-only checks.
  Its non-fatal `attention` summary/annotation now covers both stale review dates and broken
  internal links, so it never calls a broken catalog fresh. The strict checker now fails loudly when
  `docs/supported-tools.md` is absent, with a focused regression test. The scheduled workflow
  uses a temporary advisory-output file and labels its warning step explicitly non-fatal.
  Kept `docs/supported-tools.md` as one curated catalog rather than splitting it, and added a
  concise table of contents; documented the per-row versus full-catalog review-date convention.
  Updated CI guidance's `Last reviewed` date.

- **Tool-catalog integrity Phase 4 reconciliation:** The plan's Phase 4 acceptance section
  previously described creating/re-closing a `documentation-review` issue, which contradicts
  the no-write scheduled/manual workflow that Phase 3 actually shipped
  (`.github/workflows/catalog-advisory.yml` — run summary + `::warning` annotation,
  `contents: read` only, no Issues API interaction). Reconciled Phase 4 to the real workflow:
  local/offline acceptance checks verified here (all 17 registry tools have an evidence-table
  row + per-tool docs section; `--internal-only --strict` and `--offline` report 0 broken /
  0 advisory across 162 files; 41 checker unittests pass; `Catalog reviewed through:` marker
  present and fresh), with two post-merge manual-dispatch confirmations recorded as the
  remaining acceptance items (immediate fresh-dispatch now; stale-path re-dispatch after the
  next overdue window) — neither of which can be proven from a local checkout. Plan status and
  `TO_DO.md` narrowed accordingly. No code or workflow changes.

- **Tool-catalog integrity Phase 0 (catalog boundary reconciliation):** Reconciled the
  evidence-table "Discovery coverage" rows in `docs/supported-tools.md` against the runtime
  registry (`lib/catalog/tool_descriptor_registry.dart`) so documentation describes only
  registered discovery targets. Corrected three rows: Claude Code (removed "local/managed"
  — `.claude/settings.local.json` and managed-settings paths are documented vendor scopes but
  are **not** registered discovery targets), Codex (removed "system/profiles" —
  `/etc/codex/config.toml` and `~/.codex/<profile>.config.toml` are not registered), and LM
  Studio (removed "Markdown model docs" — the registry has no Markdown targets for LM Studio;
  all four targets are JSON/YAML structured config). Confirmed the existing
  `test/catalog/tool_descriptor_registry_test.dart` (17-descriptor order enumeration +
  display-name presence in docs) and `test/catalog/registry_invariants_test.dart` (every
  `ToolId` represented + markdown/text-never-structured + no-duplicate-target invariants)
  already satisfy the Phase 0 "enumerate every ToolId/display name and target class" goal —
  no new tests added. The LM Studio `hub/presets/*.json` vs documented `config-presets/`
  path discrepancy is **retained as an explicit follow-up**, not silently corrected. Plan
  checkboxes/status and this changelog updated. No Dart discovery behavior changed.


- **Product and testing research:** Added a staged, token-free testing workflow and
  an evidence-based direction for schema-aware configuration cards, then recorded the
  recommended delivery order in `TO_DO.md`.
- **Flutter 3.47.1 / Dart 3.13.1 toolchain:** Updated CI; upgraded the compatible
  Riverpod/analyzer family; regenerated providers; and aligned analyzer configuration
  with current Flutter tooling.
- **Dependencies (compatible lockfile update):** Ran `flutter pub upgrade`
  without touching `pubspec.yaml` constraints, bumping the transitive dev-only
  test package `vm_service` 15.2.0 → 15.3.0 (the sole `Upgradable` package at
  baseline). No runtime or security posture change for the shipped app: it is
  absent from the non-dev dependency tree. `plans/archive/dependency-upgrades.md`
  now records the Phase 0 baseline, the direct-package target inventory, and the
  Phase 1 outcome. The subsequent Flutter-enabled major migration is recorded above.
- **ADR-002 and macOS execution planning:** Accepted an unsandboxed,
  source-build-only macOS workflow to unblock local discovery and editing;
  deferred Developer ID, notarization, FFI home resolution, sandbox/bookmark
  infrastructure, and binary-distribution work. The focused implementation
  plan is now `plans/active/macos-local-execution.md`.
- **macOS local execution:** Removed App Sandbox from Debug/Profile and Release
  entitlements and Xcode capability metadata while retaining Flutter's Debug
  JIT/server allowances. Added a macOS CI job that validates both plist files
  and rejects a reintroduced sandbox key or Xcode capability declaration.

- **Removed mandatory phase-completion independent-review rule** from `AGENTS.md`
  (no longer requires spawning a fresh agent to review each finished phase).
- **Copilot discovery paths (CodeRabbit):** Discover `~/.copilot/settings.json` and
  `.github/copilot/settings.json` / `settings.local.json` as editable settings;
  also surface managed `config.json` when present (no hide/precedence rule).
  Honor `COPILOT_HOME` for CLI user files (absolute paths only; relative/`~`
  values are ignored with a shared warning helper). Discover Cline `~/Cline/Rules` only
  when `~/Documents/Cline/Rules` is absent. Document Copilot loading shared
  `AGENTS.md`. Canonicalize Windows separators in `RegistryPathMatching.isMatch`;
  make glob visit/match caps injectable on `DiscoveryService`; per-entry
  `handleError` on recursive listing (errors count toward the visit cap;
  stop at `maxGlobEntitiesVisited` without exceeding it;
  prefer `FileSystemException.path` in warnings when available).
- **Planning and release hygiene:** Archived completed implementation plans for Services &
  Discovery, JSONC, the design-system prototype, the Flutter SDK, dependency upgrades, and
  Phase 10 tool expansion after the merged CI matrix passed. Kept the macOS and test-root
  plans active for their remaining manual/default-startup and platform-specific verification.
  Replaced the vague semantic-versioning task with an explicit 0.2.0 release checklist; no
  version was bumped outside a release cut.
- **Documentation-link checker:** Exclude ignored `tmp/` scratch artifacts from both default
  and explicit scans, and isolate Markdown-file eligibility from scan control flow.


- **Collision-free backup filename encoding (2026-08-16).** `BackupService` now encodes the
  original path via a shared `_encodeOriginalPath` helper (percent-escape `%` first, then the OS
  separator → `%2F` and `:` → `%3A`), replacing the non-injective `sep → __` / `: → _drive_`
  substitution where a literal `__` in one path could alias a separator in another (e.g. `/x/y`
  vs `/x__y`), letting their backups list and prune together. `createBackup` and `listBackups`
  share the helper; a regression test covers the former collision. This changes the on-disk
  `.bak` filename format (no existing backups yet to migrate). CodeRabbit review finding.
- **TOML comment preservation: documented and deferred.** `TomlConfigParser.serialize` stays
  lossy (rebuilds from the parsed map, dropping comments/whitespace/order) because the Dart
  `toml` package has no source-preserving editor, unlike the JSON (`json_ast`) and YAML
  (`yaml_edit`) paths. Qodo finding #12. Options — surgical text-splice for the two edited keys,
  vendoring a TOML AST, or status quo — are captured in
  `docs/adr/ADR-001-toml-comment-preservation.md`, with a follow-up trigger. The parser doc
  comment now points at the ADR.
- Template CI pins Markdownlint and applies the repository's established style choices;
  gitleaks receives the read-only pull-request permission it needs for PR scans.
- **References to the private notes repo: cited, not hidden.** The repo stays private, so
  pointing at `kgrizz-git/Notes_and_Ideas` is encouraged rather than avoided — an agent with
  access should read it, since it is more current than any summary here. Convention is
  `repo → path` marked *(private)* rather than a `github.com` hyperlink, which 404s for anyone
  else and gave the false impression the content was reachable. Provenance added to
  `agent-tooling-efficiency.md`, and `source-repos-to-review.md` now lists useful entry points
  (`reference/tools/`, `reference/agents/`, `info/`, `agents_and_skills/`). AGENTS.md principle
  9 is "recommendations stand on their own" — each entry must be actionable without the source,
  which is a floor on quality, not a ban on citing. Principle 10: multi-phase progress is
  written to `.context/`, not remembered.
- Corrected the Modal entry, which credited the maintainer's notes repo for a `modal` skill
  that actually came from `K-Dense-AI/claude-scientific-skills`; now points at Modal's docs.
- `catalog-skills-agents.md`: the auto-chain rule no longer gets its own section. The per-IDE
  table it carried was really "how to install any always-on rule", so it now says that.
- **Python lint in CI.** `template-checks` now runs `ruff check .` (pinned to 0.11.13 to match
  `hooks/.pre-commit-config.yaml`; a version skew is why "it passed locally" stops being true).
  `compileall` only proved the files parse — proof that was insufficient: an F541 had been
  sitting in `hooks/scripts/check_cleanup_hygiene.sh` on main, now fixed. The pre-commit hook
  alone does not cover it either, since it only protects contributors who ran
  `pre-commit install`, and these scripts are policy gates other repos inherit. Adds `ruff.toml`
  so pre-commit and CI read one rule set. `ruff format` is deliberately **not** gated: 11 of 14
  files predate it and reformatting is a separate reviewable change.
- CI path filters gained `docs/**`, `scripts/**`, `tests/**`, `scaffolds/**`, and `ruff.toml`,
  so doc- and Python-only changes actually trigger the checks that cover them.
- **Secret scan no longer breaks on a repo's first push.** `gitleaks-action@v2` derives a range
  from the push event and runs `git log <before>^..<after>`, which fails with "ambiguous
  argument" whenever a push contains the root commit — i.e. the first push of every project
  bootstrapped from this template. Replaced with a pinned, checksum-verified `gitleaks detect`
  over full history: more thorough and immune to the edge case. Drops the now-unneeded
  `pull-requests: read` permission.
- **Removed the stale agent worktree** at `.claude/worktrees/naughty-payne-0208df` (45 MB,
  detached HEAD at an ancestor of `main`, holding the staged-but-reverted `notes_and_ideas/`
  tree). Nothing was tracked in the index, and it had no unique commits. `.gitignore` now
  covers `.claude/worktrees/`, `.worktrees/`, and `worktrees/` — previously this was only in
  `.git/info/exclude`, which is machine-local and would not survive a fresh clone.
- `.gitignore`: added `.agent-state/`, `.serena/`, `.aider*`, `.tokensave/` — rebuildable agent
  indexes and local state.
- `docs/NAVIGATION.md`: fixed five links to template directories that never existed
  (`templates/adrs/`, `briefs/`, `plans/`, `designs/` → the actual flat files).

### Fixed

- **Flutter hook and catalog-integrity review findings:** Removed the Windows
  `shell=True` execution path from `flutter_env.py`. The wrapper now accepts only the
  three hook tasks that the repository configures (metrics, analysis, and tests), clears
  the worktree variables, and launches the fixed Flutter argument vectors without a
  command shell; focused tests cover the Windows branch, rejection before process launch,
  and Unix behavior. Strengthened `--catalog-strict` to require exactly one row for every
  registry tool in the `## Catalog evidence` table rather than accepting name substrings
  anywhere in the document; it now rejects future review dates as well. Added regression
  tests for missing/duplicate rows and future dates, and removed the redundant stale-date
  assertion comment.

- **URL host checks parse the host instead of substring-matching (2026-08-16).**
  `ci/scripts/check_doc_links.py` now compares the parsed hostname (via
  `_host_matches`/`_url_host`) for both the skip-list and the GitHub-redirect
  check, so a domain can't match at an arbitrary position (e.g. `github.com`
  in a path, or a look-alike host `github.com.evil.example`). Clears the
  CodeQL `py/incomplete-url-substring-sanitization` alert, the matching
  Semgrep finding, and SonarCloud's New-Code Security Rating. The URL is
  parsed once inside a guard so a malformed netloc (`urlsplit` `ValueError`,
  e.g. bad IPv6 brackets) becomes a per-link result instead of crashing the
  whole run.
- **Narrower baseline-parse catch in `saveRawConfig` (2026-08-16).**
  `ConfigService` now catches `Exception` (not `Object`) around the baseline
  reparse, so genuine `Error`s (programming bugs) propagate instead of being
  swallowed as an unparseable baseline. Qodo finding.
- **Glob discovery cap now bounds work, not just results (2026-08-16).**
  `DiscoveryService`'s bounded glob enumeration increments its per-glob counter
  for every matching entry (not only newly-added ones), so the `maxEntries`
  cap bounds the scan even when many matches are duplicates already discovered
  via another target. Qodo/CodeRabbit review finding.
- **Windows path deduplication (2026-08-16).** `DiscoveryPreferencesStore` now dedups and
  matches manual paths / project roots via a platform-aware key (case-insensitive on Windows,
  case-sensitive elsewhere), and `DiscoveryService` keys `seenPaths` the same way, so
  differently-cased spellings of the same file no longer produce duplicate preference entries or
  sidebar rows on Windows. No-op on Linux/macOS-posix. Qodo review finding.
- **`saveRawConfig` baseline reparse guard (2026-08-16).** The internal reparse of the pre-edit
  baseline (`config.originalContent`) used to diff structured edits is now wrapped in try/catch;
  a stale/unparseable baseline no longer throws a `ConfigParseException` indistinguishable from a
  genuine invalid-raw-content error — a valid raw edit is written as-is instead. Qodo review finding.


- Unresolved-path recovery Skip now re-checks `mounted` and `loadGeneration`
  before clearing editor state. Restore-from-history writes through
  `BackupService.writeRestoredFile` so missing parent directories are created.
