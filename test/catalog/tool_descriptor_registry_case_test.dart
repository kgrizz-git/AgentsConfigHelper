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

    test('foldAsciiCase folds only ASCII letters', () {
      // The direct proof of the Unicode hazard: a full Unicode toLowerCase
      // maps the Kelvin sign to an ASCII k, which would make a manual
      // `.Kiro`-with-Kelvin path collide with the catalog's `.kiro` target.
      // ASCII-only folding leaves it untouched.
      expect(
        foldAsciiCase(
          '.\u212a'
          'iro',
        ),
        '.\u212a'
        'iro',
      );
      expect(foldAsciiCase('.KIRO'), '.kiro');
      expect(foldAsciiCase('aBcXyZ'), 'abcxyz');
      // Surrogate pairs and non-ASCII pass through unchanged.
      expect(foldAsciiCase('\u{1f600}'), '\u{1f600}');
      expect(foldAsciiCase('\u00df'), '\u00df');
      expect(foldAsciiCase('\u0131'), '\u0131');
    });

    test('folding is ASCII-only so Unicode lookalikes stay distinct', () {
      // A Kelvin sign (U+212A) lowercases to an ASCII k under a full Unicode
      // fold, which would make a manual `.Kiro` (with the Kelvin sign) match
      // the catalog's `.kiro` target. ASCII-only folding must keep it apart.
      final kelvinPath = p.normalize(
        p.join(
          projectRoot,
          '.\u212a'
          'iro/settings.json',
        ),
      );
      final catalogPath = p.normalize(
        p.join(projectRoot, '.kiro/settings.json'),
      );

      expect(
        ToolDescriptorRegistry.isMatch(
          catalogPath,
          kelvinPath,
          caseInsensitive: true,
        ),
        isFalse,
      );
      // Sanity: the ASCII pair still folds.
      expect(
        ToolDescriptorRegistry.isMatch(
          p.normalize(p.join(projectRoot, '.KIRO/settings.json')),
          catalogPath,
          caseInsensitive: true,
        ),
        isTrue,
      );
    });

    test('the glob arm agrees with the exact arm on Unicode lookalikes', () {
      // The glob arm must use the same ASCII-only fold as the exact arm. Dart's
      // case-insensitive regex folds non-ASCII unpredictably, so delegating to
      // `caseSensitive: false` would let the two arms disagree on one path.
      final catalogPath = p.normalize(
        p.join(projectRoot, '.kiro/settings.json'),
      );
      final kelvinPath = p.normalize(
        p.join(
          projectRoot,
          '.\u212a'
          'iro/settings.json',
        ),
      );

      // The exact arm keeps the Kelvin lookalike distinct.
      expect(
        ToolDescriptorRegistry.isMatch(
          catalogPath,
          kelvinPath,
          caseInsensitive: true,
        ),
        isFalse,
      );

      // The glob pattern must actually contain a wildcard, or `isMatch` routes
      // to the exact arm and this stops testing glob matching at all.
      final globPattern = expectedGlob('.kiro/*.json');
      expect(globPattern.contains('*'), isTrue);

      // Unicode rejection through the glob arm.
      expect(
        ToolDescriptorRegistry.isMatch(
          globPattern,
          kelvinPath,
          caseInsensitive: true,
        ),
        isFalse,
      );
      // ASCII acceptance through the same glob arm.
      expect(
        ToolDescriptorRegistry.isMatch(
          globPattern,
          actual('.KIRO/settings.json'),
          caseInsensitive: true,
        ),
        isTrue,
      );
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

      final resolution = await resolveGlobDirectory(
        patternDir,
        ignoreCase: true,
      );

      expect(resolution.directory, isNotNull);
      expect(
        File(p.join(resolution.directory!, 'rule.mdc')).existsSync(),
        isTrue,
      );
      expect(resolution.budgetExhausted, isFalse);
    });

    test(
      'resolveGlobDirectory never selects a same-named regular file',
      () async {
        final root = await Directory.systemTemp.createTemp('globdir_case_');
        addTearDown(() => root.delete(recursive: true));

        final dir = Directory(p.join(root.path, 'Rules'));
        await dir.create(recursive: true);
        File(p.join(dir.path, 'rule.mdc')).writeAsStringSync('x');

        var shadowingFileCreated = true;
        try {
          // A regular file whose folded name collides with the pattern's
          // segment must not shadow the directory. A case-insensitive
          // filesystem cannot hold both spellings, so on macOS this create
          // throws and the shadow scenario simply cannot exist.
          File(p.join(root.path, 'rules')).writeAsStringSync('not a directory');
        } on FileSystemException {
          shadowingFileCreated = false;
        }

        final resolution = await resolveGlobDirectory(
          p.normalize(p.join(root.path, 'rules')),
          ignoreCase: true,
        );

        expect(resolution.directory, isNotNull);
        expect(Directory(resolution.directory!).existsSync(), isTrue);
        expect(
          File(p.join(resolution.directory!, 'rule.mdc')).existsSync(),
          isTrue,
        );
        if (shadowingFileCreated) {
          // The file exists on a case-sensitive filesystem and must not have
          // been selected in place of the directory.
          expect(File(p.join(root.path, 'rules')).existsSync(), isTrue);
        }
      },
    );

    test('resolveGlobDirectory honors its enumeration budget', () async {
      final root = await Directory.systemTemp.createTemp('globdir_case_');
      addTearDown(() => root.delete(recursive: true));

      // The pattern's segment must be absent in every case, so the walk has
      // to enumerate the parent looking for it. A case-insensitive
      // filesystem would answer a case-variant name from the fast path, so
      // the segment is genuinely absent rather than a case variant.
      final parent = Directory(p.join(root.path, 'existing-parent'));
      await parent.create(recursive: true);
      for (var i = 0; i < 8; i++) {
        Directory(p.join(parent.path, 'z-fill-$i')).createSync();
      }

      final resolution = await resolveGlobDirectory(
        p.normalize(p.join(parent.path, 'z-fill-last')),
        ignoreCase: true,
        maxEntries: 3,
      );

      // Exhaustion is observable here on every filesystem: no `z-fill-last`
      // exists, so the walk enumerates all eight entries and must stop at
      // three rather than running unbounded.
      expect(resolution.entriesVisited, 3);
      expect(resolution.budgetExhausted, isTrue);
      expect(resolution.directory, isNull);
    });

    test(
      'resolveGlobDirectory still fails on a genuinely absent path',
      () async {
        final root = await Directory.systemTemp.createTemp('globdir_case_');
        addTearDown(() => root.delete(recursive: true));

        final resolution = await resolveGlobDirectory(
          p.normalize(p.join(root.path, 'no-such-branch', 'deeper')),
          ignoreCase: true,
        );

        expect(resolution.directory, isNull);
        expect(resolution.budgetExhausted, isFalse);
      },
    );
  });
}
