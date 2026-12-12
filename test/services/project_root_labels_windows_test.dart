import 'dart:io';

import 'package:agents_config_helper/models/discovered_config.dart';
import 'package:agents_config_helper/models/tool_config.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:agents_config_helper/services/project_root_labels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

DiscoveredConfig configAt(String filePath) {
  return DiscoveredConfig.fromPath(
    filePath: filePath,
    scope: ConfigLocationScope.project,
    kind: ConfigSourceKind.structuredConfig,
    format: ConfigFormat.jsonc,
    sourceLabel: 'Cursor Agent',
    fromCatalog: true,
  );
}

void main() {
  group('sidebarLabelFor Windows roots', () {
    test('labels drive-letter roots without the drive prefix', () {
      if (!Platform.isWindows) return;

      final label = sidebarLabelFor(
        item: configAt(r'C:\work\project-a\config.json'),
        projectRoots: [r'C:\work\project-a'],
      );

      expect(label.rootLabel, 'project-a');
      expect(label.title, 'Cursor Agent');
    });

    test('labels UNC share roots without the server or share prefix', () {
      if (!Platform.isWindows) return;

      final label = sidebarLabelFor(
        item: configAt(r'\\server\share\project-a\config.json'),
        projectRoots: [r'\\server\share\project-a'],
      );

      expect(label.rootLabel, 'project-a');
      expect(label.title, 'Cursor Agent');
    });

    test(
      'falls back to the full root when the root has no display segment',
      () {
        if (!Platform.isWindows) return;

        expect(
          sidebarLabelFor(
            item: configAt(r'C:\config.json'),
            projectRoots: [r'C:\'],
          ).rootLabel,
          p.normalize(r'C:\'),
        );
        expect(
          sidebarLabelFor(
            item: configAt(r'\\server\share\config.json'),
            projectRoots: [r'\\server\share'],
          ).rootLabel,
          p.normalize(r'\\server\share'),
        );
      },
    );

    test('keeps a drive root and a share root with equal depth distinct', () {
      if (!Platform.isWindows) return;

      final roots = [r'C:\project-a', r'\\server\share\project-a'];
      final labels = [
        for (final root in roots)
          sidebarLabelFor(
            item: configAt(p.join(root, 'config.json')),
            projectRoots: roots,
          ).rootLabel,
      ];

      expect(labels, [p.normalize(roots[0]), p.normalize(roots[1])]);
      expect(labels.toSet().length, roots.length);
    });

    test('keeps a nested drive root and a share root from colliding', () {
      if (!Platform.isWindows) return;

      final roots = [r'C:\work\project-a', r'\\server\share\project-a'];
      final labels = [
        for (final root in roots)
          sidebarLabelFor(
            item: configAt(p.join(root, 'config.json')),
            projectRoots: roots,
          ).rootLabel,
      ];

      expect(labels, ['work/project-a', 'project-a']);
      expect(labels.toSet().length, roots.length);
    });

    test('keeps identical suffixes on different drives distinct', () {
      if (!Platform.isWindows) return;

      final roots = [r'C:\work\src\app', r'D:\work\src\app'];
      final labels = [
        for (final root in roots)
          sidebarLabelFor(
            item: configAt(p.join(root, 'config.json')),
            projectRoots: roots,
          ).rootLabel,
      ];

      expect(labels, [p.normalize(roots[0]), p.normalize(roots[1])]);
      expect(labels.toSet().length, roots.length);
    });

    test('keeps identical suffixes on different shares distinct', () {
      if (!Platform.isWindows) return;

      final roots = [r'\\srv1\build\src\app', r'\\srv2\build\src\app'];
      final labels = [
        for (final root in roots)
          sidebarLabelFor(
            item: configAt(p.join(root, 'config.json')),
            projectRoots: roots,
          ).rootLabel,
      ];

      expect(labels, [p.normalize(roots[0]), p.normalize(roots[1])]);
      expect(labels.toSet().length, roots.length);
    });

    test('keeps identical root basenames with different parents distinct', () {
      if (!Platform.isWindows) return;

      final roots = [r'C:\work\project-a', r'D:\client\project-a'];
      final labels = [
        for (final root in roots)
          sidebarLabelFor(
            item: configAt(p.join(root, 'config.json')),
            projectRoots: roots,
          ).rootLabel,
      ];

      expect(labels, ['work/project-a', 'client/project-a']);
      expect(labels.toSet().length, roots.length);
    });

    test(
      'derivedRootLabels falls back to full roots on identical segments',
      () {
        if (!Platform.isWindows) return;

        // Both roots reduce to the single segment 'project-a', so no escalation
        // depth separates them; the fallback must return the full normalized
        // paths rather than the shared segment label.
        final roots = [r'C:\project-a', r'\\server\share\project-a'];

        final derived = derivedRootLabels(roots);

        expect(derived[p.normalize(roots[0])], p.normalize(roots[0]));
        expect(derived[p.normalize(roots[1])], p.normalize(roots[1]));
        expect(derived.values.toSet().length, roots.length);

        // And the alias resolver must keep them unique as well.
        final effective = effectiveRootLabels(projectRoots: roots);
        expect(effective.values.toSet().length, roots.length);
      },
    );
  });
}
