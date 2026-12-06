import 'dart:io';

import 'package:agents_config_helper/catalog/registry_path_matching.dart';
import 'package:agents_config_helper/catalog/tool_descriptor_registry.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('case-sensitivity override', () {
    const projectRoot = '/root';
    String expectedGlob(String relative) =>
        p.normalize(p.join(projectRoot, relative));
    String actual(String relative) =>
        p.normalize(p.join(projectRoot, relative));

    test('glob matching is case-insensitive when the override says so', () {
      final pattern = expectedGlob('.cursor/rules/*.mdc');

      // Explicit false rather than the null default: null resolves to
      // Platform.isWindows, which would fold on Windows and defeat the point
      // of a test asserting the case-sensitive arm on any runner.
      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          actual('.CURSOR/rules/Note.MDC'),
          caseInsensitive: false,
        ),
        isFalse,
      );
      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          actual('.CURSOR/rules/Note.MDC'),
          caseInsensitive: true,
        ),
        isTrue,
      );
    });

    test('glob matching stays case-sensitive when the override says so', () {
      final pattern = expectedGlob('.cursor/rules/*.mdc');

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          actual('.CURSOR/rules/note.mdc'),
          caseInsensitive: false,
        ),
        isFalse,
      );
      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          actual('.cursor/rules/note.mdc'),
          caseInsensitive: false,
        ),
        isTrue,
      );
    });

    test('exact matching honors the override without losing coercion', () {
      final expected = p.normalize(
        p.join(projectRoot, '.cursor/settings.json'),
      );

      expect(
        ToolDescriptorRegistry.isMatch(
          expected,
          p.normalize(p.join(projectRoot, '.CURSOR/SETTINGS.json')),
          caseInsensitive: true,
        ),
        isTrue,
      );
      expect(
        ToolDescriptorRegistry.isMatch(
          expected,
          p.normalize(p.join(projectRoot, '.CURSOR/SETTINGS.json')),
          caseInsensitive: false,
        ),
        isFalse,
      );
    });

    test('strict matching stays strict on a case-insensitive host', () {
      final expected = p.normalize(
        p.join(projectRoot, '.cursor/settings.json'),
      );

      // `p.equals` follows the host platform, so on Windows it would fold this
      // pair and the strict override would be silently ignored. The exact arm
      // must compare case-sensitively whenever the override says so.
      expect(
        ToolDescriptorRegistry.isMatch(
          expected,
          p.normalize(p.join(projectRoot, '.CURSOR/SETTINGS.json')),
          caseInsensitive: false,
        ),
        isFalse,
      );
      expect(
        ToolDescriptorRegistry.isMatch(
          expected,
          p.normalize(p.join(projectRoot, '.cursor/settings.json')),
          caseInsensitive: false,
        ),
        isTrue,
      );
    });

    test('exact matching still coerces relative to absolute', () {
      final expected = p.normalize(
        p.join(projectRoot, '.cursor/settings.json'),
      );
      // A relative operand resolves against the current directory, which in a
      // checkout is a mixed-case path; the comparison must coerce before
      // folding case so the relative form still reaches the absolute target.
      final relative = p.join(
        p.relative(p.join(projectRoot, '.CURSOR'), from: p.current),
        'SETTINGS.json',
      );
      assert(
        p.isRelative(relative),
        'The fixture must stay relative so the coercion path is exercised.',
      );

      expect(
        ToolDescriptorRegistry.isMatch(
          expected,
          relative,
          caseInsensitive: true,
        ),
        isTrue,
      );
      expect(
        ToolDescriptorRegistry.isMatch(
          expected,
          relative,
          caseInsensitive: false,
        ),
        isFalse,
      );
    });

    test('recursive globs honor the override across separators', () {
      final pattern = expectedGlob('.devin/rules/**/*.md');

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          actual('.DEVIN/rules/nested/deep/note.MD'),
          caseInsensitive: true,
        ),
        isTrue,
      );
      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          actual('.DEVIN/rules/nested/deep/note.MD'),
          caseInsensitive: false,
        ),
        isFalse,
      );
    });

    test('the null default folds case only on Windows', () {
      final pattern = expectedGlob('.cursor/rules/*.mdc');
      final path = actual('.CURSOR/rules/Note.MDC');

      // Asserts the behavior a reader cares about rather than comparing the
      // helper against an explicit copy of the same default, which the null
      // resolution makes identical by construction.
      expect(ToolDescriptorRegistry.isMatch(pattern, path), Platform.isWindows);
    });

    test('matchPath forwards the override to user targets', () {
      const homePath = 'home_test';

      final folded = ToolDescriptorRegistry.matchPath(
        p.normalize(p.join(homePath, '.CURSOR/permissions.json')),
        normalizedHomePath: homePath,
        caseInsensitive: true,
      );
      expect(folded.descriptor?.id, ToolId.cursor);
      expect(folded.scope, ConfigLocationScope.user);

      // Without the override the folded path is unknown, so it falls through
      // to a manual file rather than silently matching a different target.
      final strict = ToolDescriptorRegistry.matchPath(
        p.normalize(p.join(homePath, '.CURSOR/permissions.json')),
        normalizedHomePath: homePath,
        caseInsensitive: false,
      );
      expect(strict.descriptor, isNull);
      expect(strict.scope, ConfigLocationScope.manual);
    });

    test('resolveGlobDirectory locates a case-mismatched directory', () async {
      final root = await Directory.systemTemp.createTemp('globdir_case_');
      addTearDown(() => root.delete(recursive: true));

      // The on-disk directory differs in case from the pattern's fixed
      // component. Reaching it is only observable on a case-sensitive
      // filesystem: a case-insensitive one answers the fast-path existence
      // probe directly, so this test discriminates on Linux CI rather than
      // on a macOS checkout.
      final onDisk = Directory(
        p.join(root.path, 'WorkSpace', '.cursor', 'rules'),
      );
      await onDisk.create(recursive: true);
      File(p.join(onDisk.path, 'rule.mdc')).writeAsStringSync('x');

      final patternDir = p.normalize(
        p.join(root.path, 'workspace', '.cursor', 'rules'),
      );

      final resolved = await resolveGlobDirectory(patternDir, ignoreCase: true);

      expect(resolved, isNotNull);
      expect(File(p.join(resolved!, 'rule.mdc')).existsSync(), isTrue);
    });

    test(
      'resolveGlobDirectory still fails on a genuinely absent path',
      () async {
        final root = await Directory.systemTemp.createTemp('globdir_case_');
        addTearDown(() => root.delete(recursive: true));

        final resolved = await resolveGlobDirectory(
          p.normalize(p.join(root.path, 'no-such-branch', 'deeper')),
          ignoreCase: true,
        );

        expect(resolved, isNull);
      },
    );
  });
}
