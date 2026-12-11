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
      'discovery_preferences_alias_test_',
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

    test('a padded key does not outrank the exact spelling', () async {
      final registered = p.normalize(tempDir.path);
      // A hand-edited padded key must be recognized (so it is not dropped) but
      // must lose to the unpadded spelling regardless of file order.
      for (final aliases in [
        {' $registered': 'padded', registered: 'exact'},
        {registered: 'exact', ' $registered': 'padded'},
      ]) {
        await seed({
          'version': 1,
          'projectRoots': [registered],
          'projectRootAliases': aliases,
        });

        final result = await store.load();

        expect(result.preferences.projectRootAliases, {
          registered: 'exact',
        }, reason: 'order: ${aliases.keys.toList()}');
      }
    });

    test('a non-object preferences root is also fatal', () async {
      await preferencesFile.writeAsString('["not", "an", "object"]');

      await expectLater(
        store.setProjectRootAlias(tempDir.path, 'acme'),
        throwsA(isA<PreferencesUnreadableException>()),
      );
      expect(await preferencesFile.readAsString(), '["not", "an", "object"]');
    });

    test('refuses to overwrite a preferences file it cannot read', () async {
      await preferencesFile.writeAsString('this is not json');

      await expectLater(
        store.setProjectRootAlias(tempDir.path, 'acme'),
        throwsA(isA<PreferencesUnreadableException>()),
      );
      await expectLater(
        store.setProjectRootAlias(tempDir.path, null),
        throwsA(isA<PreferencesUnreadableException>()),
      );

      // The unreadable bytes are left exactly as they were.
      expect(await preferencesFile.readAsString(), 'this is not json');
    });

    test(
      'every mutation refuses an unreadable file, not just aliases',
      () async {
        await preferencesFile.writeAsString('this is not json');

        // The same guard covers the pre-existing mutations, so none of them can
        // save defaults over a file that failed to read.
        await expectLater(
          store.addProjectRoot(p.join(tempDir.path, 'root')),
          throwsA(isA<PreferencesUnreadableException>()),
        );
        await expectLater(
          store.addManualPath(p.join(tempDir.path, 'file.json')),
          throwsA(isA<PreferencesUnreadableException>()),
        );
        await expectLater(
          store.enableTomlStructuredSave(),
          throwsA(isA<PreferencesUnreadableException>()),
        );

        expect(await preferencesFile.readAsString(), 'this is not json');
      },
    );

    test('recovers malformed aliases when a clear succeeds', () async {
      final registered = p.normalize(tempDir.path);
      await seed({
        'version': 1,
        'projectRoots': [registered],
        // A malformed value is recoverable, not fatal: the clear proceeds and
        // the bad entry is dropped.
        'projectRootAliases': {registered: 'bad\nvalue'},
      });

      await store.setProjectRootAlias(registered, null);

      final json = jsonDecode(
        await preferencesFile.readAsString(),
      ) as Map<String, dynamic>;
      expect(json['projectRootAliases'], isEmpty);
    });

    test('allows a rename that restores a previously hidden alias', () async {
      final first = p.join(tempDir.path, 'alpha');
      final second = p.join(tempDir.path, 'beta');
      // Reachable from a hand-edited file: `first` holds the name `beta`, which
      // collides with `second`'s derived label, so `first` renders hidden.
      await seed({
        'version': 1,
        'projectRoots': [first, second],
        'projectRootAliases': {first: 'beta'},
      });

      await store.setProjectRootAlias(second, 'gamma');

      final result = await store.load();
      expect(result.preferences.projectRootAliases, {
        first: 'beta',
        second: 'gamma',
      });
    });

    test('rejects a name that collides with an existing alias', () async {
      final first = p.join(tempDir.path, 'first');
      final second = p.join(tempDir.path, 'second');
      await store.addProjectRoot(first);
      await store.addProjectRoot(second);
      await store.setProjectRootAlias(second, 'beta');

      // Both roots would claim 'beta', so the edit's own target is demoted.
      await expectLater(
        store.setProjectRootAlias(first, 'beta'),
        throwsA(isA<InvalidAliasException>()),
      );

      final result = await store.load();
      expect(result.preferences.projectRootAliases, {second: 'beta'});
    });

    test('rejects a name that collides with a derived label', () async {
      final alpha = p.join(tempDir.path, 'alpha');
      final beta = p.join(tempDir.path, 'beta');
      await store.addProjectRoot(alpha);
      await store.addProjectRoot(beta);

      // 'beta' is the other root's *derived* label, and that root has no alias,
      // so only the target-demotion check can catch this.
      await expectLater(
        store.setProjectRootAlias(alpha, 'beta'),
        throwsA(isA<InvalidAliasException>()),
      );

      expect((await store.load()).preferences.projectRootAliases, isEmpty);
    });

    test('rejects an edit that would hide another root alias', () async {
      final first = p.join(tempDir.path, 'first');
      final second = p.join(tempDir.path, 'second');
      await store.addProjectRoot(first);
      await store.addProjectRoot(second);
      await store.setProjectRootAlias(first, 'x');
      await store.setProjectRootAlias(second, 'first');

      // Renaming `first` to 'first' hides second's name. The target check alone
      // cannot catch this: both aliases collide, so `first` falls back to its
      // derived label, which happens to equal the requested name. Only the
      // preservation loop sees that second lost its visible alias.
      await expectLater(
        store.setProjectRootAlias(first, 'first'),
        throwsA(isA<InvalidAliasException>()),
      );

      final result = await store.load();
      expect(result.preferences.projectRootAliases, {
        first: 'x',
        second: 'first',
      });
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
