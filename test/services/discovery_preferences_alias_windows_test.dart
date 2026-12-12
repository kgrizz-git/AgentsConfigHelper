import 'dart:convert';
import 'dart:io';

import 'package:agents_config_helper/services/discovery_preferences_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Windows-only alias key behavior.
///
/// The store folds path case with `_pathDedupKey` on Windows only, so a stored
/// alias keyed with different casing than the registered root must still be
/// rekeyed onto that root. On POSIX the two spellings are genuinely distinct,
/// so this behavior is only observable here.
void main() {
  group('projectRootAliases Windows key folding', () {
    late Directory tempDir;
    late DiscoveryPreferencesStore store;
    late File preferencesFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('alias_windows_test_');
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

    test('rekeys a lowercase alias key onto the registered spelling', () async {
      if (!Platform.isWindows) return;

      final registered = p.normalize(tempDir.path);
      final lowerCased = registered.toLowerCase();

      await preferencesFile.writeAsString(
        jsonEncode({
          'version': 1,
          'projectRoots': [registered],
          'projectRootAliases': {lowerCased: 'acme'},
        }),
      );

      final result = await store.load();

      expect(result.preferences.projectRootAliases, {registered: 'acme'});
      expect(result.warnings, isNot(contains(contains('unregistered'))));
    });

    test('exact key wins over a case variant (variant first)', () async {
      if (!Platform.isWindows) return;

      final registered = p.normalize(tempDir.path);
      final variant = registered.toUpperCase();

      // Variant first, exact second: the exact entry must still be detected as
      // a merge with the fallback bucket, or the warning is silently dropped.
      await preferencesFile.writeAsString(
        jsonEncode({
          'version': 1,
          'projectRoots': [registered],
          'projectRootAliases': {variant: 'variant', registered: 'exact'},
        }),
      );

      final result = await store.load();

      expect(result.preferences.projectRootAliases, {registered: 'exact'});
      expect(
        result.warnings,
        contains(contains('Merged duplicate projectRootAliases keys')),
      );
    });

    test('exact key wins over a case variant (exact first)', () async {
      if (!Platform.isWindows) return;

      final registered = p.normalize(tempDir.path);
      final variant = registered.toUpperCase();

      // Exact first, variant second: the variant must not overwrite the exact
      // entry, and the merge must still be reported.
      await preferencesFile.writeAsString(
        jsonEncode({
          'version': 1,
          'projectRoots': [registered],
          'projectRootAliases': {registered: 'exact', variant: 'variant'},
        }),
      );

      final result = await store.load();

      expect(result.preferences.projectRootAliases, {registered: 'exact'});
      expect(
        result.warnings,
        contains(contains('Merged duplicate projectRootAliases keys')),
      );
    });

    test(
      'an alias set for a case-variant root is stored on the root',
      () async {
        if (!Platform.isWindows) return;

        await store.addProjectRoot(tempDir.path);

        await store.setProjectRootAlias(
          p.normalize(tempDir.path).toLowerCase(),
          'acme',
        );

        final result = await store.load();
        expect(result.preferences.projectRootAliases, {
          p.normalize(tempDir.path): 'acme',
        });
      },
    );
  });
}
