import 'dart:async';

import 'package:agents_config_helper/models/discovered_config.dart';
import 'package:agents_config_helper/models/discovery_preferences.dart';
import 'package:agents_config_helper/models/discovery_request.dart';
import 'package:agents_config_helper/models/discovery_result.dart';
import 'package:agents_config_helper/models/tool_config.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:agents_config_helper/services/backup_service.dart';
import 'package:agents_config_helper/services/config_service.dart';
import 'package:agents_config_helper/services/discovery_preferences_store.dart';
import 'package:agents_config_helper/services/discovery_service.dart';
import 'package:path/path.dart' as p;

/// Fakes shared by the app-shell widget tests.
class FakeConfigService extends ConfigService {
  new(BackupService backupService) : super(backupService: backupService);

  @override
  Future<ToolConfig> loadDiscoveredConfig(DiscoveredConfig config) async {
    return ToolConfig(
      toolName: config.filePath.contains('cursor') ? 'Cursor' : 'Claude',
      filePath: config.filePath,
      format: ConfigFormat.json,
      rules: const ['original rule'],
    );
  }
}

class EmptyConfigService extends ConfigService {
  new(BackupService backupService) : super(backupService: backupService);

  @override
  Future<ToolConfig> loadDiscoveredConfig(DiscoveredConfig config) async {
    return ToolConfig(
      toolName: 'Claude',
      filePath: config.filePath,
      format: ConfigFormat.json,
    );
  }
}

class FakeDiscoveryService extends DiscoveryService {
  new({this.includeManualPaths = false});

  final bool includeManualPaths;

  @override
  Future<DiscoveryResult> discoverConfigs(DiscoveryRequest request) async {
    final items = <DiscoveredConfig>[
      DiscoveredConfig.fromPath(
        filePath: '~/.claude/settings.json',
        scope: ConfigLocationScope.user,
        kind: ConfigSourceKind.structuredConfig,
        format: ConfigFormat.json,
        sourceLabel: 'Claude Code',
      ),
      DiscoveredConfig.fromPath(
        filePath: '~/.cursor/permissions.json',
        scope: ConfigLocationScope.user,
        kind: ConfigSourceKind.structuredConfig,
        format: ConfigFormat.json,
        sourceLabel: 'Cursor',
      ),
    ];
    if (includeManualPaths) {
      for (final manualPath in request.manualPaths) {
        items.add(
          DiscoveredConfig.fromPath(
            filePath: p.normalize(manualPath),
            scope: ConfigLocationScope.manual,
            kind: ConfigSourceKind.structuredConfig,
            format: ConfigFormat.json,
            sourceLabel: 'Manual Config',
            fromManual: true,
          ),
        );
      }
    }
    return DiscoveryResult(items: items);
  }
}

class WarningDiscoveryService extends DiscoveryService {
  @override
  Future<DiscoveryResult> discoverConfigs(DiscoveryRequest request) async {
    return DiscoveryResult(
      items: [
        DiscoveredConfig.fromPath(
          filePath: '~/.claude/settings.json',
          scope: ConfigLocationScope.user,
          kind: ConfigSourceKind.structuredConfig,
          format: ConfigFormat.json,
          sourceLabel: 'Claude Code',
        ),
      ],
      warnings: const [
        DiscoveryWarning(path: '/nope', message: 'Manual path does not exist.'),
      ],
    );
  }
}

class FakePreferencesStore implements IDiscoveryPreferencesStore {
  new({this.removeRootError});

  final Exception? removeRootError;
  final addedManualPaths = <String>[];
  final addedProjectRoots = <String>[];
  final removedProjectRoots = <String>[];

  @override
  Future<DiscoveryPreferencesResult> load() async {
    return DiscoveryPreferencesResult(
      preferences: DiscoveryPreferences(
        projectRoots: addedProjectRoots.toList(),
      ),
    );
  }

  @override
  Future<void> addManualPath(String path) async {
    addedManualPaths.add(path);
  }

  @override
  Future<void> removeManualPath(String path) async {}
  @override
  Future<void> addProjectRoot(String path) async {
    addedProjectRoots.add(path);
  }

  @override
  Future<void> removeProjectRoot(String path) async {
    if (removeRootError != null) throw removeRootError!;
    removedProjectRoots.add(path);
    addedProjectRoots.remove(path);
  }

  @override
  Future<void> setProjectRootAlias(String rootPath, String? alias) =>
      throw UnsupportedError('setProjectRootAlias is not supported here');

  @override
  Future<void> enableTomlStructuredSave() async {}

  @override
  Future<void> disableTomlStructuredSave() async {}
}

class DelayedPreferencesStore implements IDiscoveryPreferencesStore {
  new(this._manualPaths, {this.removeError});

  final List<String> _manualPaths;
  final Exception? removeError;
  Completer<void> removeCompleter = Completer<void>();

  /// Per-path gates so tests can finish one removal while another is pending.
  final Map<String, Completer<void>> _pathCompleters = {};

  Completer<void> completerFor(String path) =>
      _pathCompleters.putIfAbsent(path, Completer<void>.new);

  @override
  Future<DiscoveryPreferencesResult> load() async {
    return DiscoveryPreferencesResult(
      preferences: DiscoveryPreferences(manualFilePaths: _manualPaths.toList()),
    );
  }

  @override
  Future<void> addManualPath(String path) async {}

  @override
  Future<void> removeManualPath(String path) async {
    await (_pathCompleters[path]?.future ?? removeCompleter.future);
    if (removeError != null) throw removeError!;
    _manualPaths.remove(path);
  }

  @override
  Future<void> addProjectRoot(String path) async {}

  @override
  Future<void> removeProjectRoot(String path) async {}

  @override
  Future<void> setProjectRootAlias(String rootPath, String? alias) =>
      throw UnsupportedError('setProjectRootAlias is not supported here');

  @override
  Future<void> enableTomlStructuredSave() async {}

  @override
  Future<void> disableTomlStructuredSave() async {}
}
