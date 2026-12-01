import 'dart:io';

import 'package:agents_config_helper/models/discovery_request.dart';
import 'package:agents_config_helper/models/tool_config.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:agents_config_helper/services/discovery_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('DiscoveryService permissions classification', () {
    late Directory root;
    late Directory home;
    late Directory project;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('discovery_permissions_');
      home = await Directory(p.join(root.path, 'home')).create();
      project = await Directory(p.join(root.path, 'project')).create();
    });

    tearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });

    Future<File> createFile(String path) async {
      final file = File(path);
      await file.create(recursive: true);
      return file;
    }

    test('exact catalog permission targets carry the flag', () async {
      final cursorUser = await createFile(
        p.join(home.path, '.cursor', 'permissions.json'),
      );
      final cursorProject = await createFile(
        p.join(project.path, '.cursor', 'permissions.json'),
      );
      final kiro = await createFile(
        p.join(home.path, '.kiro', 'settings', 'permissions.yaml'),
      );

      final result = await const DiscoveryService().discoverConfigs(
        DiscoveryRequest(
          normalizedHomePath: home.path,
          normalizedProjectRoots: [project.path],
          enableClineRulesFallback: false,
        ),
      );

      final byPath = {for (final item in result.items) item.filePath: item};
      expect(byPath[cursorUser.path]?.isPermissions, isTrue);
      expect(byPath[cursorProject.path]?.isPermissions, isTrue);
      expect(byPath[kiro.path]?.isPermissions, isTrue);
    });

    test('manual catalog duplicates preserve permission evidence', () async {
      final cursorUser = await createFile(
        p.join(home.path, '.cursor', 'permissions.json'),
      );

      final result = await const DiscoveryService().discoverConfigs(
        DiscoveryRequest(
          normalizedHomePath: home.path,
          manualPaths: [cursorUser.path],
          enableClineRulesFallback: false,
        ),
      );

      expect(result.items, hasLength(1));
      expect(result.items.single.fromCatalog, isTrue);
      expect(result.items.single.fromManual, isTrue);
      expect(result.items.single.isPermissions, isTrue);
    });

    test('unmatched manual permissions.json is not classified', () async {
      final manual = await createFile(
        p.join(home.path, 'manual', 'permissions.json'),
      );

      final result = await const DiscoveryService().discoverConfigs(
        DiscoveryRequest(
          normalizedHomePath: home.path,
          manualPaths: [manual.path],
          enableClineRulesFallback: false,
        ),
      );

      expect(result.items, hasLength(1));
      expect(result.items.single.descriptor, isNull);
      expect(result.items.single.isPermissions, isFalse);
    });

    test('dedupe upgrades permission evidence', () async {
      await createFile(p.join(home.path, '.cursor', 'permissions.json'));
      const base = ToolDescriptor(
        id: ToolId.cursor,
        displayName: 'Synthetic Cursor',
        targets: [
          ConfigTarget(
            relativePath: '.cursor/permissions.json',
            format: ConfigFormat.jsonc,
            scope: ConfigLocationScope.user,
            kind: ConfigSourceKind.structuredConfig,
          ),
        ],
      );
      const marked = ToolDescriptor(
        id: ToolId.cursor,
        displayName: 'Synthetic Cursor Permissions',
        targets: [
          ConfigTarget(
            relativePath: '.cursor/permissions.json',
            format: ConfigFormat.jsonc,
            scope: ConfigLocationScope.user,
            kind: ConfigSourceKind.structuredConfig,
            isPermissions: true,
          ),
        ],
      );

      final result =
          await const DiscoveryService(
            catalog: [base, marked],
          ).discoverConfigs(
            DiscoveryRequest(
              normalizedHomePath: home.path,
              enableClineRulesFallback: false,
            ),
          );

      expect(result.items, hasLength(1));
      expect(result.items.single.isPermissions, isTrue);
    });

    test('manual matching uses the injected catalog', () async {
      final manual = await createFile(
        p.join(project.path, 'permissions', 'manual.json'),
      );
      const descriptor = ToolDescriptor(
        id: ToolId.cursor,
        displayName: 'Synthetic Cursor',
        targets: [
          ConfigTarget(
            relativePath: 'permissions/*.json',
            format: ConfigFormat.json,
            scope: ConfigLocationScope.project,
            kind: ConfigSourceKind.structuredConfig,
            isPermissions: true,
          ),
        ],
      );

      final result =
          await const DiscoveryService(
            catalog: [descriptor],
            enableGlobTargets: false,
          ).discoverConfigs(
            DiscoveryRequest(
              normalizedProjectRoots: [project.path],
              manualPaths: [manual.path],
              enableClineRulesFallback: false,
            ),
          );

      expect(result.items, hasLength(1));
      expect(result.items.single.fromManual, isTrue);
      expect(result.items.single.descriptor?.id, ToolId.cursor);
      expect(result.items.single.isPermissions, isTrue);
    });

    test(
      'glob discovery carries classification from a synthetic catalog',
      () async {
        final permission = await createFile(
          p.join(project.path, 'permissions', 'allow.json'),
        );
        final rules = await createFile(
          p.join(project.path, 'rules', 'notes.md'),
        );
        const descriptor = ToolDescriptor(
          id: ToolId.cursor,
          displayName: 'Synthetic Cursor',
          targets: [
            ConfigTarget(
              relativePath: 'permissions/*.json',
              format: ConfigFormat.json,
              scope: ConfigLocationScope.project,
              kind: ConfigSourceKind.structuredConfig,
              isPermissions: true,
            ),
            ConfigTarget(
              relativePath: 'rules/*.md',
              format: ConfigFormat.markdown,
              scope: ConfigLocationScope.project,
              kind: ConfigSourceKind.instructionDocument,
            ),
          ],
        );

        final result =
            await const DiscoveryService(
              catalog: [descriptor],
            ).discoverConfigs(
              DiscoveryRequest(
                normalizedProjectRoots: [project.path],
                enableClineRulesFallback: false,
              ),
            );

        final byPath = {for (final item in result.items) item.filePath: item};
        expect(byPath[permission.path]?.isPermissions, isTrue);
        expect(byPath[rules.path]?.isPermissions, isFalse);
      },
    );
  });
}
