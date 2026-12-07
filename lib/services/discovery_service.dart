import 'dart:io';

import 'package:agents_config_helper/catalog/registry_path_matching.dart';
import 'package:agents_config_helper/catalog/tool_descriptor_registry.dart';
import 'package:agents_config_helper/models/discovered_config.dart';
import 'package:agents_config_helper/models/discovery_request.dart';
import 'package:agents_config_helper/models/discovery_result.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:agents_config_helper/services/file_operations.dart';
import 'package:agents_config_helper/services/home_directory_resolver.dart';
import 'package:path/path.dart' as p;

/// Service responsible for discovering AI agent configuration files
/// on the local filesystem.
class DiscoveryService {
  /// Creates a discovery service.
  ///
  /// [maxGlobMatches] caps matching files per glob target (sidebar bound).
  /// [maxGlobEntitiesVisited] caps filesystem entries visited per glob so
  /// large non-matching trees cannot hang discovery.
  const new({
    this.maxGlobMatches = 100,
    this.maxGlobEntitiesVisited = 5000,
    this.fileOperations = const LocalFileOperations(),
    this.enableGlobTargets = true,
    this.catalog = ToolDescriptorRegistry.catalog,
    this.caseInsensitive,
  });

  /// Maximum matching entries retained per glob target.
  final int maxGlobMatches;

  /// Maximum filesystem entities visited per glob enumeration.
  final int maxGlobEntitiesVisited;

  /// Filesystem boundary used for exact-match targets.
  final FileOperations fileOperations;

  /// Whether catalog targets containing glob patterns may be enumerated.
  final bool enableGlobTargets;

  /// Catalog targets scanned and matched by this service.
  ///
  /// Defaults to [ToolDescriptorRegistry.catalog]. Tests may inject a
  /// synthetic catalog to exercise target-level propagation, including globs
  /// and manual matching.
  final List<ToolDescriptor> catalog;

  /// Overrides case-sensitivity for path matching and dedup keys.
  ///
  /// Null keeps the platform default (case-insensitive on Windows), which is
  /// the production behavior. Tests inject either value so both arms run on
  /// any runner instead of only on `windows-latest`.
  final bool? caseInsensitive;

