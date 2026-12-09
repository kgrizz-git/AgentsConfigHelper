import 'dart:io';

import 'package:agents_config_helper/catalog/platform_applicability.dart';
import 'package:agents_config_helper/models/discovery_request.dart';
import 'package:agents_config_helper/models/discovery_result.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:agents_config_helper/services/config_service.dart';
import 'package:agents_config_helper/services/discovery_preferences_store.dart';
import 'package:agents_config_helper/services/discovery_service.dart';
import 'package:agents_config_helper/services/home_directory_resolver.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.g.dart';

/// Provides the app's [ConfigService] singleton.
///
/// Must be overridden at app startup with a configured instance; the
/// default implementation throws.
@Riverpod(keepAlive: true)
ConfigService configService(Ref ref) {
  throw UnimplementedError('configService must be overridden');
}

/// Provides a [DiscoveryService] singleton for scanning the filesystem for
/// agent configuration files.
@Riverpod(keepAlive: true)
DiscoveryService discoveryService(Ref ref) {
  return const DiscoveryService();
}

/// Provides the [IDiscoveryPreferencesStore] singleton used to persist
/// manual file paths and project roots.
@Riverpod(keepAlive: true)
IDiscoveryPreferencesStore discoveryPreferencesStore(Ref ref) {
  return DiscoveryPreferencesStore();
}

/// Exposes the active test root, or null during ordinary application startup.
final testRootPathProvider = Provider<String?>((ref) => null);

/// Returns [path] only when it is absolute and within [testRootPath], when a
/// test root is configured.
String? restrictPathToTestRoot(String? path, String? testRootPath) {
  final absolutePath = absoluteNormalizedPath(path);
  if (testRootPath == null || absolutePath == null) return absolutePath;
  return p.equals(testRootPath, absolutePath) ||
          p.isWithin(testRootPath, absolutePath)
      ? absolutePath
      : null;
}

/// Provides the function used to resolve the current user's home
/// directory.
@Riverpod(keepAlive: true)
String? Function() homeDirectoryResolver(Ref ref) {
  return resolveHomeDirectory;
}

/// Effective Copilot CLI config directory from `COPILOT_HOME`, when set,
/// restricted to the active test root if any.
final copilotHomePathProvider = Provider<String?>((ref) {
  final copilotHomeRaw = nonEmptyEnvironmentVariable('COPILOT_HOME');
  final configuredTestRoot = ref.read(testRootPathProvider);
  return restrictPathToTestRoot(copilotHomeRaw, configuredTestRoot);
});

/// The host platform used to classify catalog target relevance.
///
/// Overridable so widget tests can inject a fixed platform instead of
/// depending on the machine running the tests.
final hostConfigPlatformProvider = Provider<ConfigPlatform>(
  (ref) => resolveHostConfigPlatform(),
);

/// Notifier that runs filesystem discovery and exposes the resulting
/// [DiscoveryResult], combining stored preferences (manual paths, project
/// roots) with the resolved home directory.
///
/// Each call to [build] or [refresh] bumps an internal generation
/// counter; if a refresh's result arrives after a newer refresh started
/// (or after the notifier is disposed), it's discarded instead of
/// overwriting fresher state.
@riverpod
class DiscoveryController extends _$DiscoveryController {
  int _generation = 0;
  bool _disposed = false;

  /// Runs discovery once on first read and whenever the provider is
  /// rebuilt.
  @override
  FutureOr<DiscoveryResult> build() async {
    ref.onDispose(() => _disposed = true);
    _generation++;
    return await _runDiscovery();
  }

