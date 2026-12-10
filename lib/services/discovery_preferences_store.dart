import 'dart:convert';
import 'dart:io';

import 'package:agents_config_helper/models/discovery_preferences.dart';
import 'package:agents_config_helper/services/file_operations.dart';
import 'package:agents_config_helper/services/project_root_labels.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Maximum project-root alias length, measured in Unicode code points.
///
/// Shared with the rename dialog so the two layers cannot drift.
const int maxProjectRootAliasLength = 60;

/// Persists and retrieves user-configured discovery preferences (manual
/// file paths and project roots).
abstract class IDiscoveryPreferencesStore {
  /// Loads the current preferences, applying normalization and validation
  /// and collecting any issues encountered as warnings rather than errors.
  Future<DiscoveryPreferencesResult> load();

  /// Adds [path] to the manual file paths list.
  Future<void> addManualPath(String path);

  /// Removes [path] from the manual file paths list, if present.
  Future<void> removeManualPath(String path);

  /// Adds [path] to the project roots list.
  Future<void> addProjectRoot(String path);

  /// Removes [path] from the project roots list, if present.
  Future<void> removeProjectRoot(String path);

  /// Sets the display alias for the registered project root [rootPath].
  ///
  /// A null or blank [alias] clears it. Setting requires [rootPath] to be a
  /// currently registered root; clearing does not, so an orphan alias can
  /// always be removed.
  Future<void> setProjectRootAlias(String rootPath, String? alias);

  /// Enables structured TOML saves, which discard comments and reformat
  /// the document. This is an explicit opt-in because the current Dart
  /// TOML package has no source-preserving editor.
  Future<void> enableTomlStructuredSave();

  /// Disables structured TOML saves, returning to the default read-only
  /// state for TOML structured controls.
  Future<void> disableTomlStructuredSave();
}