  /// Scans the file system for configuration files based on the given
  /// [request].
  Future<DiscoveryResult> discoverConfigs(DiscoveryRequest request) async {
    final items = <DiscoveredConfig>[];
    final warnings = <DiscoveryWarning>[];
    final seenPaths = <String>{};
    final enableClineRulesFallback = await _resolveClineRulesFallback(request);
    final ignoreCase = resolveCaseInsensitive(caseInsensitive: caseInsensitive);
    final requestedCopilotHome = request.normalizedCopilotHomePath;
    final effectiveCopilotHome = absoluteNormalizedPath(requestedCopilotHome);
    if (requestedCopilotHome != null && effectiveCopilotHome == null) {
      warnings.add(
        DiscoveryWarning(
          path: requestedCopilotHome,
          message: ignoredNonAbsolutePathMessage(
            sourceLabel: 'normalizedCopilotHomePath',
            raw: requestedCopilotHome,
          ),
        ),
      );
    }

    // Returns true only when [config] is newly added to [items].
    // When a duplicate path is found, the existing entry's provenance is
    // updated (union) so discovery order does not matter.
    Future<bool> addIfValid(DiscoveredConfig config) async {
      // Dedup by a platform-aware key: case-insensitive on Windows so a manual
      // entry and a catalog target that differ only in case don't produce two
      // sidebar rows for the same file. The fold is ASCII-only, matching
      // [RegistryPathMatching.exactMatch], so a Unicode lookalike path (a
      // Kelvin sign in `.Kiro`, say) stays distinct from its ASCII twin rather
      // than being merged away.
      final pathKey = ignoreCase
          ? foldAsciiCase(config.filePath)
          : config.filePath;
      if (seenPaths.contains(pathKey)) {
        // Merge provenance into the existing entry. Scope stays as-is (set
        // from the first match at discovery time).
        final idx = items.indexWhere(
          (item) =>
              (ignoreCase ? foldAsciiCase(item.filePath) : item.filePath) ==
              pathKey,
        );
        // The seenPaths/items invariants are kept in lockstep, but guard
        // defensively so a future divergence is a clean no-op rather than a
        // RangeError.
        if (idx < 0) {
          seenPaths.add(pathKey);
          return false;
        }
        final existing = items[idx];
        // Only provenance flags are passed; id/filePath/kind are unchanged, so
        // copyWith keeps the existing id stable (it re-derives id only when
        // kind/filePath differ). Scope stays as-is from the first match.
        items[idx] = existing.copyWith(
          fromCatalog: existing.fromCatalog || config.fromCatalog,
          fromManual: existing.fromManual || config.fromManual,
          isPermissions: existing.isPermissions || config.isPermissions,
        );
        return false;
      }

      try {
        if (await fileOperations.fileExists(config.filePath)) {
          items.add(config);
          seenPaths.add(pathKey);
          return true;
        } else if (config.fromManual) {
          // File.exists() is false for a directory; report that distinctly so
          // the user isn't told a path that plainly exists "does not exist".
          final isDirectory = await fileOperations.directoryExists(
            config.filePath,
          );
          warnings.add(
            DiscoveryWarning(
              path: config.filePath,
              message: isDirectory
                  ? 'Manual path is a directory, not a configuration file.'
                  : 'Manual path does not exist.',
            ),
          );
        }
      } on Object catch (e) {
        warnings.add(
          DiscoveryWarning(
            path: config.filePath,
            message: 'Error accessing file: $e',
          ),
        );
      }
      return false;
    }

    Future<void> processTarget(
      String expectedPattern,
      ConfigTarget target,
      ToolDescriptor descriptor,
      ConfigLocationScope scope,
    ) async {
      if (!expectedPattern.contains('*')) {
        // Exact match
        final config = DiscoveredConfig.fromPath(
          filePath: expectedPattern,
          scope: scope,
          kind: target.kind,
          format: target.format,
          sourceLabel: descriptor.displayName,
          descriptor: descriptor,
          fromCatalog: true,
          isPermissions: target.isPermissions,
        );
        await addIfValid(config);
      } else {
        if (!enableGlobTargets) {
          // Test-root mode deliberately avoids this dart:io traversal. This is
          // an expected limitation, not a user-facing discovery failure.
          return;
        }
        await _enumerateGlobTarget(
          expectedPattern: expectedPattern,
          target: target,
          descriptor: descriptor,
          scope: scope,
          warnings: warnings,
          addIfValid: addIfValid,
          ignoreCase: ignoreCase,
        );
      }
    }

    // 1. User targets
    await _discoverUserTargets(
      request: request,
      enableClineRulesFallback: enableClineRulesFallback,
      normalizedCopilotHomePath: effectiveCopilotHome,
      processTarget: processTarget,
    );

    // 2. Project targets
    for (final root in request.normalizedProjectRoots) {
      for (final descriptor in catalog) {
        for (final target in descriptor.targets) {
          if (target.scope == ConfigLocationScope.project) {
            final expectedPattern = p.normalize(
              p.join(root, target.relativePath),
            );
            await processTarget(
              expectedPattern,
              target,
              descriptor,
              ConfigLocationScope.project,
            );
          }
        }
      }
    }

    // 3. Manual paths
    for (final manualPath in request.manualPaths) {
      final normalizedPath = p.normalize(manualPath);
      try {
        final match = RegistryPathMatching.matchPath(
          normalizedPath,
          catalog: catalog,
          caseInsensitive: caseInsensitive,
          normalizedHomePath: request.normalizedHomePath,
          normalizedProjectRoots: request.normalizedProjectRoots,
          normalizedCopilotHomePath: effectiveCopilotHome,
          enableClineRulesFallback: enableClineRulesFallback,
        );

        final config = DiscoveredConfig.fromPath(
          filePath: normalizedPath,
          scope: match.scope,
          kind: match.kind,
          format: match.format,
          sourceLabel: match.sourceLabel,
          descriptor: match.descriptor,
          fromManual: true,
          isPermissions: match.isPermissions,
        );

        await addIfValid(config);
      } on ValidationException catch (e) {
        warnings.add(
          DiscoveryWarning(path: normalizedPath, message: e.message),
        );
      } on Object catch (e) {
        warnings.add(
          DiscoveryWarning(
            path: normalizedPath,
            message: 'Error processing path: $e',
          ),
        );
      }
    }

    return DiscoveryResult(items: items, warnings: warnings);
  }

