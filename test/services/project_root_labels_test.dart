import 'package:agents_config_helper/models/discovered_config.dart';
import 'package:agents_config_helper/models/tool_config.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:agents_config_helper/services/project_root_labels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

DiscoveredConfig configAt({
  required String filePath,
  ConfigLocationScope scope = ConfigLocationScope.project,
  String sourceLabel = 'Cursor Agent',
  bool fromManual = false,
  bool isPermissions = false,
}) {
  return DiscoveredConfig.fromPath(
    filePath: filePath,
    scope: scope,
    kind: ConfigSourceKind.structuredConfig,
    format: ConfigFormat.jsonc,
    sourceLabel: sourceLabel,
    fromCatalog: true,
    fromManual: fromManual,
    isPermissions: isPermissions,
  );
}

void main() {
  group('mostSpecificProjectRootFor', () {
    test('returns the single containing root', () {
      expect(
        mostSpecificProjectRootFor(
          absolutePath: '/tmp/workspace-a/config.json',
          projectRoots: ['/tmp/workspace-a'],
        ),
        p.normalize('/tmp/workspace-a'),
      );
    });

    test('returns the most specific nested root, outer first', () {
      expect(
        mostSpecificProjectRootFor(
          absolutePath: '/tmp/root/inner/config.json',
          projectRoots: ['/tmp/root', '/tmp/root/inner'],
        ),
        p.normalize('/tmp/root/inner'),
      );
    });

    test('does not match sibling roots by naive prefix', () {
      expect(
        mostSpecificProjectRootFor(
          absolutePath: '/tmp/root2/config.json',
          projectRoots: ['/tmp/root', '/tmp/root2'],
        ),
        p.normalize('/tmp/root2'),
      );

      expect(
        mostSpecificProjectRootFor(
          absolutePath: '/tmp/root2/config.json',
          projectRoots: ['/tmp/root'],
        ),
        isNull,
      );
    });

    test('returns null for empty or non-containing roots', () {
      expect(
        mostSpecificProjectRootFor(
          absolutePath: '/tmp/workspace-a/config.json',
          projectRoots: const [],
        ),
        isNull,
      );
      expect(
        mostSpecificProjectRootFor(
          absolutePath: '/tmp/workspace-a/config.json',
          projectRoots: ['/tmp/other-root'],
        ),
        isNull,
      );
    });
  });

  group('sidebarLabelFor', () {
    test('returns a separate root and title label', () {
      final label = sidebarLabelFor(
        item: configAt(filePath: '/tmp/workspace-a/config.json'),
        projectRoots: ['/tmp/workspace-a'],
      );

      expect(label.rootLabel, 'workspace-a');
      expect(label.title, 'Cursor Agent');
    });

    test('disambiguates duplicate final segments with parent context', () {
      final roots = ['/x/alpha/src/app', '/y/beta/src/app'];
      final label = sidebarLabelFor(
        item: configAt(filePath: '/x/alpha/src/app/config.json'),
        projectRoots: roots,
      );

      final siblingLabel = sidebarLabelFor(
        item: configAt(filePath: '/y/beta/src/app/config.json'),
        projectRoots: roots,
      );

      expect(label.rootLabel, 'alpha/src/app');
      expect(siblingLabel.rootLabel, 'beta/src/app');
      expect(label.rootLabel, isNot(siblingLabel.rootLabel));
      expect(label.title, 'Cursor Agent');
    });

    test(
      'falls back to the normalized root when it has no display segment',
      () {
        final label = sidebarLabelFor(
          item: configAt(filePath: '/config.json'),
          projectRoots: ['/'],
        );

        expect(label.rootLabel, p.normalize('/'));
        expect(label.title, 'Cursor Agent');
      },
    );

    test('returns only the title for non-project scopes', () {
      for (final scope in [
        ConfigLocationScope.user,
        ConfigLocationScope.manual,
      ]) {
        final label = sidebarLabelFor(
          item: configAt(
            filePath: '/tmp/workspace-a/config.json',
            scope: scope,
          ),
          projectRoots: ['/tmp/workspace-a'],
        );

        expect(label.rootLabel, isNull);
        expect(label.title, 'Cursor Agent');
      }
    });

    test('returns only the title when no root contains the item', () {
      final label = sidebarLabelFor(
        item: configAt(filePath: '/tmp/manual/config.json'),
        projectRoots: ['/tmp/workspace-a'],
      );

      expect(label.rootLabel, isNull);
      expect(label.title, 'Cursor Agent');
    });

    test('project-scope manual matches still receive a root label', () {
      final label = sidebarLabelFor(
        item: configAt(
          filePath: '/tmp/workspace-a/config.json',
          fromManual: true,
        ),
        projectRoots: ['/tmp/workspace-a'],
      );

      expect(label.rootLabel, 'workspace-a');
      expect(label.title, 'Cursor Agent');
    });

    test('permissions classification does not change the display label', () {
      final label = sidebarLabelFor(
        item: configAt(
          filePath: '/tmp/workspace-a/config.json',
          isPermissions: true,
        ),
        projectRoots: ['/tmp/workspace-a'],
      );

      expect(label.rootLabel, 'workspace-a');
      expect(label.title, 'Cursor Agent');
    });

    test('does not mutate roots and remains idempotent', () {
      final roots = ['/tmp/./workspace-a/', '/tmp/workspace-a'];
      final item = configAt(filePath: '/tmp/workspace-a/config.json');

      final first = sidebarLabelFor(item: item, projectRoots: roots);
      final second = sidebarLabelFor(item: item, projectRoots: roots);

      expect(roots, ['/tmp/./workspace-a/', '/tmp/workspace-a']);
      expect(first, second);
      expect(first.rootLabel, 'workspace-a');
    });
  });
}
