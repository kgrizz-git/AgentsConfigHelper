import 'dart:io';

import 'package:agents_config_helper/catalog/tool_descriptor_registry.dart';
import 'package:agents_config_helper/models/tool_config.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('ToolDescriptorRegistry', () {
    test('contains exactly 17 user descriptors in order', () {
      expect(ToolDescriptorRegistry.catalog.length, 17);
      expect(ToolDescriptorRegistry.catalog[0].id, ToolId.claudeCode);
      expect(ToolDescriptorRegistry.catalog[1].id, ToolId.codex);
      expect(ToolDescriptorRegistry.catalog[2].id, ToolId.opencode);
      expect(ToolDescriptorRegistry.catalog[3].id, ToolId.paseo);
      expect(ToolDescriptorRegistry.catalog[4].id, ToolId.cursorIde);
      expect(ToolDescriptorRegistry.catalog[5].id, ToolId.cursor);
      expect(ToolDescriptorRegistry.catalog[6].id, ToolId.kiro);
      expect(ToolDescriptorRegistry.catalog[7].id, ToolId.devin);
      expect(ToolDescriptorRegistry.catalog[8].id, ToolId.antigravityIde);
      expect(ToolDescriptorRegistry.catalog[9].id, ToolId.antigravityApp);
      expect(ToolDescriptorRegistry.catalog[10].id, ToolId.antigravity);
      expect(ToolDescriptorRegistry.catalog[11].id, ToolId.agyAcp);
      expect(ToolDescriptorRegistry.catalog[12].id, ToolId.kilo);
      expect(ToolDescriptorRegistry.catalog[13].id, ToolId.cline);
      expect(ToolDescriptorRegistry.catalog[14].id, ToolId.lmStudio);
      expect(ToolDescriptorRegistry.catalog[15].id, ToolId.copilot);
      expect(ToolDescriptorRegistry.catalog[16].id, ToolId.agentsMd);
    });

    test('project AGENTS.md resolves to the shared descriptor', () {
      const projectRoot = '/root';
      final match = ToolDescriptorRegistry.matchPath(
        p.normalize(p.join(projectRoot, 'AGENTS.md')),
        normalizedProjectRoots: [projectRoot],
      );
      expect(match.descriptor?.id, ToolId.agentsMd);
      expect(match.sourceLabel, 'AGENTS.md (shared)');
      expect(match.kind, ConfigSourceKind.instructionDocument);
    });

    test('matches user target successfully', () {
      const homePath = 'home_test';
      final path = p.normalize(p.join(homePath, '.claude/settings.json'));

      final match = ToolDescriptorRegistry.matchPath(
        path,
        normalizedHomePath: homePath,
      );

      expect(match.descriptor?.id, ToolId.claudeCode);
      expect(match.scope, ConfigLocationScope.user);
      expect(match.format, ConfigFormat.json);
    });

    test(
      'Cursor permissions.json is JSONC while Claude settings stay strict',
      () {
        const homePath = 'home_test';
        final cursor = ToolDescriptorRegistry.matchPath(
          p.normalize(p.join(homePath, '.cursor/permissions.json')),
          normalizedHomePath: homePath,
        );
        expect(cursor.format, ConfigFormat.jsonc);

        final claude = ToolDescriptorRegistry.matchPath(
          p.normalize(p.join(homePath, '.claude/settings.json')),
          normalizedHomePath: homePath,
        );
        expect(claude.format, ConfigFormat.json);

        final devin = ToolDescriptorRegistry.matchPath(
          p.normalize(p.join(homePath, '.config/devin/config.json')),
          normalizedHomePath: homePath,
        );
        expect(devin.format, ConfigFormat.jsonc);

        final cursorSettings = ToolDescriptorRegistry.matchPath(
          p.normalize(p.join(homePath, '.config/Cursor/User/settings.json')),
          normalizedHomePath: homePath,
        );
        expect(cursorSettings.format, ConfigFormat.jsonc);
      },
    );

    test('matches project target successfully', () {
      const projectRoot = 'home_test/project';
      final path = p.normalize(p.join(projectRoot, '.codex/config.toml'));

      final match = ToolDescriptorRegistry.matchPath(
        path,
        normalizedProjectRoots: [projectRoot],
      );

      expect(match.descriptor?.id, ToolId.codex);
      expect(match.scope, ConfigLocationScope.project);
      expect(match.format, ConfigFormat.toml);
    });

    test('falls back to manual unknown for unsupported JSON path', () {
      const path = 'home_test/some_manual_path.json';

      final match = ToolDescriptorRegistry.matchPath(path);

      expect(match.descriptor, isNull);
      expect(match.scope, ConfigLocationScope.manual);
      expect(match.format, ConfigFormat.json);
      expect(match.kind, ConfigSourceKind.structuredConfig);
      expect(match.sourceLabel, 'Unknown configuration');
    });

    test('manual .rules fallback is an instructionDocument', () {
      const path = '/root/.codex/rules/foo.rules';

      // No project roots provided, so it falls back to manual
      final match = ToolDescriptorRegistry.matchPath(path);

      expect(match.descriptor, isNull);
      expect(match.scope, ConfigLocationScope.manual);
      expect(match.format, ConfigFormat.text);
      expect(match.kind, ConfigSourceKind.instructionDocument);
      expect(match.sourceLabel, 'Unknown configuration');
    });

    test('manual .md fallback is an instructionDocument', () {
      const path = '/root/some/docs.md';

      final match = ToolDescriptorRegistry.matchPath(path);

      expect(match.descriptor, isNull);
      expect(match.scope, ConfigLocationScope.manual);
      expect(match.format, ConfigFormat.markdown);
      expect(match.kind, ConfigSourceKind.instructionDocument);
      expect(match.sourceLabel, 'Unknown configuration');
    });

    test('matches glob target successfully', () {
      const projectRoot = '/root';
      final path = p.normalize(p.join(projectRoot, '.cursor/rules/foo.mdc'));

      final match = ToolDescriptorRegistry.matchPath(
        path,
        normalizedProjectRoots: [projectRoot],
      );

      expect(match.descriptor?.id, ToolId.cursor);
      expect(match.scope, ConfigLocationScope.project);
      expect(match.format, ConfigFormat.text);
      expect(
        match.descriptor?.targets
            .firstWhere((t) => t.relativePath == '.cursor/rules/*.mdc')
            .kind,
        ConfigSourceKind.instructionDocument,
      );
    });

    test('does not match glob across path segment boundaries', () {
      const projectRoot = '/root';
      final pattern = p.normalize(p.join(projectRoot, '.cursor/rules/*.mdc'));

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          p.normalize(p.join(projectRoot, '.cursor/rules/archive/notes.mdc')),
        ),
        isFalse,
      );
    });

    test('matches glob within a single path segment', () {
      const projectRoot = '/root';
      final pattern = p.normalize(p.join(projectRoot, '.cursor/rules/*.mdc'));

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          p.normalize(p.join(projectRoot, '.cursor/rules/foo.mdc')),
        ),
        isTrue,
      );
    });

    test('matches Devin glob within a single path segment', () {
      const projectRoot = '/root';
      final pattern = p.normalize(p.join(projectRoot, '.devin/rules/*.md'));

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          p.normalize(p.join(projectRoot, '.devin/rules/feature.md')),
        ),
        isTrue,
      );
    });

    test('matches Codex glob within a single path segment', () {
      const projectRoot = '/root';
      final pattern = p.normalize(p.join(projectRoot, '.codex/rules/*.rules'));

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          p.normalize(p.join(projectRoot, '.codex/rules/linter.rules')),
        ),
        isTrue,
      );
    });
    test('matches Kilo agents glob within a single path segment', () {
      const homePath = 'home_test';
      final pattern = p.normalize(p.join(homePath, '.config/kilo/agents/*.md'));

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          p.normalize(p.join(homePath, '.config/kilo/agents/researcher.md')),
        ),
        isTrue,
      );
    });

    test('matches Cline rules glob within a single path segment', () {
      const projectRoot = '/root';
      final pattern = p.normalize(p.join(projectRoot, '.cline/rules/*.md'));

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          p.normalize(p.join(projectRoot, '.cline/rules/coding.md')),
        ),
        isTrue,
      );
    });

    test('matches LM Studio nested publisher/model glob path', () {
      const homePath = 'home_test';
      final pattern = p.normalize(
        p.join(homePath, '.lmstudio/hub/models/*/*/model.yaml'),
      );

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          p.normalize(
            p.join(
              homePath,
              '.lmstudio/hub/models/bytedance/seed-oss-36b/model.yaml',
            ),
          ),
        ),
        isTrue,
      );

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          p.normalize(
            p.join(
              homePath,
              '.lmstudio/hub/models/llama-3-8b-instruct/model.yaml',
            ),
          ),
        ),
        isFalse,
      );

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          p.normalize(
            p.join(
              homePath,
              '.lmstudio/hub/models/bytedance/seed-oss-36b/v1/model.yaml',
            ),
          ),
        ),
        isFalse,
      );
    });

    test('matches Cline .clinerules directory entries', () {
      const projectRoot = '/root';
      final pattern = p.normalize(p.join(projectRoot, '.clinerules/*.md'));

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          p.normalize(p.join(projectRoot, '.clinerules/01-coding.md')),
        ),
        isTrue,
      );
    });

    test('matches Copilot nested ** instructions glob', () {
      const homePath = 'home_test';
      final pattern = p.normalize(
        p.join(homePath, '.copilot/instructions/**/*.instructions.md'),
      );

      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          p.normalize(
            p.join(
              homePath,
              '.copilot/instructions/style/code.instructions.md',
            ),
          ),
        ),
        isTrue,
      );
      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          p.normalize(
            p.join(homePath, '.copilot/instructions/code.instructions.md'),
          ),
        ),
        isTrue,
      );
    });

    test('matches ** glob when actual path uses Windows separators', () {
      // Patterns from path.join may use `\`; discovery also feeds `\` paths
      // on Windows after normalize. Matching must canonicalize both sides.
      const pattern =
          r'C:\Users\home_test\.copilot\instructions\**\*.instructions.md';
      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          r'C:\Users\home_test\.copilot\instructions\style\code.instructions.md',
        ),
        isTrue,
      );
      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          r'C:\Users\home_test\.copilot\instructions\code.instructions.md',
        ),
        isTrue,
      );
      expect(
        ToolDescriptorRegistry.isMatch(
          pattern,
          r'C:\Users\home_test\.copilot\other\code.instructions.md',
        ),
        isFalse,
      );
    });

    test('matches Copilot settings.json targets', () {
      const homePath = 'home_test';
      const projectRoot = '/root';

      expect(
        ToolDescriptorRegistry.matchPath(
          p.normalize(p.join(homePath, '.copilot/settings.json')),
          normalizedHomePath: homePath,
        ).descriptor?.id,
        ToolId.copilot,
      );
      expect(
        ToolDescriptorRegistry.matchPath(
          p.normalize(p.join(projectRoot, '.github/copilot/settings.json')),
          normalizedProjectRoots: [projectRoot],
        ).descriptor?.id,
        ToolId.copilot,
      );
      expect(
        ToolDescriptorRegistry.matchPath(
          p.normalize(
            p.join(projectRoot, '.github/copilot/settings.local.json'),
          ),
          normalizedProjectRoots: [projectRoot],
        ).descriptor?.id,
        ToolId.copilot,
      );
    });

    test('matches Copilot settings under COPILOT_HOME override', () {
      const homePath = 'home_test';
      const copilotHome = 'custom_copilot_home';

      expect(
        ToolDescriptorRegistry.matchPath(
          p.normalize(p.join(copilotHome, 'settings.json')),
          normalizedHomePath: homePath,
          normalizedCopilotHomePath: copilotHome,
        ).descriptor?.id,
        ToolId.copilot,
      );
      expect(
        ToolDescriptorRegistry.matchPath(
          p.normalize(p.join(homePath, '.copilot/settings.json')),
          normalizedHomePath: homePath,
          normalizedCopilotHomePath: copilotHome,
        ).descriptor,
        isNull,
      );
      expect(
        ToolDescriptorRegistry.matchPath(
          p.normalize(p.join(copilotHome, 'settings.json')),
          normalizedCopilotHomePath: copilotHome,
        ).descriptor?.id,
        ToolId.copilot,
      );
    });

    test('skips Cline Rules fallback match when disabled', () {
      const homePath = 'home_test';
      final fallback = p.normalize(p.join(homePath, 'Cline/Rules/legacy.md'));

      expect(
        ToolDescriptorRegistry.matchPath(
          fallback,
          normalizedHomePath: homePath,
        ).descriptor?.id,
        ToolId.cline,
      );
      expect(
        ToolDescriptorRegistry.matchPath(
          fallback,
          normalizedHomePath: homePath,
          enableClineRulesFallback: false,
        ).descriptor,
        isNull,
      );
    });

    test('nested glob path falls back to manual unknown', () {
      const projectRoot = '/root';
      final path = p.normalize(
        p.join(projectRoot, '.cursor/rules/archive/notes.mdc'),
      );

      final match = ToolDescriptorRegistry.matchPath(
        path,
        normalizedProjectRoots: [projectRoot],
      );

      expect(match.descriptor, isNull);
      expect(match.scope, ConfigLocationScope.manual);
      expect(match.format, ConfigFormat.text);
      expect(match.kind, ConfigSourceKind.instructionDocument);
      expect(match.sourceLabel, 'Unknown configuration');
    });

    test('throws ValidationException for unsupported extensions', () {
      const path = 'home_test/some_manual_path.bin';

      expect(
        () => ToolDescriptorRegistry.matchPath(path),
        throwsA(isA<ValidationException>()),
      );
    });

    test('display names are documented in supported-tools.md', () {
      final doc = File('docs/supported-tools.md').readAsStringSync();

      for (final descriptor in ToolDescriptorRegistry.catalog) {
        expect(
          doc.contains(descriptor.displayName),
          isTrue,
          reason:
              '${descriptor.displayName} is missing from '
              'docs/supported-tools.md',
        );
      }
    });

    test('tool H2 headings in supported-tools.md are unique', () {
      // Guards against duplicated sections (e.g. deferred + first-class
      // copies of the same tool) that a simple contains() check would miss.
      final lines = File('docs/supported-tools.md').readAsLinesSync();
      final h2Counts = <String, int>{};
      for (final line in lines) {
        if (line.startsWith('## ') && !line.startsWith('### ')) {
          h2Counts.update(line, (c) => c + 1, ifAbsent: () => 1);
        }
      }
      final duplicates = h2Counts.entries
          .where((e) => e.value > 1)
          .map((e) => '${e.key} (x${e.value})')
          .toList();
      expect(duplicates, isEmpty, reason: duplicates.join(', '));
    });

    test('annotates platform-specific user targets', () {
      ConfigTarget targetFor(ToolId id, String relativePath) {
        final descriptor = ToolDescriptorRegistry.getById(id)!;
        return descriptor.targets.firstWhere(
          (t) => t.relativePath == relativePath,
        );
      }

      expect(
        targetFor(
          ToolId.copilot,
          '.config/github-copilot/intellij/global-copilot-instructions.md',
        ).platform,
        ConfigPlatform.macOS,
      );
      expect(
        targetFor(
          ToolId.copilot,
          'AppData/Local/github-copilot/intellij/'
          'global-copilot-instructions.md',
        ).platform,
        ConfigPlatform.windows,
      );
      expect(
        targetFor(
          ToolId.cursorIde,
          'Library/Application Support/Cursor/User/settings.json',
        ).platform,
        ConfigPlatform.macOS,
      );
      expect(
        targetFor(
          ToolId.cursorIde,
          '.config/Cursor/User/settings.json',
        ).platform,
        ConfigPlatform.linux,
      );
      expect(
        targetFor(
          ToolId.cursorIde,
          'AppData/Roaming/Cursor/User/settings.json',
        ).platform,
        ConfigPlatform.windows,
      );
    });

    test('project-scope targets default to any platform', () {
      for (final descriptor in ToolDescriptorRegistry.catalog) {
        for (final target in descriptor.targets) {
          if (target.scope == ConfigLocationScope.project) {
            expect(
              target.platform,
              ConfigPlatform.any,
              reason:
                  '${descriptor.id.name} ${target.relativePath} should not be '
                  'platform-specific',
            );
          }
        }
      }
    });

    test('Kilo alternates are optional and primaries are not', () {
      final kilo = ToolDescriptorRegistry.getById(ToolId.kilo)!;
      ConfigTarget target(String relativePath) =>
          kilo.targets.firstWhere((t) => t.relativePath == relativePath);

      expect(target('.config/kilo/kilo.jsonc').optional, isFalse);
      expect(target('.config/kilo/kilo.json').optional, isTrue);
      expect(
        kilo.targets.any((t) => t.relativePath == '.config/kilo/models.json'),
        isFalse,
        reason:
            'Kilo model catalog is a cache (~/.cache/kilo/models.json), '
            'not a config target',
      );
      expect(target('kilo.jsonc').optional, isFalse);
      expect(target('kilo.json').optional, isTrue);
      expect(target('.kilo/kilo.jsonc').optional, isTrue);
      expect(target('.kilo/kilo.json').optional, isTrue);
    });

    test('Copilot config.json is expected managed state, not optional', () {
      final copilot = ToolDescriptorRegistry.getById(ToolId.copilot)!;
      expect(
        copilot.targets
            .firstWhere((t) => t.relativePath == '.copilot/config.json')
            .optional,
        isFalse,
      );
    });

    test('marks only dedicated permission targets', () {
      final marked = <String>[
        for (final descriptor in ToolDescriptorRegistry.catalog)
          for (final target in descriptor.targets)
            if (target.isPermissions)
              [
                descriptor.id.name,
                target.scope.name,
                target.relativePath,
              ].join(':'),
      ];

      expect(
        marked,
        unorderedEquals([
          'cursor:user:.cursor/permissions.json',
          'cursor:project:.cursor/permissions.json',
          'kiro:user:.kiro/settings/permissions.yaml',
        ]),
      );

      for (final descriptor in ToolDescriptorRegistry.catalog) {
        for (final target in descriptor.targets) {
          if (!target.isPermissions) continue;
          expect(target.kind, ConfigSourceKind.structuredConfig);
          expect(
            target.format,
            isNot(anyOf(ConfigFormat.markdown, ConfigFormat.text)),
          );
        }
      }
    });

    test('matchPath carries permission evidence from catalog targets', () {
      const homePath = 'home_test';
      const projectRoot = 'home_test/project';

      final cursorUser = ToolDescriptorRegistry.matchPath(
        p.normalize(p.join(homePath, '.cursor/permissions.json')),
        normalizedHomePath: homePath,
      );
      expect(cursorUser.isPermissions, isTrue);

      final cursorProject = ToolDescriptorRegistry.matchPath(
        p.normalize(p.join(projectRoot, '.cursor/permissions.json')),
        normalizedProjectRoots: [projectRoot],
      );
      expect(cursorProject.isPermissions, isTrue);

      final kiroUser = ToolDescriptorRegistry.matchPath(
        p.normalize(p.join(homePath, '.kiro/settings/permissions.yaml')),
        normalizedHomePath: homePath,
      );
      expect(kiroUser.isPermissions, isTrue);

      final unmatched = ToolDescriptorRegistry.matchPath(
        p.normalize(p.join(homePath, 'manual/permissions.json')),
        normalizedHomePath: homePath,
      );
      expect(unmatched.isPermissions, isFalse);

      expect(
        () => ToolDescriptorRegistry.matchPath(
          p.normalize(p.join(homePath, '.cursor/permissions.json.bak')),
          normalizedHomePath: homePath,
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}