  /// Bounded recursive/non-recursive glob walk for one catalog target.
  ///
  /// This uses `dart:io` traversal, so test-root mode must keep glob targets
  /// disabled until they have a descriptor-relative implementation.
  Future<void> _enumerateGlobTarget({
    required String expectedPattern,
    required ConfigTarget target,
    required ToolDescriptor descriptor,
    required ConfigLocationScope scope,
    required List<DiscoveryWarning> warnings,
    required Future<bool> Function(DiscoveredConfig config) addIfValid,
    required bool ignoreCase,
  }) async {
    try {
      var dirPath = p.dirname(expectedPattern);
      while (dirPath.contains('*') || dirPath.contains('?')) {
        final nextDirPath = p.dirname(dirPath);
        if (nextDirPath == dirPath) break;
        dirPath = nextDirPath;
      }
      // Resolve the fixed directory honoring the case override. A
      // case-sensitive filesystem rejects a target whose fixed component
      // differs in case from what is on disk, which would skip every file
      // under it before per-file matching could apply the override. Per-file
      // matching still uses [expectedPattern]: its regex already folds case.
      //
      var matchCount = 0;
      var visitedCount = 0;
      var truncatedMatches = false;
      var truncatedVisit = false;
      final maxEntries = maxGlobMatches;
      final maxEntitiesVisited = maxGlobEntitiesVisited;

      // Shared so the early return below reports the same truncation as the
      // enumeration loop; otherwise the flag would be set after the code that
      // reads it had already been skipped.
      void addVisitCapWarning() {
        warnings.add(
          DiscoveryWarning(
            path: expectedPattern,
            message:
                'Glob enumeration hit the $maxEntitiesVisited-entity '
                'visit cap; some matches may have been omitted.',
          ),
        );
      }

      // Resolution enumerates parent entries too, so it counts against the
      // same visit budget the walk below is bounded by; exhausting it reports
      // the same truncation rather than spending an unbounded amount of work
      // looking for a case-variant directory.
      final resolution = await resolveGlobDirectory(
        dirPath,
        ignoreCase: ignoreCase,
        maxEntries: maxEntitiesVisited - visitedCount,
      );
      visitedCount += resolution.entriesVisited;
      if (resolution.budgetExhausted) {
        truncatedVisit = true;
        addVisitCapWarning();
        return;
      }
      final resolvedDir = resolution.directory;
      if (resolvedDir == null) return;
      final dir = Directory(resolvedDir);
      // Checking directory existence asynchronously avoids blocking the UI.
      // ignore: avoid_slow_async_io
      if (!await dir.exists()) return;

      final remaining = p.relative(expectedPattern, from: dirPath);
      final remainingSegments = remaining
          .split(RegExp(r'[/\\]'))
          .where((s) => s.isNotEmpty)
          .toList();
      final needsRecursion =
          remaining.contains('**') || remainingSegments.length > 1;

      try {
        await for (final entity
            in dir
                .list(recursive: needsRecursion, followLinks: false)
                .handleError((Object error, StackTrace stackTrace) {
                  if (visitedCount >= maxEntitiesVisited) {
                    truncatedVisit = true;
                    throw const _GlobVisitCapExceeded();
                  }
                  visitedCount++;
                  final failingPath =
                      error is FileSystemException && error.path != null
                      ? error.path!
                      : expectedPattern;
                  warnings.add(
                    DiscoveryWarning(
                      path: failingPath,
                      message:
                          'Skipped unreadable entry while enumerating '
                          'glob: $error',
                    ),
                  );
                })) {
          if (visitedCount >= maxEntitiesVisited) {
            truncatedVisit = true;
            break;
          }
          visitedCount++;
          if (entity is File &&
              ToolDescriptorRegistry.isMatch(
                expectedPattern,
                entity.path,
                caseInsensitive: caseInsensitive,
              )) {
            if (matchCount >= maxEntries) {
              truncatedMatches = true;
              break;
            }
            matchCount++;
            final config = DiscoveredConfig.fromPath(
              filePath: entity.path,
              scope: scope,
              kind: target.kind,
              format: target.format,
              sourceLabel: descriptor.displayName,
              descriptor: descriptor,
              fromCatalog: true,
              isPermissions: target.isPermissions,
            );
            await addIfValid(config);
          }
        }
      } on _GlobVisitCapExceeded {
        // truncatedVisit already set; stop this glob target.
      }

      if (truncatedMatches) {
        warnings.add(
          DiscoveryWarning(
            path: expectedPattern,
            message:
                'Glob enumeration hit the $maxEntries-entry cap; '
                'some matches may have been omitted.',
          ),
        );
      } else if (truncatedVisit) {
        addVisitCapWarning();
      }
    } on Object catch (e) {
      warnings.add(
        DiscoveryWarning(
          path: expectedPattern,
          message: 'Error enumerating glob target: $e',
        ),
      );
    }
  }