/// Thrown when a path passed to the preferences store is not usable
/// (empty or not absolute).
class InvalidPathException implements Exception {
  const new(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Thrown when an alias value is empty where a value is required, longer than
/// the supported length, or contains control characters.
class InvalidAliasException implements Exception {
  const new(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Thrown when a mutation would have to save over a preferences file that
/// could not be read, which would replace the stored values with defaults.
class PreferencesUnreadableException implements Exception {
  const new(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Thrown when an alias is set for a path that is not a registered project
/// root.
class UnregisteredProjectRootException implements Exception {
  const new(this.path);

  final String path;

  @override
  String toString() => 'Not a registered project root: $path';
}

/// Default, file-backed implementation of [IDiscoveryPreferencesStore].
///
/// Preferences are persisted as JSON in the application support directory
/// and written atomically (temp file + rename) so an interrupted write
/// can't corrupt the file. Mutating operations (add/remove) are chained
/// through [_serialize] so concurrent load-modify-save sequences don't
/// race and silently drop each other's changes.
class DiscoveryPreferencesStore implements IDiscoveryPreferencesStore {
  /// Creates a store backed by [fileName] inside the directory returned by
  /// [getDirectory] (defaults to the application support directory).
  new({
    Future<Directory> Function()? getDirectory,
    this.fileName = 'discovery_preferences.json',
    FileOperations? fileOperations,
    this._allowedRootPath,
  }) : getDirectory = getDirectory ?? getApplicationSupportDirectory,
       _fileOperations = fileOperations ?? const LocalFileOperations();

  /// Resolves the directory that houses the preferences file.
  final Future<Directory> Function() getDirectory;

  /// Name of the preferences file within [getDirectory].
  final String fileName;
  final FileOperations _fileOperations;
  final String? _allowedRootPath;

  // Chains mutations so concurrent load-modify-save sequences don't
  // race each other (lost updates / temp file collisions).
  Future<void> _pending = Future<void>.value();

  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<String> _getFilePath() async {
    final directory = await getDirectory();
    return p.join(directory.path, fileName);
  }

  /// Loads preferences from disk, tolerating a missing or corrupt file.
  ///
  /// Malformed JSON, unexpected types, non-absolute paths, and duplicate
  /// or empty entries are reported as warnings rather than thrown; the
  /// returned preferences are always usable, falling back to empty lists
  /// when validation fails.
  @override
  Future<DiscoveryPreferencesResult> load() async {
    final filePath = await _getFilePath();
    if (!await _fileOperations.fileExists(filePath)) {
      return const DiscoveryPreferencesResult(
        preferences: DiscoveryPreferences(),
      );
    }

    final warnings = <String>[];
    String content;
    try {
      content = await _fileOperations.readText(filePath);
    } on Object catch (e) {
      warnings.add('Failed to read preferences file: $e');
      return DiscoveryPreferencesResult(
        preferences: const DiscoveryPreferences(),
        warnings: warnings,
        loadFailed: true,
      );
    }

    dynamic json;
    try {
      json = jsonDecode(content);
    } on Object catch (e) {
      warnings.add('Preferences file contains invalid JSON: $e');
      return DiscoveryPreferencesResult(
        preferences: const DiscoveryPreferences(),
        warnings: warnings,
        loadFailed: true,
      );
    }

    if (json is! Map<String, dynamic>) {
      warnings.add('Preferences file must contain a JSON object at the root.');
      return DiscoveryPreferencesResult(
        preferences: const DiscoveryPreferences(),
        warnings: warnings,
        loadFailed: true,
      );
    }

    // Check types
    if (json.containsKey('version') && json['version'] is! int) {
      warnings.add("'version' is not an integer.");
    }

    final manualPathsRaw = json['manualFilePaths'];
    if (manualPathsRaw != null && manualPathsRaw is! List) {
      warnings.add("'manualFilePaths' is not a list.");
    } else if (manualPathsRaw is List) {
      final invalidPaths = manualPathsRaw.where((e) => e is! String).toList();
      if (invalidPaths.isNotEmpty) {
        warnings.add("'manualFilePaths' contains non-string elements.");
      }
    }

    final projectRootsRaw = json['projectRoots'];
    if (projectRootsRaw != null && projectRootsRaw is! List) {
      warnings.add("'projectRoots' is not a list.");
    } else if (projectRootsRaw is List) {
      final invalidRoots = projectRootsRaw.where((e) => e is! String).toList();
      if (invalidRoots.isNotEmpty) {
        warnings.add("'projectRoots' contains non-string elements.");
      }
    }

    final aliasesRaw = json['projectRootAliases'];
    if (aliasesRaw != null && aliasesRaw is! Map) {
      warnings.add("'projectRootAliases' is not an object.");
    } else if (aliasesRaw is Map &&
        aliasesRaw.entries.any(
          (entry) => entry.key is! String || entry.value is! String,
        )) {
      warnings.add('Ignored non-string entries in projectRootAliases.');
    }

    // Parse it
    var prefs = DiscoveryPreferences.fromJson(json);

    // Normalize and deduplicate
    final dedupedManualPaths = _normalizeAndFilterPaths(
      prefs.manualFilePaths,
      'manualFilePaths',
      collectWarnings: true,
      warnings: warnings,
    );
    final dedupedProjectRoots = _normalizeAndFilterPaths(
      prefs.projectRoots,
      'projectRoots',
      collectWarnings: true,
      warnings: warnings,
    );

    final validatedAliases = _normalizeAndValidateAliases(
      prefs.projectRootAliases,
      dedupedProjectRoots,
      collectWarnings: true,
      warnings: warnings,
    );

    prefs = prefs.copyWith(
      manualFilePaths: dedupedManualPaths,
      projectRoots: dedupedProjectRoots,
      projectRootAliases: validatedAliases,
    );

    return DiscoveryPreferencesResult(preferences: prefs, warnings: warnings);
  }

  Future<void> _save(DiscoveryPreferences preferences) async {
    final filePath = await _getFilePath();

    // Normalize and deduplicate before saving
    final dedupedManualPaths = _normalizeAndFilterPaths(
      preferences.manualFilePaths,
      'manualFilePaths',
      collectWarnings: false,
    );
    final dedupedProjectRoots = _normalizeAndFilterPaths(
      preferences.projectRoots,
      'projectRoots',
      collectWarnings: false,
    );

    final prefsToSave = preferences.copyWith(
      manualFilePaths: dedupedManualPaths,
      projectRoots: dedupedProjectRoots,
      projectRootAliases: _normalizeAndValidateAliases(
        preferences.projectRootAliases,
        dedupedProjectRoots,
        collectWarnings: false,
      ),
    );

    const encoder = JsonEncoder.withIndent('  ');
    final jsonString = encoder.convert(prefsToSave.toJson());

    await _fileOperations.writeTextAtomically(filePath, jsonString);
  }

  /// Trims, drops empties, normalizes, deduplicates, and filters to absolute
  /// paths. When [collectWarnings] is true, writes the distinct dedup and
  /// non-absolute warnings (formatted with [fieldName]) into [warnings].
  List<String> _normalizeAndFilterPaths(
    List<String> input,
    String fieldName, {
    required bool collectWarnings,
    List<String>? warnings,
  }) {
    final allowRootPath = fieldName == 'projectRoots';
    // Dedup by a platform-aware key so differently-cased spellings of the same
    // path fold together on case-insensitive platforms (Windows), while the
    // first-seen spelling is preserved for display.
    final seenKeys = <String>{};
    final deduped = <String>[];
    for (final fp in input) {
      final trimmed = fp.trim();
      if (trimmed.isEmpty) continue;
      final normalized = p.normalize(trimmed);
      if (seenKeys.add(_pathDedupKey(normalized))) {
        deduped.add(normalized);
      }
    }
    if (collectWarnings) {
      if (deduped.length != input.length) {
        warnings!.add("Removed duplicate or empty paths from '$fieldName'.");
      }
      for (final bad in deduped.where((fp) => !p.isAbsolute(fp))) {
        warnings!.add("Ignored non-absolute path: '$bad'");
      }
      final allowedRootPath = _allowedRootPath;
      if (allowedRootPath != null) {
        for (final outside in deduped.where(
          (path) =>
              p.isAbsolute(path) &&
              !_isAllowedTestRootPath(
                allowedRootPath,
                path,
                allowRootPath: allowRootPath,
              ),
        )) {
          warnings!.add("Ignored path outside the test root: '$outside'");
        }
      }
    }
    final allowedRootPath = _allowedRootPath;
    return deduped
        .where(
          (path) =>
              p.isAbsolute(path) &&
              (allowedRootPath == null ||
                  _isAllowedTestRootPath(
                    allowedRootPath,
                    path,
                    allowRootPath: allowRootPath,
                  )),
        )
        .toList();
  }

  /// Rekeys, validates, and prunes [aliases] against [projectRoots].
  ///
  /// Keys are normalized and matched to a registered root by [_pathDedupKey]
  /// (case-insensitive on Windows only), then rewritten to that root's exact
  /// spelling so a later exact lookup cannot miss. When several stored keys map
  /// to one root, the key that already equals the registered spelling wins;
  /// otherwise the first in file order wins. Values are trimmed and must be
  /// non-blank, at most [maxProjectRootAliasLength] code points, and free of
  /// control characters.
  ///
  /// When [collectWarnings] is true, one warning per category is appended to
  /// [warnings].
  Map<String, String> _normalizeAndValidateAliases(
    Map<String, String> aliases,
    List<String> projectRoots, {
    required bool collectWarnings,
    List<String>? warnings,
  }) {
    if (aliases.isEmpty) return const {};

    final spellingByKey = <String, String>{};
    for (final root in projectRoots) {
      spellingByKey.putIfAbsent(_pathDedupKey(root), () => root);
    }

    var droppedInvalid = false;
    var droppedOrphan = false;

    final exact = <String, String>{};
    final fallback = <String, String>{};
    final candidateCounts = <String, int>{};
    for (final entry in aliases.entries) {
      final rawKey = entry.key;
      if (rawKey.trim().isEmpty || !p.isAbsolute(rawKey.trim())) {
        droppedOrphan = true;
        continue;
      }
      final trimmedKey = rawKey.trim();
      final normalizedKey = p.normalize(trimmedKey);
      final rootSpelling = spellingByKey[_pathDedupKey(normalizedKey)];
      if (rootSpelling == null) {
        droppedOrphan = true;
        continue;
      }

      final trimmedValue = entry.value.trim();
      if (trimmedValue.isEmpty) {
        droppedInvalid = true;
        continue;
      }
      final hasControl = entry.value.runes.any(
        (rune) => rune <= 0x1f || (rune >= 0x7f && rune <= 0x9f),
      );
      if (hasControl || trimmedValue.runes.length > maxProjectRootAliasLength) {
        droppedInvalid = true;
        continue;
      }

      candidateCounts.update(
        rootSpelling,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
      // Exactness is a property of the written key, not of its trimmed form:
      // a padded key is still *recognized* (via trimmedKey) but must not
      // outrank the unpadded spelling as the canonical one.
      if (rawKey == rootSpelling) {
        exact[rootSpelling] = trimmedValue;
      } else {
        fallback.putIfAbsent(rootSpelling, () => trimmedValue);
      }
    }

    // Merge detection is derived from the counts rather than from hit order, so
    // a case-variant key stored before or after the exact spelling reports the
    // same merge.

    final result = <String, String>{...fallback, ...exact};
    final mergedKeys = candidateCounts.values.any((count) => count > 1);
    if (collectWarnings) {
      if (droppedInvalid) {
        warnings!.add('Ignored invalid alias values in projectRootAliases.');
      }
      if (droppedOrphan) {
        warnings!.add(
          'Ignored aliases for unregistered or non-absolute project roots.',
        );
      }
      if (mergedKeys) {
        warnings!.add('Merged duplicate projectRootAliases keys.');
      }
    }
    return result;
  }

  /// Comparison key for path deduplication and removal matching.
  /// Case-insensitive on platforms with case-insensitive filesystems
  /// (Windows); case-sensitive elsewhere.
  static String _pathDedupKey(String normalizedPath) =>
      Platform.isWindows ? normalizedPath.toLowerCase() : normalizedPath;

  static bool _isAllowedTestRootPath(
    String rootPath,
    String path, {
    required bool allowRootPath,
  }) =>
      (allowRootPath && p.equals(rootPath, path)) || p.isWithin(rootPath, path);

  /// Validates that [path] is non-empty (after trimming) and absolute.
  /// Throws [InvalidPathException] otherwise.
  String _validatePath(String path, {bool allowRootPath = false}) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      throw const InvalidPathException('Path must not be empty.');
    }
    if (!p.isAbsolute(trimmed)) {
      throw InvalidPathException("Path must be absolute: '$trimmed'");
    }
    final normalized = p.normalize(trimmed);
    final allowedRootPath = _allowedRootPath;
    if (allowedRootPath != null &&
        !_isAllowedTestRootPath(
          allowedRootPath,
          normalized,
          allowRootPath: allowRootPath,
        )) {
      throw InvalidPathException('Path is outside the test root: $normalized');
    }
    return normalized;
  }

  /// Validates [path] and appends it to the manual file paths list.
  ///
  /// Throws [InvalidPathException] if [path] is empty or not absolute.
  @override
  Future<void> addManualPath(String path) {
    final validated = _validatePath(path);
    return _serialize(() async {
      final result = await load();
      var prefs = result.preferences;
      prefs = prefs.copyWith(
        manualFilePaths: [...prefs.manualFilePaths, validated],
      );
      await _save(prefs);
    });
  }

  /// Removes [path] from the manual file paths list, comparing normalized
  /// forms so equivalent paths (e.g. differing only in trailing
  /// separators) still match.
  @override
  Future<void> removeManualPath(String path) {
    return _serialize(() async {
      final result = await load();
      final prefs = result.preferences;
      final keyToRemove = _pathDedupKey(p.normalize(path.trim()));
      final updatedPaths = prefs.manualFilePaths
          .where((fp) => _pathDedupKey(p.normalize(fp.trim())) != keyToRemove)
          .toList();
      await _save(prefs.copyWith(manualFilePaths: updatedPaths));
    });
  }

  /// Validates [path] and appends it to the project roots list.
  ///
  /// Throws [InvalidPathException] if [path] is empty or not absolute.
  @override
  Future<void> addProjectRoot(String path) {
    final validated = _validatePath(path, allowRootPath: true);
    return _serialize(() async {
      final result = await load();
      var prefs = result.preferences;
      prefs = prefs.copyWith(projectRoots: [...prefs.projectRoots, validated]);
      await _save(prefs);
    });
  }

  /// Removes [path] from the project roots list, comparing normalized
  /// forms so equivalent paths still match.
  @override
  Future<void> removeProjectRoot(String path) {
    return _serialize(() async {
      final result = await load();
      final prefs = result.preferences;
      final keyToRemove = _pathDedupKey(p.normalize(path.trim()));
      final updatedRoots = prefs.projectRoots
          .where((fp) => _pathDedupKey(p.normalize(fp.trim())) != keyToRemove)
          .toList();
      // Drop the alias in the same write so removing a root cannot leave an
      // orphan behind.
      final updatedAliases = {
        for (final entry in prefs.projectRootAliases.entries)
          if (_pathDedupKey(entry.key) != keyToRemove) entry.key: entry.value,
      };
      await _save(
        prefs.copyWith(
          projectRoots: updatedRoots,
          projectRootAliases: updatedAliases,
        ),
      );
    });
  }

  /// Loads preferences for a mutation, refusing to proceed when the file could
  /// not be read at all.
  ///
  /// A failed read yields defaults; saving them would overwrite whatever is on
  /// disk. Recoverable malformed entries do not fail the load, so they are
  /// still cleaned up by the save.
  Future<DiscoveryPreferences> _loadForMutation() async {
    final result = await load();
    if (result.loadFailed) {
      throw const PreferencesUnreadableException(
        'Preferences could not be read, so they were left untouched.',
      );
    }
    return result.preferences;
  }

  /// Validates [alias] for storage, throwing [InvalidAliasException].
  ///
  /// Order matters: blankness is decided after trimming, but control characters
  /// are rejected anywhere in the original input so a leading or trailing tab
  /// cannot disappear into [String.trim]. Length is measured on the trimmed
  /// value in Unicode code points.
  String _validateAlias(String alias) {
    final trimmed = alias.trim();
    if (trimmed.isEmpty) {
      throw const InvalidAliasException('Alias must not be empty.');
    }
    final hasControlCharacter = alias.runes.any(
      (rune) => rune <= 0x1f || (rune >= 0x7f && rune <= 0x9f),
    );
    if (hasControlCharacter) {
      throw const InvalidAliasException(
        'Alias must not contain control characters or line breaks.',
      );
    }
    if (trimmed.runes.length > maxProjectRootAliasLength) {
      throw const InvalidAliasException(
        'Alias must be $maxProjectRootAliasLength code points or fewer.',
      );
    }
    return trimmed;
  }

  @override
  Future<void> setProjectRootAlias(String rootPath, String? alias) {
    final trimmed = alias?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      // Clearing bypasses the registered-root check so an orphan alias left on
      // disk can always be removed; it is a no-op when nothing matches.
      final keyToRemove = _pathDedupKey(p.normalize(rootPath.trim()));
      return _serialize(() async {
        final prefs = await _loadForMutation();
        final updated = {
          for (final entry in prefs.projectRootAliases.entries)
            if (_pathDedupKey(entry.key) != keyToRemove) entry.key: entry.value,
        };
        await _save(prefs.copyWith(projectRootAliases: updated));
      });
    }

    final validatedRoot = _validatePath(rootPath, allowRootPath: true);
    final validatedAlias = _validateAlias(alias!);
    return _serialize(() async {
      final prefs = await _loadForMutation();
      final rootKey = _pathDedupKey(validatedRoot);
      final registered = prefs.projectRoots
          .where((root) => _pathDedupKey(root) == rootKey)
          .toList();
      if (registered.isEmpty) {
        throw UnregisteredProjectRootException(validatedRoot);
      }
      // Key by the registered spelling so later exact lookups hit.
      final updated = {
        ...prefs.projectRootAliases,
        registered.first: validatedAlias,
      };
      // Re-check against the state just loaded, not the caller's possibly
      // stale snapshot, and apply the same rule the dialog does: reject an edit
      // that would be demoted itself or would hide another root's visible name,
      // while still allowing an edit that restores a previously hidden one.
      final baseline = effectiveRootLabels(
        projectRoots: prefs.projectRoots,
        projectRootAliases: prefs.projectRootAliases,
      );
      final resolved = effectiveRootLabels(
        projectRoots: prefs.projectRoots,
        projectRootAliases: updated,
      );
      if (resolved[registered.first] != validatedAlias) {
        throw const InvalidAliasException(
          'Another project root already uses that name.',
        );
      }
      for (final root in prefs.projectRoots) {
        if (root == registered.first) continue;
        final alias = prefs.projectRootAliases[root];
        if (alias == null) continue;
        final wasVisible = baseline[root] == alias;
        final stillVisible = resolved[root] == alias;
        if (wasVisible && !stillVisible) {
          throw const InvalidAliasException(
            'Another project root already uses that name.',
          );
        }
      }
      await _save(prefs.copyWith(projectRootAliases: updated));
    });
  }

  @override
  Future<void> enableTomlStructuredSave() {
    return _serialize(() async {
      final result = await load();
      final prefs = result.preferences;
      if (!prefs.tomlStructuredSaveEnabled) {
        await _save(prefs.copyWith(tomlStructuredSaveEnabled: true));
      }
    });
  }

  @override
  Future<void> disableTomlStructuredSave() {
    return _serialize(() async {
      final result = await load();
      final prefs = result.preferences;
      if (prefs.tomlStructuredSaveEnabled) {
        await _save(prefs.copyWith(tomlStructuredSaveEnabled: false));
      }
    });
  }
}
