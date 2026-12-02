import 'package:agents_config_helper/models/discovered_config.dart';
import 'package:agents_config_helper/models/tool_config.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('DiscoveredConfig', () {
    DiscoveredConfig buildConfig({String filePath = '/some/path/config.json'}) {
      return DiscoveredConfig(
        id: 'test-id',
        filePath: filePath,
        descriptor: null,
        scope: ConfigLocationScope.manual,
        kind: ConfigSourceKind.structuredConfig,
        format: ConfigFormat.json,
        sourceLabel: 'Unknown configuration',
      );
    }

    test('supports value comparisons', () {
      final config1 = buildConfig();
      final config2 = buildConfig();

      // Non-const instances so equality is exercised through props rather
      // than identical-instance shortcuts.
      expect(identical(config1, config2), isFalse);
      expect(config1, equals(config2));
    });

    test('inequality reflects a different file path', () {
      final config1 = buildConfig();
      final config3 = buildConfig(filePath: '/some/other/config.json');

      expect(config1, isNot(equals(config3)));
    });

    test('fromPath derives id and normalizes the file path', () {
      final config = DiscoveredConfig.fromPath(
        filePath: '/some/path/../config.json/',
        scope: ConfigLocationScope.project,
        kind: ConfigSourceKind.structuredConfig,
        format: ConfigFormat.json,
        sourceLabel: 'Claude Code',
      );

      final normalized = p.normalize('/some/path/../config.json/');
      expect(
        config.id,
        '${ConfigSourceKind.structuredConfig.name}:$normalized',
      );
      expect(config.filePath, normalized);
      expect(config.filePath, isNot(contains('..')));
      expect(config.scope, ConfigLocationScope.project);
      expect(config.isPermissions, isFalse);
    });

    test('fromPath accepts and preserves a permissions classification', () {
      final config = DiscoveredConfig.fromPath(
        filePath: '/some/path/.cursor/permissions.json',
        scope: ConfigLocationScope.user,
        kind: ConfigSourceKind.structuredConfig,
        format: ConfigFormat.jsonc,
        sourceLabel: 'Cursor Agent',
        fromCatalog: true,
        isPermissions: true,
      );

      expect(config.isPermissions, isTrue);
      expect(
        config.id,
        '${ConfigSourceKind.structuredConfig.name}:'
        '${p.normalize('/some/path/.cursor/permissions.json')}',
      );
    });

    test(
      'copyWith preserves, updates, and equality distinguishes permissions',
      () {
        final config = buildConfig();
        final permissions = config.copyWith(isPermissions: true);
        final cleared = permissions.copyWith(isPermissions: false);

        expect(config.isPermissions, isFalse);
        expect(permissions.isPermissions, isTrue);
        expect(permissions, isNot(equals(config)));
        expect(permissions.id, config.id);
        expect(cleared.isPermissions, isFalse);
        expect(cleared, equals(config));
      },
    );

    test('copyWith clears path-bound permissions on a path change', () {
      final permissions = buildConfig().copyWith(isPermissions: true);

      final moved = permissions.copyWith(
        filePath: '/some/other/config.json',
      );
      final explicitMoved = permissions.copyWith(
        filePath: '/some/other/permissions.json',
        isPermissions: true,
      );

      expect(moved.isPermissions, isFalse);
      expect(moved.id, isNot(permissions.id));
      expect(explicitMoved.isPermissions, isTrue);
      expect(explicitMoved.id, isNot(permissions.id));
    });

    test('copyWith clears path-bound permissions on a source-kind change', () {
      final permissions = buildConfig().copyWith(isPermissions: true);

      final kindChanged = permissions.copyWith(
        kind: ConfigSourceKind.instructionDocument,
      );
      final explicitKindChanged = permissions.copyWith(
        kind: ConfigSourceKind.instructionDocument,
        isPermissions: true,
      );

      expect(kindChanged.isPermissions, isFalse);
      expect(kindChanged.id, isNot(permissions.id));
      expect(explicitKindChanged.isPermissions, isTrue);
      expect(explicitKindChanged.id, isNot(permissions.id));
    });
  });
}
