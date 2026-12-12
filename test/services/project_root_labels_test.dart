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

    group('effectiveRootLabels', () {
      test('returns derived labels when no aliases are set', () {
        final roots = ['/x/alpha/src/app', '/y/beta/src/app'];

        expect(effectiveRootLabels(projectRoots: roots), {
          p.normalize('/x/alpha/src/app'): 'alpha/src/app',
          p.normalize('/y/beta/src/app'): 'beta/src/app',
        });
      });

      test('an alias replaces the derived label for its root only', () {
        final roots = ['/x/alpha/src/app', '/y/beta/src/app'];

        final labels = effectiveRootLabels(
          projectRoots: roots,
          projectRootAliases: {p.normalize('/x/alpha/src/app'): 'acme'},
        );

        expect(labels[p.normalize('/x/alpha/src/app')], 'acme');
        expect(labels[p.normalize('/y/beta/src/app')], 'beta/src/app');
      });

      test('is unique and in input order for a three-way collision', () {
        // Aliases q, q, x over roots whose derived labels are x, y, z: demoting
        // the two q roots yields x, y, x, so a single pass is not enough.
        final roots = ['/a/x', '/b/y', '/c/z'];
        final labels = effectiveRootLabels(
          projectRoots: roots,
          projectRootAliases: {
            p.normalize('/a/x'): 'q',
            p.normalize('/b/y'): 'q',
            p.normalize('/c/z'): 'x',
          },
        );

        expect(labels.values.toSet().length, labels.length);
        expect(labels.values.toList(), ['x', 'y', 'z']);
      });

      test('a collision does not demote unrelated aliases', () {
        // Only the two colliding aliases may be demoted; an alias for an
        // unrelated root must survive, which rules out "demote everything".
        final roots = ['/a/x', '/b/y', '/c/z', '/d/other'];
        final labels = effectiveRootLabels(
          projectRoots: roots,
          projectRootAliases: {
            p.normalize('/a/x'): 'q',
            p.normalize('/b/y'): 'q',
            p.normalize('/d/other'): 'kept',
          },
        );

        expect(labels[p.normalize('/d/other')], 'kept');
        expect(labels[p.normalize('/a/x')], 'x');
        expect(labels[p.normalize('/b/y')], 'y');
        expect(labels.values.toSet().length, labels.length);
      });

      test(
        'an alias colliding with a demoted derived label is dropped too',
        () {
          // Two roots share 'shared', so both demote; the first one's derived
          // label is 'alpha', which then collides with the third root's alias.
          // The cascade must demote that alias as well.
          final roots = ['/a/alpha', '/b/beta', '/c/gamma'];
          final labels = effectiveRootLabels(
            projectRoots: roots,
            projectRootAliases: {
              p.normalize('/a/alpha'): 'shared',
              p.normalize('/b/beta'): 'shared',
              p.normalize('/c/gamma'): 'alpha',
            },
          );

          expect(labels.values.toSet().length, labels.length);
          expect(labels[p.normalize('/c/gamma')], 'gamma');
        },
      );

      test('an alias equal to another root derived label collides', () {
        final roots = ['/a/alpha', '/b/beta'];
        final labels = effectiveRootLabels(
          projectRoots: roots,
          projectRootAliases: {p.normalize('/a/alpha'): 'beta'},
        );

        expect(labels.values.toSet().length, labels.length);
        expect(labels[p.normalize('/a/alpha')], 'alpha');
        expect(labels[p.normalize('/b/beta')], 'beta');
      });

      test('an alias equal to its own derived label is harmless', () {
        final roots = ['/a/alpha', '/b/beta'];
        final labels = effectiveRootLabels(
          projectRoots: roots,
          projectRootAliases: {p.normalize('/a/alpha'): 'alpha'},
        );

        expect(labels, {
          p.normalize('/a/alpha'): 'alpha',
          p.normalize('/b/beta'): 'beta',
        });
      });

      test('adding a root can introduce a collision that resolves', () {
        final oneRoot = effectiveRootLabels(
          projectRoots: ['/a/alpha'],
          projectRootAliases: {p.normalize('/a/alpha'): 'shared'},
        );
        expect(oneRoot[p.normalize('/a/alpha')], 'shared');

        final twoRoots = effectiveRootLabels(
          projectRoots: ['/a/alpha', '/b/shared'],
          projectRootAliases: {p.normalize('/a/alpha'): 'shared'},
        );
        expect(twoRoots.values.toSet().length, twoRoots.length);
        expect(twoRoots[p.normalize('/a/alpha')], 'alpha');
        expect(twoRoots[p.normalize('/b/shared')], 'shared');
      });

      test('case-differing aliases are both kept', () {
        final roots = ['/a/alpha', '/b/beta'];
        final labels = effectiveRootLabels(
          projectRoots: roots,
          projectRootAliases: {
            p.normalize('/a/alpha'): 'App',
            p.normalize('/b/beta'): 'app',
          },
        );

        expect(labels[p.normalize('/a/alpha')], 'App');
        expect(labels[p.normalize('/b/beta')], 'app');
      });

      test('aliases keyed by an unnormalized root are ignored', () {
        final labels = effectiveRootLabels(
          projectRoots: ['/a/alpha'],
          projectRootAliases: {'/a/./alpha': 'acme'},
        );

        expect(labels[p.normalize('/a/alpha')], 'alpha');
      });

      test('an empty alias map matches the derived labels exactly', () {
        final roots = ['/x/alpha/src/app', '/y/beta/src/app', '/z/gamma'];

        expect(
          effectiveRootLabels(projectRoots: roots),
          derivedRootLabels(roots),
        );
      });

      test('derivedRootLabels reproduces the previous single-root output', () {
        final roots = ['/tmp/root', '/tmp/root/inner', '/other'];

        expect(derivedRootLabels(roots), {
          p.normalize('/tmp/root'): 'root',
          p.normalize('/tmp/root/inner'): 'inner',
          p.normalize('/other'): 'other',
        });

        // Roots that share their only segment escalate to the parent segment.
        expect(derivedRootLabels(['/a/shared', '/b/shared']), {
          p.normalize('/a/shared'): 'a/shared',
          p.normalize('/b/shared'): 'b/shared',
        });

        // A bare root has no segments and keeps its normalized form.
        expect(derivedRootLabels(['/']), {p.normalize('/'): p.normalize('/')});
      });
    });

    group('sidebarLabelFor aliases', () {
      DiscoveredConfig projectConfig(String path) => DiscoveredConfig.fromPath(
        filePath: path,
        scope: ConfigLocationScope.project,
        kind: ConfigSourceKind.structuredConfig,
        format: ConfigFormat.jsonc,
        sourceLabel: 'Cursor Agent',
        fromCatalog: true,
      );

      test('renders the alias as the root label', () {
        final label = sidebarLabelFor(
          item: projectConfig('/a/alpha/config.json'),
          projectRoots: ['/a/alpha'],
          projectRootAliases: {p.normalize('/a/alpha'): 'acme'},
        );

        expect(label.rootLabel, 'acme');
        expect(label.title, 'Cursor Agent');
      });

      test('falls back to the derived label when the alias is absent', () {
        final label = sidebarLabelFor(
          item: projectConfig('/a/alpha/config.json'),
          projectRoots: ['/a/alpha'],
        );

        expect(label.rootLabel, 'alpha');
      });

      test('user and manual scopes still get no prefix', () {
        for (final scope in [
          ConfigLocationScope.user,
          ConfigLocationScope.manual,
        ]) {
          final label = sidebarLabelFor(
            item: DiscoveredConfig.fromPath(
              filePath: '/a/alpha/config.json',
              scope: scope,
              kind: ConfigSourceKind.structuredConfig,
              format: ConfigFormat.jsonc,
              sourceLabel: 'Cursor Agent',
              fromCatalog: true,
            ),
            projectRoots: ['/a/alpha'],
            projectRootAliases: {p.normalize('/a/alpha'): 'acme'},
          );

          expect(label.rootLabel, isNull);
        }
      });

      test('nested roots each use their own alias', () {
        final roots = ['/a/outer', '/a/outer/inner'];
        final label = sidebarLabelFor(
          item: projectConfig('/a/outer/inner/config.json'),
          projectRoots: roots,
          projectRootAliases: {
            p.normalize('/a/outer'): 'outer-alias',
            p.normalize('/a/outer/inner'): 'inner-alias',
          },
        );

        expect(label.rootLabel, 'inner-alias');
      });
    });
  });
}