  /// Enumerates catalog user-scope targets for [request].
  ///
  /// When home is unresolved but `COPILOT_HOME` is set, only Copilot CLI user
  /// targets are enumerated against that override directory.
  Future<void> _discoverUserTargets({
    required DiscoveryRequest request,
    required bool enableClineRulesFallback,
    required String? normalizedCopilotHomePath,
    required Future<void> Function(
      String expectedPattern,
      ConfigTarget target,
      ToolDescriptor descriptor,
      ConfigLocationScope scope,
    )
    processTarget,
  }) async {
    final home = request.normalizedHomePath;
    final copilotHome = normalizedCopilotHomePath;
    if (home == null && copilotHome == null) return;

    for (final descriptor in catalog) {
      for (final target in descriptor.targets) {
        if (target.scope != ConfigLocationScope.user) continue;
        if (home == null &&
            !RegistryPathMatching.isCopilotCliUserTarget(target.relativePath)) {
          continue;
        }
        if (!enableClineRulesFallback &&
            RegistryPathMatching.isClineRulesFallbackTarget(
              target.relativePath,
            )) {
          continue;
        }
        final expectedPattern = RegistryPathMatching.resolveUserTargetPattern(
          normalizedHomePath: home,
          relativePath: target.relativePath,
          normalizedCopilotHomePath: copilotHome,
        );
        if (expectedPattern == null) continue;
        await processTarget(
          expectedPattern,
          target,
          descriptor,
          ConfigLocationScope.user,
        );
      }
    }
  }

  /// Resolves whether the Cline `~/Cline/Rules` fallback should be scanned.
  ///
  /// Explicit [DiscoveryRequest.enableClineRulesFallback] wins; otherwise
  /// auto-detects by checking `~/Documents/Cline/Rules`.
  Future<bool> _resolveClineRulesFallback(DiscoveryRequest request) async {
    final override = request.enableClineRulesFallback;
    if (override != null) return override;
    final home = request.normalizedHomePath;
    if (home == null) return true;
    return !await fileOperations.directoryExists(
      p.join(home, 'Documents', 'Cline', 'Rules'),
    );
  }
}

/// Thrown from glob `handleError` when error events exhaust the visit cap.
class _GlobVisitCapExceeded implements Exception {
  const new();
}