  Future<DiscoveryResult> _runDiscovery() async {
    final prefsStore = ref.read(discoveryPreferencesStoreProvider);
    final discoveryService = ref.read(discoveryServiceProvider);

    final prefsResult = await prefsStore.load();
    final prefs = prefsResult.preferences;

    final homeDirRaw = ref.read(homeDirectoryResolverProvider)();
    final homeDir = homeDirRaw != null ? p.normalize(homeDirRaw) : null;

    final copilotHomeRaw = nonEmptyEnvironmentVariable('COPILOT_HOME');
    final configuredTestRoot = ref.read(testRootPathProvider);
    final absoluteCopilotHome = absoluteNormalizedPath(copilotHomeRaw);
    final copilotHome = restrictPathToTestRoot(
      copilotHomeRaw,
      configuredTestRoot,
    );

    final request = DiscoveryRequest(
      normalizedHomePath: homeDir,
      normalizedProjectRoots: prefs.projectRoots,
      manualPaths: prefs.manualFilePaths,
      normalizedCopilotHomePath: copilotHome,
    );

    final result = await discoveryService.discoverConfigs(request);

    final prefsWarnings = [
      for (final w in prefsResult.warnings)
        DiscoveryWarning(path: '', message: w),
    ];

    final warnings = <DiscoveryWarning>[...prefsWarnings, ...result.warnings];

    if (copilotHomeRaw != null && copilotHome == null) {
      warnings.insert(
        0,
        DiscoveryWarning(
          path: copilotHomeRaw,
          message: configuredTestRoot != null && absoluteCopilotHome != null
              ? 'Ignoring COPILOT_HOME because it is outside the test root.'
              : ignoredNonAbsolutePathMessage(
                  sourceLabel: 'COPILOT_HOME',
                  raw: copilotHomeRaw,
                ),
        ),
      );
    }

    if (homeDir == null) {
      // Surface this rather than silently skipping all user-scope
      // discovery: an unresolvable home directory otherwise looks
      // identical to "nothing found".
      warnings.insert(
        0,
        DiscoveryWarning(
          path: '',
          message: copilotHome != null
              ? "Could not resolve the user's home directory; non-Copilot "
                    'user-scope configurations were not searched '
                    '(COPILOT_HOME is still searched).'
              : "Could not resolve the user's home directory; user-scope "
                    'configurations were not searched.',
        ),
      );
    }

    return DiscoveryResult(
      items: result.items,
      warnings: warnings,
      projectRoots: prefs.projectRoots,
      projectRootAliases: prefs.projectRootAliases,
    );
  }

  /// Re-runs discovery, guarding against stale results: if the notifier
  /// is disposed or a newer [refresh] call starts before this one
  /// finishes, its result is dropped instead of being applied to [state].
  Future<void> refresh() async {
    if (_disposed) return;
    state = const AsyncValue.loading();
    _generation++;
    final currentGen = _generation;
    final result = await AsyncValue.guard(_runDiscovery);
    if (!_disposed && _generation == currentGen) {
      state = result;
    }
  }

  /// Persists [path] as a manual file path, then refreshes discovery
  /// results.
  Future<void> addManualPath(String path) async {
    final prefsStore = ref.read(discoveryPreferencesStoreProvider);
    await prefsStore.addManualPath(path);
    await refresh();
  }

  /// Removes [path] from the manual file paths, then refreshes discovery
  /// results.
  Future<void> removeManualPath(String path) async {
    final prefsStore = ref.read(discoveryPreferencesStoreProvider);
    await prefsStore.removeManualPath(path);
    await refresh();
  }

  /// Persists [path] as a project root, then refreshes discovery results.
  Future<void> addProjectRoot(String path) async {
    final prefsStore = ref.read(discoveryPreferencesStoreProvider);
    await prefsStore.addProjectRoot(path);
    await refresh();
  }

  /// Removes [path] from the project roots, then refreshes discovery
  /// results.
  Future<void> removeProjectRoot(String path) async {
    final prefsStore = ref.read(discoveryPreferencesStoreProvider);
    await prefsStore.removeProjectRoot(path);
    await refresh();
  }

  /// Sets or clears the display alias for a registered project root, then
  /// refreshes discovery so the sidebar picks it up.
  Future<void> setProjectRootAlias(String rootPath, String? alias) async {
    final prefsStore = ref.read(discoveryPreferencesStoreProvider);
    await prefsStore.setProjectRootAlias(rootPath, alias);
    await refresh();
  }
}

/// Provides the list of backups on disk for the config at the given file
/// path, sorted most-recent first.
final FutureProviderFamily<List<File>, String> backupListProvider =
    FutureProvider.autoDispose.family<List<File>, String>((
      ref,
      filePath,
    ) async {
      final configService = ref.watch(configServiceProvider);
      // The family key stays unresolved (callers pass config.filePath), but
      // resolve `~` before listing so the filenames match those createBackup
      // writes from the resolved path in saveConfig/saveRawConfig.
      final resolvedPath = configService.resolvePath(filePath);
      return await configService.backupService.listBackups(resolvedPath);
    });
