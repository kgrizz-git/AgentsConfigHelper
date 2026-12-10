import 'dart:convert';
import 'dart:io';

import 'package:agents_config_helper/services/discovery_preferences_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;
  late DiscoveryPreferencesStore store;
  late File preferencesFile;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'discovery_preferences_store_test_',
    );
    store = DiscoveryPreferencesStore(
      getDirectory: () async => tempDir,
      fileName: 'test_prefs.json',
    );
    preferencesFile = File(p.join(tempDir.path, 'test_prefs.json'));
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'load() returns default empty preferences when file is missing',
    () async {
      final result = await store.load();
      expect(result.preferences.version, 1);
      expect(result.preferences.manualFilePaths, isEmpty);
      expect(result.preferences.projectRoots, isEmpty);
      expect(result.warnings, isEmpty);
    },
  );

  test('load() warns and recovers from invalid JSON', () async {
    await preferencesFile.writeAsString('this is not json');

    final result = await store.load();
    expect(result.preferences.manualFilePaths, isEmpty);
    expect(result.warnings, contains(contains('invalid JSON')));
  });

  test('load() warns and recovers if top-level is not an object', () async {
    await preferencesFile.writeAsString('["not", "an", "object"]');

    final result = await store.load();
    expect(result.preferences.manualFilePaths, isEmpty);
    expect(result.warnings, contains(contains('must contain a JSON object')));
  });

  test('load() extracts what it can from malformed JSON and warns about '
      'wrong types', () async {
    await preferencesFile.writeAsString(
      jsonEncode({
        'version': 'two', // string instead of int
        'manualFilePaths': ['/valid/path', 42, '/another/path'], // contains int
        'projectRoots': 'not a list', // string instead of list
      }),
    );

    final result = await store.load();
    expect(result.preferences.version, 1); // fallback
    expect(result.preferences.manualFilePaths, [
      '/valid/path',
      '/another/path',
    ]); // extracted strings
    expect(result.preferences.projectRoots, isEmpty); // failed to parse

    expect(result.warnings, contains(contains("'version' is not an integer")));
    expect(result.warnings, contains(contains('contains non-string elements')));
    expect(result.warnings, contains(contains("'projectRoots' is not a list")));
  });

  test('load() deduplicates and normalizes entries', () async {
    final pathA = p.join(tempDir.path, 'path', 'A');
    final pathB = p.join(tempDir.path, 'path', 'B');
    final rootC = p.join(tempDir.path, 'proj', 'C');

    await preferencesFile.writeAsString(
      jsonEncode({
        'version': 1,
        'manualFilePaths': [pathA, ' $pathA ', ' ', pathB],
        'projectRoots': [rootC, rootC],
      }),
    );

    final result = await store.load();
    expect(result.preferences.manualFilePaths, [pathA, pathB]);
    expect(result.preferences.projectRoots, [rootC]);

    expect(
      result.warnings,
      contains(contains('Removed duplicate or empty paths')),
    );
  });

  test(
    'addManualPath() creates file with deduplication and normalization',
    () async {
      await store.addManualPath('/path/one');
      await store.addManualPath(' /path/one ');
      await store.addManualPath('/path/two');

      final result = await store.load();
      expect(result.preferences.manualFilePaths, ['/path/one', '/path/two']);
      expect(result.warnings, isEmpty);

      // Check file contents
      final content = await preferencesFile.readAsString();
      final json = jsonDecode(content) as Map<String, dynamic>;
      expect(json['manualFilePaths'], ['/path/one', '/path/two']);
    },
  );

  test('removeManualPath() removes the specified path only', () async {
    await store.addManualPath('/path/one');
    await store.addManualPath('/path/two');

    await store.removeManualPath(' /path/one ');

    final result = await store.load();
    expect(result.preferences.manualFilePaths, ['/path/two']);
  });

  test('addProjectRoot() creates file with deduplication', () async {
    await store.addProjectRoot('/root/one');
    await store.addProjectRoot('/root/one');

    final result = await store.load();
    expect(result.preferences.projectRoots, ['/root/one']);
  });

  test('removeProjectRoot() removes the specified root', () async {
    await store.addProjectRoot('/root/A');
    await store.addProjectRoot('/root/B');

    await store.removeProjectRoot('/root/A');

    final result = await store.load();
    expect(result.preferences.projectRoots, ['/root/B']);
  });

  test(
    'writes leave only the preferences file behind (atomic temp+rename)',
    () async {
      await store.addManualPath('/path/atomic');

      expect(preferencesFile.existsSync(), isTrue);
      // The temp file used for the atomic rename must not linger.
      final fileNames = tempDir
          .listSync()
          .whereType<File>()
          .map((f) => p.basename(f.path))
          .toList();
      expect(fileNames, ['test_prefs.json']);

      final content = await preferencesFile.readAsString();
      final json = jsonDecode(content) as Map<String, dynamic>;
      expect(json['manualFilePaths'], ['/path/atomic']);
    },
  );

  test('dedups manual paths per platform case sensitivity', () async {
    // Two absolute spellings differing only in case. On case-insensitive
    // filesystems (Windows) they name the same file and fold to one entry;
    // on case-sensitive platforms (Linux/macOS-posix) they stay distinct.
    final upper = p.join(tempDir.path, 'Config.json');
    final lower = p.join(tempDir.path, 'config.json');
    await store.addManualPath(upper);
    await store.addManualPath(lower);

    final result = await store.load();
    if (Platform.isWindows) {
      expect(result.preferences.manualFilePaths, [upper]);
    } else {
      expect(result.preferences.manualFilePaths, [upper, lower]);
    }
  });

  test('test-root store rejects paths outside its allowed root', () async {
    final scopedStore = DiscoveryPreferencesStore(
      getDirectory: () async => tempDir,
      fileName: 'scoped_prefs.json',
      allowedRootPath: tempDir.path,
    );
    final inside = p.join(tempDir.path, 'project', 'settings.json');
    final outside = p.join(tempDir.parent.path, 'outside-settings.json');

    await scopedStore.addManualPath(inside);
    expect(
      () => scopedStore.addManualPath(tempDir.path),
      throwsA(isA<InvalidPathException>()),
    );
    await scopedStore.addProjectRoot(tempDir.path);
    expect(
      () => scopedStore.addManualPath(outside),
      throwsA(isA<InvalidPathException>()),
    );

    expect((await scopedStore.load()).preferences.manualFilePaths, [inside]);
  });

  test(
    'test-root store drops persisted paths outside its allowed root',
    () async {
      final scopedPreferencesFile = File(
        p.join(tempDir.path, 'scoped_prefs.json'),
      );
      final inside = p.join(tempDir.path, 'project');
      final outside = p.join(tempDir.parent.path, 'outside-project');
      await scopedPreferencesFile.writeAsString(
        jsonEncode({
          'version': 1,
          'manualFilePaths': [inside, outside],
          'projectRoots': [inside, outside],
        }),
      );
      final scopedStore = DiscoveryPreferencesStore(
        getDirectory: () async => tempDir,
        fileName: 'scoped_prefs.json',
        allowedRootPath: tempDir.path,
      );

      final result = await scopedStore.load();

      expect(result.preferences.manualFilePaths, [inside]);
      expect(result.preferences.projectRoots, [inside]);
      expect(result.warnings, contains(contains('outside the test root')));
    },
  );

  group('TOML structured save preference', () {
    test('defaults to disabled', () async {
      final result = await store.load();
      expect(result.preferences.tomlStructuredSaveEnabled, isFalse);
    });

    test('enableTomlStructuredSave persists and loads', () async {
      await store.enableTomlStructuredSave();
      final result = await store.load();
      expect(result.preferences.tomlStructuredSaveEnabled, isTrue);
    });

    test('disableTomlStructuredSave persists and loads', () async {
      await store.enableTomlStructuredSave();
      await store.disableTomlStructuredSave();
      final result = await store.load();
      expect(result.preferences.tomlStructuredSaveEnabled, isFalse);
    });

    test('enableTomlStructuredSave is idempotent', () async {
      await store.enableTomlStructuredSave();
      await store.enableTomlStructuredSave();
      final content = await preferencesFile.readAsString();
      final json = jsonDecode(content) as Map<String, dynamic>;
      expect(json['tomlStructuredSaveEnabled'], isTrue);
    });

    test(
      'non-boolean tomlStructuredSaveEnabled is tolerated as false',
      () async {
        await preferencesFile.writeAsString(
          '{"tomlStructuredSaveEnabled": "yes"}',
        );

        final result = await store.load();

        expect(result.preferences.tomlStructuredSaveEnabled, isFalse);
      },
    );
  });

  group('project root aliases', () {
    Future<void> seed(Map<String, dynamic> json) async {
      await preferencesFile.writeAsString(jsonEncode(json));
    }

    test('setProjectRootAlias stores an alias keyed by the root', () async {
      await store.addProjectRoot(tempDir.path);

      await store.setProjectRootAlias(tempDir.path, '  acme  ');

      final result = await store.load();
      expect(result.preferences.projectRootAliases, {
        p.normalize(tempDir.path): 'acme',
      });
      expect(result.warnings, isEmpty);
    });

    test('null and blank aliases clear instead of rejecting', () async {
      await store.addProjectRoot(tempDir.path);
      await store.setProjectRootAlias(tempDir.path, 'acme');

      await store.setProjectRootAlias(tempDir.path, null);
      expect((await store.load()).preferences.projectRootAliases, isEmpty);

      await store.setProjectRootAlias(tempDir.path, 'acme');
      await store.setProjectRootAlias(tempDir.path, '   ');
      expect((await store.load()).preferences.projectRootAliases, isEmpty);
    });

    test('clearing an unregistered root removes its orphan', () async {
      final orphan = p.normalize(tempDir.path);
      await seed({
        'version': 1,
        'projectRoots': <String>[],
        'projectRootAliases': {orphan: 'stale'},
      });
      // The orphan survives load only until it is pruned; write it back so the
      // clear path has something real to remove.
      expect(
        (await store.load()).preferences.projectRootAliases,
        isEmpty,
        reason: 'orphans are pruned on load',
      );

      // A clear must still be accepted (and idempotent) with nothing stored.
      await store.setProjectRootAlias(orphan, null);
      await store.setProjectRootAlias(orphan, null);

      final json = jsonDecode(
        await preferencesFile.readAsString(),
      ) as Map<String, dynamic>;
      expect(json['projectRootAliases'], isEmpty);
    });

    test('setting an alias for an unregistered root throws', () async {
      expect(
        () => store.setProjectRootAlias(tempDir.path, 'acme'),
        throwsA(isA<UnregisteredProjectRootException>()),
      );
    });

    test('rejects a non-absolute root when setting', () async {
      expect(
        () => store.setProjectRootAlias('relative/path', 'acme'),
        throwsA(isA<InvalidPathException>()),
      );
    });

    test('rejects control characters anywhere, including edges', () async {
      await store.addProjectRoot(tempDir.path);
      for (final bad in ['a\nb', 'a\tb', '\tacme', 'acme\n']) {
        expect(
          () => store.setProjectRootAlias(tempDir.path, bad),
          throwsA(isA<InvalidAliasException>()),
          reason: 'value: ${bad.replaceAll('\n', r'\n')}',
        );
      }
      expect((await store.load()).preferences.projectRootAliases, isEmpty);
    });

    test('rejects a name taken by a concurrent rename', () async {
      final first = p.join(tempDir.path, 'first');
      final second = p.join(tempDir.path, 'second');
      await store.addProjectRoot(first);
      await store.addProjectRoot(second);
      await store.setProjectRootAlias(first, 'acme');

      // A dialog that loaded before the first rename would still think 'acme'
      // is free; the store must reject against the latest state rather than
      // let the resolver silently demote both.
      await expectLater(
        store.setProjectRootAlias(second, 'acme'),
        throwsA(isA<InvalidAliasException>()),
      );

      final result = await store.load();
      expect(result.preferences.projectRootAliases, {first: 'acme'});
    });

    test('rejects an alias longer than 60 code points', () async {
      await store.addProjectRoot(tempDir.path);
      final tooLong = 'a' * 61;
      expect(
        () => store.setProjectRootAlias(tempDir.path, tooLong),
        throwsA(isA<InvalidAliasException>()),
      );

      final justRight = 'b' * 60;
      await store.setProjectRootAlias(tempDir.path, justRight);
      expect(
        (await store.load()).preferences.projectRootAliases[p.normalize(
          tempDir.path,
        )],
        justRight,
      );
    });

    test('length is measured in code points, not UTF-16 units', () async {
      await store.addProjectRoot(tempDir.path);
      final root = p.normalize(tempDir.path);

      // A supplementary-plane character is two UTF-16 units but one code point,
      // so 60 of them are 120 units. A `.length`-based cap would reject this.
      final emoji = String.fromCharCode(0x1f600);
      final sixtyEmoji = emoji * 60;
      await store.setProjectRootAlias(tempDir.path, sixtyEmoji);
      expect(
        (await store.load()).preferences.projectRootAliases[root],
        sixtyEmoji,
      );

      // 61 code points is over the cap even though it is only 61 BMP code
      // units' worth of intent.
      expect(
        () => store.setProjectRootAlias(tempDir.path, emoji * 61),
        throwsA(isA<InvalidAliasException>()),
      );

      // Mixed BMP and supplementary characters totalling 60 code points.
      final mixed = '${emoji * 30}${'a' * 30}';
      await store.setProjectRootAlias(tempDir.path, mixed);
      expect((await store.load()).preferences.projectRootAliases[root], mixed);
    });

    test('rejects C1 control characters, not just C0', () async {
      await store.addProjectRoot(tempDir.path);
      expect(
        () => store.setProjectRootAlias(tempDir.path, 'a\u0085b'),
        throwsA(isA<InvalidAliasException>()),
      );
    });

    test('drops a persisted alias whose key is not absolute', () async {
      final registered = p.normalize(tempDir.path);
      await seed({
        'version': 1,
        'projectRoots': [registered],
        'projectRootAliases': {'relative/root': 'acme'},
      });

      final result = await store.load();

      expect(result.preferences.projectRootAliases, isEmpty);
      expect(
        result.warnings,
        contains(contains('unregistered or non-absolute')),
      );
    });

    test('removing a root removes its alias in the same write', () async {
      await store.addProjectRoot(tempDir.path);
      await store.setProjectRootAlias(tempDir.path, 'acme');

      await store.removeProjectRoot(tempDir.path);

      final result = await store.load();
      expect(result.preferences.projectRoots, isEmpty);
      expect(result.preferences.projectRootAliases, isEmpty);
    });

    test(
      'a legacy file without the key loads no aliases and no warnings',
      () async {
        await seed({
          'version': 1,
          'projectRoots': [tempDir.path],
        });

        final result = await store.load();

        expect(result.preferences.projectRootAliases, isEmpty);
        expect(result.preferences.projectRoots, hasLength(1));
        expect(result.warnings, isEmpty);
      },
    );

    test('drops aliases for roots that are not registered', () async {
      await seed({
        'version': 1,
        'projectRoots': <String>[],
        'projectRootAliases': {p.normalize(tempDir.path): 'acme'},
      });

      final result = await store.load();

      expect(result.preferences.projectRootAliases, isEmpty);
      expect(
        result.warnings,
        contains(contains('unregistered or non-absolute')),
      );
    });

    test(
      'drops persisted blank, over-long, and control-character values',
      () async {
        final roots = [p.normalize(tempDir.path)];
        await seed({
          'version': 1,
          'projectRoots': roots,
          'projectRootAliases': {roots.first: 'bad\nvalue'},
        });
        final invalidResult = await store.load();
        expect(invalidResult.preferences.projectRootAliases, isEmpty);
        expect(
          invalidResult.warnings,
          contains(contains('Ignored invalid alias values')),
        );

        await seed({
          'version': 1,
          'projectRoots': roots,
          'projectRootAliases': {roots.first: '   '},
        });
        expect((await store.load()).preferences.projectRootAliases, isEmpty);

        await seed({
          'version': 1,
          'projectRoots': roots,
          'projectRootAliases': {roots.first: 'x' * 61},
        });
        expect((await store.load()).preferences.projectRootAliases, isEmpty);
      },
    );

    test('warns when projectRootAliases is not an object', () async {
      await seed({
        'version': 1,
        'projectRoots': <String>[],
        'projectRootAliases': ['nope'],
      });

      final result = await store.load();

      expect(result.preferences.projectRootAliases, isEmpty);
      expect(result.warnings, contains(contains('is not an object')));
    });

    test('warns when aliases contain non-string entries', () async {
      await seed({
        'version': 1,
        'projectRoots': <String>[],
        'projectRootAliases': {p.normalize(tempDir.path): 42},
      });

      final result = await store.load();

      expect(result.preferences.projectRootAliases, isEmpty);
      expect(result.warnings, contains(contains('non-string entries')));
    });

    test('rekeys a non-normalized alias key onto the root', () async {
      final registered = p.normalize(tempDir.path);
      // Same directory, spelled with a trailing separator and a dot segment.
      final variant = p.join(registered, '.', '');
      await seed({
        'version': 1,
        'projectRoots': [registered],
        'projectRootAliases': {variant: 'acme'},
      });

      final result = await store.load();

      expect(result.preferences.projectRootAliases, {registered: 'acme'});
    });

    test('an exact-spelling key wins over a normalized variant', () async {
      final registered = p.normalize(tempDir.path);
      final variant = p.join(registered, '.', '');
      await seed({
        'version': 1,
        'projectRoots': [registered],
        'projectRootAliases': {variant: 'variant', registered: 'exact'},
      });

      final result = await store.load();

      expect(result.preferences.projectRootAliases, {registered: 'exact'});
      expect(
        result.warnings,
        contains(contains('Merged duplicate projectRootAliases keys')),
      );
    });

    test('merge detection does not depend on key order', () async {
      final registered = p.normalize(tempDir.path);
      final variant = p.join(registered, '.', '');

      for (final aliases in [
        {variant: 'variant', registered: 'exact'},
        {registered: 'exact', variant: 'variant'},
      ]) {
        await seed({
          'version': 1,
          'projectRoots': [registered],
          'projectRootAliases': aliases,
        });

        final result = await store.load();

        expect(result.preferences.projectRootAliases, {registered: 'exact'});
        expect(
          result.warnings,
          contains(contains('Merged duplicate projectRootAliases keys')),
          reason: 'order: ${aliases.keys.toList()}',
        );
      }
    });

    test('unknown top-level keys still survive a save', () async {
      await seed({
        'version': 1,
        'futureKey': {'nested': true},
      });

      await store.addProjectRoot(tempDir.path);

      final json = jsonDecode(
        await preferencesFile.readAsString(),
      ) as Map<String, dynamic>;
      expect(json['futureKey'], {'nested': true});
    });

    test('the canonical root path is stored unchanged as the key', () async {
      await store.addProjectRoot(tempDir.path);
      await store.setProjectRootAlias(tempDir.path, 'acme');

      final json = jsonDecode(
        await preferencesFile.readAsString(),
      ) as Map<String, dynamic>;
      final aliases = json['projectRootAliases'] as Map<String, dynamic>;

      expect(aliases.keys.single, p.normalize(tempDir.path));
      expect(aliases.values.single, 'acme');
    });
  });
}
