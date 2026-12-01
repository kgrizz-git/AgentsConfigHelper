import 'package:agents_config_helper/models/discovered_config.dart';
import 'package:agents_config_helper/models/discovery_result.dart';
import 'package:agents_config_helper/models/tool_config.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:agents_config_helper/reports/config_overview_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('overview permissions classification', () {
    test('classifies present and absent dedicated permission targets', () {
      const homePath = 'ach-permission-home';
      const tool = ToolDescriptor(
        id: ToolId.kiro,
        displayName: 'Policy Tool',
        targets: [
          ConfigTarget(
            relativePath: 'policy/permissions.yaml',
            format: ConfigFormat.yaml,
            scope: ConfigLocationScope.user,
            kind: ConfigSourceKind.structuredConfig,
            isPermissions: true,
          ),
          ConfigTarget(
            relativePath: 'policy/settings.yaml',
            format: ConfigFormat.yaml,
            scope: ConfigLocationScope.user,
            kind: ConfigSourceKind.structuredConfig,
          ),
        ],
      );
      final permissionPath = p.normalize(
        p.join(homePath, 'policy/permissions.yaml'),
      );
      final discovery = DiscoveryResult(
        items: [
          DiscoveredConfig(
            id: 'structuredConfig:$permissionPath',
            filePath: permissionPath,
            descriptor: tool,
            scope: ConfigLocationScope.user,
            kind: ConfigSourceKind.structuredConfig,
            format: ConfigFormat.yaml,
            sourceLabel: tool.displayName,
            fromCatalog: true,
            isPermissions: true,
          ),
        ],
      );

      final model = buildOverviewModel(
        discovery,
        const [tool],
        platform: ConfigPlatform.macOS,
        homePath: homePath,
        projectRoots: const [],
      );
      final byPath = {for (final entry in model) entry.filePath: entry};

      final permission = byPath[permissionPath]!;
      expect(permission.kind, OverviewKind.permissions);
      expect(permission.isPresent, isTrue);

      final settingsPath = p.normalize(
        p.join(homePath, 'policy/settings.yaml'),
      );
      final settings = byPath[settingsPath]!;
      expect(settings.kind, OverviewKind.config);
      expect(settings.isExpectedMissing, isTrue);
    });

    test('unmatched manual permissions.json remains config', () {
      const homePath = 'ach-permission-home';
      final manualPath = p.normalize(
        p.join(homePath, 'manual/permissions.json'),
      );
      final entry = DiscoveredConfig(
        id: 'structuredConfig:$manualPath',
        filePath: manualPath,
        descriptor: null,
        scope: ConfigLocationScope.manual,
        kind: ConfigSourceKind.structuredConfig,
        format: ConfigFormat.json,
        sourceLabel: 'Unknown configuration',
        fromManual: true,
      );

      final model = buildOverviewModel(
        DiscoveryResult(items: [entry]),
        const [],
        platform: ConfigPlatform.macOS,
        homePath: homePath,
        projectRoots: const [],
      );

      expect(model.single.kind, OverviewKind.config);
    });
  });
}
