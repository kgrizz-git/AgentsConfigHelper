import 'dart:convert';

import 'package:agents_config_helper/models/discovery_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DiscoveryPreferences projectRootAliases', () {
    test('defaults to an empty map', () {
      expect(const DiscoveryPreferences().projectRootAliases, isEmpty);
    });

    test('round-trips aliases through JSON', () {
      const prefs = DiscoveryPreferences(
        projectRootAliases: {'/work/app': 'acme'},
      );

      final decoded = DiscoveryPreferences.fromJson(
        jsonDecode(jsonEncode(prefs.toJson())) as Map<String, dynamic>,
      );

      expect(decoded.projectRootAliases, {'/work/app': 'acme'});
      expect(decoded, prefs);
    });

    test('drops non-string keys and values instead of throwing', () {
      final decoded = DiscoveryPreferences.fromJson(const {
        'projectRootAliases': {
          '/work/app': 'acme',
          '/work/other': 42,
          7: 'seven',
        },
      });

      expect(decoded.projectRootAliases, {'/work/app': 'acme'});
    });

    test('tolerates a non-object aliases value', () {
      final decoded = DiscoveryPreferences.fromJson(const {
        'projectRootAliases': ['nope'],
      });

      expect(decoded.projectRootAliases, isEmpty);
    });

    test('the aliases key is not filed into extraFields', () {
      final decoded = DiscoveryPreferences.fromJson(const {
        'projectRootAliases': {'/work/app': 'acme'},
        'futureKey': 'kept',
      });

      expect(decoded.extraFields, {'futureKey': 'kept'});
      expect(decoded.projectRootAliases, {'/work/app': 'acme'});
      expect(decoded.toJson()['futureKey'], 'kept');
    });

    test('the returned map is unmodifiable', () {
      final decoded = DiscoveryPreferences.fromJson(const {
        'projectRootAliases': {'/work/app': 'acme'},
      });

      expect(
        () => decoded.projectRootAliases['/work/new'] = 'x',
        throwsUnsupportedError,
      );
    });

    test('copyWith replaces and preserves aliases', () {
      const prefs = DiscoveryPreferences(
        projectRootAliases: {'/work/app': 'acme'},
      );

      expect(
        prefs.copyWith(projectRootAliases: {}).projectRootAliases,
        isEmpty,
      );
      expect(prefs.copyWith().projectRootAliases, {'/work/app': 'acme'});
    });

    test('equality includes aliases', () {
      const a = DiscoveryPreferences(projectRootAliases: {'/work/app': 'acme'});
      const b = DiscoveryPreferences(projectRootAliases: {'/work/app': 'acme'});
      const c = DiscoveryPreferences(
        projectRootAliases: {'/work/app': 'other'},
      );

      expect(a, b);
      expect(a, isNot(c));
    });
  });
}
