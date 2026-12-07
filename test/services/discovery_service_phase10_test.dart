import 'dart:io';

import 'package:agents_config_helper/models/discovery_request.dart';
import 'package:agents_config_helper/models/tool_config.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:agents_config_helper/services/discovery_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Builds the case-variant spelling of `path` by folding the directory
/// segment immediately above the file name to `to`, using
/// `package:path` so the result carries the platform separator. A
/// `String.replaceAll` over a normalized path is a no-op on Windows, where
/// `p.normalize` emits backslashes and a forward-slash pattern never matches.
///
/// Every caller folds the directory immediately above the basename, which is
/// where the position comes from; the written form is deliberately not
/// verified so the helper stays a single-purpose case fold.
String foldPathSegment(String path, String to) {
  final parent = p.dirname(p.dirname(path));
  return p.normalize(p.join(parent, to, p.basename(path)));
}

void main() {
  late Directory mockHome;
  late Directory mockProject;
  late DiscoveryService discoveryService;

  setUp(() async {
    mockHome = await Directory.systemTemp.createTemp('discovery_home_');
    mockProject = await Directory.systemTemp.createTemp('discovery_project_');
    discoveryService = const DiscoveryService();
  });

  tearDown(() async {
    // Checking existence asynchronously avoids blocking the test isolate.
    // ignore: avoid_slow_async_io
    if (await mockHome.exists()) {
      await mockHome.delete(recursive: true);
    }
    // Checking existence asynchronously avoids blocking the test isolate.
    // ignore: avoid_slow_async_io
    if (await mockProject.exists()) {
      await mockProject.delete(recursive: true);
    }
  });

  group('DiscoveryService Phase 10 coverage', () {
    test('discoverConfigs discovers new Phase 10 tools', () async {
      final kiloFile = File(p.join(mockProject.path, 'kilo.jsonc'));
      await kiloFile.create(recursive: true);

      final clineFile = File(
        p.join(mockHome.path, '.cline', 'rules', 'coding.md'),
      );
      await clineFile.create(recursive: true);

      final lmStudioFile = File(
        p.join(
          mockHome.path,
          '.lmstudio',
          'hub',
          'models',
          'bytedance',
          'foo',
          'model.yaml',
        ),
      );
      await lmStudioFile.create(recursive: true);

      final clinerulesDirFile = File(
        p.join(mockProject.path, '.clinerules', '01-coding.md'),
      );
      await clinerulesDirFile.create(recursive: true);

      final copilotFile = File(
        p.join(mockProject.path, '.github', 'copilot-instructions.md'),
      );
      await copilotFile.create(recursive: true);

      final request = DiscoveryRequest(
        normalizedHomePath: mockHome.path,
        normalizedProjectRoots: [mockProject.path],
      );

      final result = await discoveryService.discoverConfigs(request);

      final kiloConfig = result.items.firstWhere(
        (item) => item.filePath == kiloFile.path,
      );
      expect(kiloConfig.sourceLabel, equals('Kilo'));
      expect(kiloConfig.scope, equals(ConfigLocationScope.project));

      final clineConfig = result.items.firstWhere(
        (item) => item.filePath == clineFile.path,
      );
      expect(clineConfig.sourceLabel, equals('Cline'));
      expect(clineConfig.scope, equals(ConfigLocationScope.user));
      expect(clineConfig.kind, equals(ConfigSourceKind.instructionDocument));

      final lmStudioConfig = result.items.firstWhere(
        (item) => item.filePath == lmStudioFile.path,
      );
      expect(lmStudioConfig.sourceLabel, equals('LM Studio'));
      expect(lmStudioConfig.format, equals(ConfigFormat.yaml));

      final copilotConfig = result.items.firstWhere(
        (item) => item.filePath == copilotFile.path,
      );
      expect(copilotConfig.sourceLabel, equals('GitHub Copilot'));
      expect(copilotConfig.scope, equals(ConfigLocationScope.project));

      final clinerulesConfig = result.items.firstWhere(
        (item) => item.filePath == clinerulesDirFile.path,
      );
      expect(clinerulesConfig.sourceLabel, equals('Cline'));
      expect(clinerulesConfig.scope, equals(ConfigLocationScope.project));
      expect(
        clinerulesConfig.kind,
        equals(ConfigSourceKind.instructionDocument),
      );

      final sharedAgents = File(p.join(mockProject.path, 'AGENTS.md'));
      await sharedAgents.create(recursive: true);
      final sharedResult = await discoveryService.discoverConfigs(
        DiscoveryRequest(
          normalizedHomePath: mockHome.path,
          normalizedProjectRoots: [mockProject.path],
        ),
      );
      final sharedConfig = sharedResult.items.firstWhere(
        (item) => item.filePath == sharedAgents.path,
      );
      expect(sharedConfig.sourceLabel, equals('AGENTS.md (shared)'));
      expect(sharedConfig.scope, equals(ConfigLocationScope.project));

      final kiloJson = File(p.join(mockProject.path, 'kilo.json'));
      await kiloJson.create(recursive: true);
      final clineLinuxRules = File(
        p.join(mockHome.path, 'Cline', 'Rules', 'linux.md'),
      );
      await clineLinuxRules.create(recursive: true);
      final copilotPersonal = File(
        p.join(mockHome.path, '.copilot', 'copilot-instructions.md'),
      );
      await copilotPersonal.create(recursive: true);
      final copilotModular = File(
        p.join(
          mockHome.path,
          '.copilot',
          'instructions',
          'style',
          'code.instructions.md',
        ),
      );
      await copilotModular.create(recursive: true);

      final coverageResult = await discoveryService.discoverConfigs(
        DiscoveryRequest(
          normalizedHomePath: mockHome.path,
          normalizedProjectRoots: [mockProject.path],
        ),
      );
      expect(
        coverageResult.items.any((i) => i.filePath == kiloJson.path),
        isTrue,
      );
      expect(
        coverageResult.items.any((i) => i.filePath == clineLinuxRules.path),
        isTrue,
      );
      expect(
        coverageResult.items.any((i) => i.filePath == copilotPersonal.path),
        isTrue,
      );
      expect(
        coverageResult.items.any((i) => i.filePath == copilotModular.path),
        isTrue,
      );
    });

    test(
      'skips Cline ~/Cline/Rules when Documents/Cline/Rules exists',
      () async {
        final documentsRule = File(
          p.join(mockHome.path, 'Documents', 'Cline', 'Rules', 'active.md'),
        );
        await documentsRule.create(recursive: true);
        final fallbackRule = File(
          p.join(mockHome.path, 'Cline', 'Rules', 'legacy.md'),
        );
        await fallbackRule.create(recursive: true);

        final result = await discoveryService.discoverConfigs(
          DiscoveryRequest(
            normalizedHomePath: mockHome.path,
            enableClineRulesFallback: false,
          ),
        );

        expect(
          result.items.any((i) => i.filePath == documentsRule.path),
          isTrue,
        );
        expect(
          result.items.any((i) => i.filePath == fallbackRule.path),
          isFalse,
        );
      },
    );

    test('discovers Copilot CLI files under COPILOT_HOME', () async {
      final copilotHome = await Directory.systemTemp.createTemp(
        'copilot_home_',
      );
      addTearDown(() async {
        // Checking existence asynchronously avoids blocking the test isolate.
        // ignore: avoid_slow_async_io
        if (await copilotHome.exists()) {
          await copilotHome.delete(recursive: true);
        }
      });

      final settings = File(p.join(copilotHome.path, 'settings.json'));
      await settings.create(recursive: true);
      final instructions = File(
        p.join(copilotHome.path, 'copilot-instructions.md'),
      );
      await instructions.create(recursive: true);
      // Default ~/.copilot location should not be required when override set.
      final defaultSettings = File(
        p.join(mockHome.path, '.copilot', 'settings.json'),
      );
      await defaultSettings.create(recursive: true);

      final result = await discoveryService.discoverConfigs(
        DiscoveryRequest(
          normalizedHomePath: mockHome.path,
          normalizedCopilotHomePath: copilotHome.path,
        ),
      );

      expect(result.items.any((i) => i.filePath == settings.path), isTrue);
      expect(result.items.any((i) => i.filePath == instructions.path), isTrue);
      expect(
        result.items.any((i) => i.filePath == defaultSettings.path),
        isFalse,
      );
    });

    test(
      'discovers Copilot under COPILOT_HOME when home path is null',
      () async {
        final copilotHome = await Directory.systemTemp.createTemp(
          'copilot_home_only_',
        );
        addTearDown(() async {
          // Checking existence asynchronously avoids blocking the test isolate.
          // ignore: avoid_slow_async_io
          if (await copilotHome.exists()) {
            await copilotHome.delete(recursive: true);
          }
        });

        final settings = File(p.join(copilotHome.path, 'settings.json'));
        await settings.create(recursive: true);

        final result = await discoveryService.discoverConfigs(
          DiscoveryRequest(normalizedCopilotHomePath: copilotHome.path),
        );

        expect(result.items.any((i) => i.filePath == settings.path), isTrue);
      },
    );

    test(
      'single-segment glob does not miss direct children amid deep noise',
      () async {
        // Low visit cap: if recursion were wrongly enabled for `*.mdc`,
        // deep noise would trip the cap before the direct sibling is seen.
        const capped = DiscoveryService(maxGlobEntitiesVisited: 40);
        final rulesDir = Directory(
          p.join(mockProject.path, '.cursor', 'rules'),
        );
        await rulesDir.create(recursive: true);
        final direct = File(p.join(rulesDir.path, 'keep.mdc'));
        await direct.create();

        final deep = Directory(p.join(rulesDir.path, 'archive', 'nested'));
        await deep.create(recursive: true);
        for (var i = 0; i < 80; i++) {
          await File(p.join(deep.path, 'noise$i.bin')).create();
        }

        final result = await capped.discoverConfigs(
          DiscoveryRequest(normalizedProjectRoots: [mockProject.path]),
        );

        expect(
          result.items.any((item) => item.filePath == direct.path),
          isTrue,
        );
        expect(
          result.warnings.any((w) => w.message.contains('visit cap')),
          isFalse,
        );
      },
    );

    test('glob enumeration emits warning when visit cap is hit', () async {
      // Nested glob under a large tree of non-matching files must stop
      // walking (visit cap) rather than scanning forever waiting for matches.
      const capped = DiscoveryService(maxGlobEntitiesVisited: 40);
      final modelsDir = Directory(
        p.join(mockHome.path, '.lmstudio', 'hub', 'models'),
      );
      await modelsDir.create(recursive: true);

      for (var i = 0; i < 80; i++) {
        await File(p.join(modelsDir.path, 'noise$i.bin')).create();
      }

      final request = DiscoveryRequest(normalizedHomePath: mockHome.path);

      final result = await capped.discoverConfigs(request);

      expect(
        result.warnings.any(
          (w) =>
              w.path.contains('.lmstudio') &&
              w.message.contains('40-entity visit cap'),
        ),
        isTrue,
      );
    });

    test(
      'directory resolution exhausts the visit cap with a warning',
      () async {
        // The glob target's fixed directory (`.lmstudio/hub/models`) is absent,
        // so resolution has to enumerate its parent looking for a case variant.
        // That work must count against the visit budget AND report the same
        // truncation the enumeration loop does; returning silently would hide
        // that discovery stopped early.
        // The override must be on: with the platform default (false off
        // Windows) resolution takes its fast-path-only branch and never
        // enumerates, so the budget would never be reached.
        const capped = DiscoveryService(
          caseInsensitive: true,
          maxGlobEntitiesVisited: 40,
        );
        final hubDir = Directory(p.join(mockHome.path, '.lmstudio', 'hub'));
        await hubDir.create(recursive: true);
        for (var i = 0; i < 80; i++) {
          await Directory(p.join(hubDir.path, 'noise$i')).create();
        }

        final result = await capped.discoverConfigs(
          DiscoveryRequest(normalizedHomePath: mockHome.path),
        );

        expect(
          result.warnings.any(
            (w) =>
                w.path.contains('.lmstudio') &&
                w.message.contains('40-entity visit cap'),
          ),
          isTrue,
        );
      },
    );

    test(
      'visit cap counts unreadable entries from handleError',
      () async {
        // Recursive listing of many chmod-000 directories emits error events
        // that must still count toward maxGlobEntitiesVisited.
        const capped = DiscoveryService(maxGlobEntitiesVisited: 40);
        final modelsDir = Directory(
          p.join(mockHome.path, '.lmstudio', 'hub', 'models'),
        );
        await modelsDir.create(recursive: true);
        for (var i = 0; i < 80; i++) {
          final denied = Directory(p.join(modelsDir.path, 'denied$i'));
          await denied.create();
          await Process.run('chmod', ['000', denied.path]);
          addTearDown(() async {
            await Process.run('chmod', ['755', denied.path]);
          });
        }

        final result = await capped.discoverConfigs(
          DiscoveryRequest(normalizedHomePath: mockHome.path),
        );

        expect(
          result.warnings.any(
            (w) =>
                w.path.contains('.lmstudio') &&
                (w.message.contains('40-entity visit cap') ||
                    w.message.contains(
                      'Skipped unreadable entry while enumerating',
                    )),
          ),
          isTrue,
        );
        final skipWarnings = result.warnings
            .where(
              (w) => w.message.contains(
                'Skipped unreadable entry while enumerating',
              ),
            )
            .length;
        // Cap should bound error-driven warnings (plus at most one visit-cap
        // notice); without counting errors this would approach 80.
        expect(skipWarnings, lessThanOrEqualTo(40));
      },
      skip: Platform.isWindows
          ? 'chmod-based permission denial is POSIX only'
          : false,
    );

    test('ignores relative COPILOT_HOME override', () async {
      final settings = File(p.join(mockHome.path, '.copilot', 'settings.json'));
      await settings.create(recursive: true);

      final result = await discoveryService.discoverConfigs(
        DiscoveryRequest(
          normalizedHomePath: mockHome.path,
          normalizedCopilotHomePath: 'relative-copilot-home',
        ),
      );

      expect(
        result.warnings.any((w) => w.message.contains('not an absolute path')),
        isTrue,
      );
      // Falls back to ~/.copilot under the real home path.
      expect(result.items.any((i) => i.filePath == settings.path), isTrue);
    });
  });

  group('DiscoveryService case-sensitivity override', () {
    test(
      'dedup merges case-variant duplicates when case-insensitive',
      () async {
        final configFile = File(
          p.join(mockHome.path, '.claude', 'settings.json'),
        );
        await configFile.create(recursive: true);

        final canonical = p.normalize(configFile.path);
        final folded = foldPathSegment(canonical, '.CLAUDE');
        // Both spellings must exist on disk for the merge to be exercised: on a
        // case-sensitive filesystem only the canonical one was created, so the
        // folded manual path was skipped by the exists() guard and this test
        // passed without touching folded dedup at all.
        // ignore: avoid_slow_async_io
        if (!await File(folded).exists()) {
          await File(folded).create(recursive: true);
        }

        final result = await const DiscoveryService(caseInsensitive: true)
            .discoverConfigs(
              DiscoveryRequest(
                normalizedHomePath: mockHome.path,
                manualPaths: [canonical, folded],
              ),
            );

        expect(result.items.length, 1);
        expect(result.items.single.fromManual, isTrue);
        // The first-seen path is kept; provenance is unioned rather than
        // emitting two sidebar rows for one file.
        expect(result.items.single.filePath, canonical);
      },
    );

    test('dedup keeps case-variant duplicates when case-sensitive', () async {
      final configFile = File(
        p.join(mockHome.path, '.claude', 'settings.json'),
      );
      await configFile.create(recursive: true);

      final canonical = p.normalize(configFile.path);
      final folded = foldPathSegment(canonical, '.CLAUDE');
      // On a case-insensitive filesystem (default macOS APFS) both paths
      // already resolve to one file; on a case-sensitive one only the first
      // exists. Create the second only when missing so this arm asserts the
      // same outcome on every runner instead of depending on the host FS.
      // ignore: avoid_slow_async_io
      if (!await File(folded).exists()) {
        await File(folded).create(recursive: true);
      }

      final result = await const DiscoveryService(caseInsensitive: false)
          .discoverConfigs(
            DiscoveryRequest(
              normalizedHomePath: mockHome.path,
              manualPaths: [canonical, folded],
            ),
          );

      // Case-sensitive dedup treats the two spellings as distinct files, and
      // both exist by this point, so both are listed rather than merged. This
      // is the duplicate-row behavior the override exists to expose.
      expect(result.items.length, 2);
      expect(
        result.items.map((i) => i.filePath),
        unorderedEquals(<String>[canonical, folded]),
      );
    });

    test(
      'catalog and manual case variants merge when case-insensitive',
      () async {
        final configFile = File(
          p.join(mockProject.path, '.cursor', 'permissions.json'),
        );
        await configFile.create(recursive: true);

        final canonical = p.normalize(configFile.path);
        final folded = foldPathSegment(canonical, '.CURSOR');
        // Both spellings must exist on disk for the merge to be exercised. On
        // a case-sensitive filesystem only the canonical one was created, so
        // the folded path was skipped by the exists() guard and this test
        // passed trivially without testing case-folded dedup at all.
        // ignore: avoid_slow_async_io
        if (!await File(folded).exists()) {
          await File(folded).create(recursive: true);
        }

        final result = await const DiscoveryService(caseInsensitive: true)
            .discoverConfigs(
              DiscoveryRequest(
                normalizedHomePath: mockHome.path,
                normalizedProjectRoots: [mockProject.path],
                manualPaths: [folded, canonical],
              ),
            );

        expect(result.items.length, 1);
        // Union of manual and catalog provenance for the one file on disk.
        expect(result.items.single.fromManual, isTrue);
        expect(result.items.single.fromCatalog, isTrue);
        expect(result.items.single.isPermissions, isTrue);
      },
    );

    test('dedup keeps Unicode lookalike paths distinct', () async {
      // A Kelvin sign (U+212A) lowercases to an ASCII k under a full Unicode
      // fold, so a toLowerCase-based dedup key would merge a `.Kiro`-with-
      // Kelvin path into a `.kiro` entry and lose the distinct file.
      final asciiFile = File(p.join(mockHome.path, '.kiro', 'settings.yaml'));
      await asciiFile.create(recursive: true);

      var kelvinFileCreated = true;
      final kelvinFile = File(
        p.join(
          mockHome.path,
          '.\u212a'
              'iro',
          'settings.yaml',
        ),
      );
      try {
        await kelvinFile.create(recursive: true);
      } on FileSystemException {
        // A case-insensitive filesystem folds the Kelvin sign itself, so
        // both spellings resolve to one file and the scenario cannot exist
        // here. It does exist on a case-sensitive filesystem (Linux CI).
        kelvinFileCreated = false;
      }

      final result = await const DiscoveryService(caseInsensitive: true)
          .discoverConfigs(
            DiscoveryRequest(
              normalizedHomePath: mockHome.path,
              manualPaths: [asciiFile.path, kelvinFile.path],
            ),
          );

      expect(result.items.length, kelvinFileCreated ? 2 : 1);
      expect(
        result.items.map((item) => item.filePath).toSet().length,
        result.items.length,
      );
      if (kelvinFileCreated) {
        expect(
          result.items.any((item) => item.filePath == kelvinFile.path),
          isTrue,
        );
      }
    });

    test('an unset override matches the platform behavior exactly', () async {
      final configFile = File(
        p.join(mockHome.path, '.claude', 'settings.json'),
      );
      await configFile.create(recursive: true);

      final canonical = p.normalize(configFile.path);
      final folded = foldPathSegment(canonical, '.CLAUDE');
      // Both spellings must exist for the comparison to be deterministic, and
      // the existence probe is the slow part; guard it deliberately.
      // Both spellings must exist on disk for the merge to be
      // exercised; on a case-sensitive filesystem only the canonical one
      // was created, so the folded manual path was skipped by the exists()
      // guard and this test passed without touching folded dedup at all.
      // ignore: avoid_slow_async_io
      if (!await File(folded).exists()) {
        await File(folded).create(recursive: true);
      }

      Future<List<String>> pathsFor({required bool? explicit}) async {
        final service = explicit == null
            ? const DiscoveryService()
            : DiscoveryService(caseInsensitive: explicit);
        final result = await service.discoverConfigs(
          DiscoveryRequest(
            normalizedHomePath: mockHome.path,
            manualPaths: [canonical, folded],
          ),
        );
        return result.items.map((item) => item.filePath).toList()..sort();
      }

      final unset = await pathsFor(explicit: null);
      final explicitPlatform = await pathsFor(explicit: Platform.isWindows);

      // This is deliberately a tautology at the null-resolution boundary, so
      // it documents the contract rather than pinning behavior. The
      // discriminating coverage is the explicit-override tests above; a
      // case-insensitive filesystem (default macOS APFS) collapses the
      // platform distinction, so no single-runner assertion can separate
      // "resolves to the platform" from "ignores the flag" here.
      expect(unset, explicitPlatform);
    });
  });
}
