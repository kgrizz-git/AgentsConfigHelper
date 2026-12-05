import 'dart:io';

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
  });
}
