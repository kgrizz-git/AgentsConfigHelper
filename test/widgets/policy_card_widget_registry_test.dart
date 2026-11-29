import 'package:agents_config_helper/schemas/claude_code_permissions.dart';
import 'package:agents_config_helper/schemas/codex_permissions.dart';
import 'package:agents_config_helper/schemas/cursor_permissions.dart';
import 'package:agents_config_helper/schemas/kiro_permissions.dart';
import 'package:agents_config_helper/schemas/opencode_permissions.dart';
import 'package:agents_config_helper/schemas/policy_card.dart';
import 'package:agents_config_helper/schemas/policy_card_registry.dart';
import 'package:agents_config_helper/widgets/claude_code_permissions_card.dart';
import 'package:agents_config_helper/widgets/codex_permissions_card.dart';
import 'package:agents_config_helper/widgets/cursor_permissions_card.dart';
import 'package:agents_config_helper/widgets/kiro_permissions_card.dart';
import 'package:agents_config_helper/widgets/opencode_permissions_card.dart';
import 'package:agents_config_helper/widgets/policy_card_widget_registry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _OtherPresentation extends PolicyCardPresentation {
  const new();

  @override
  List<Object?> get props => [];
}

void main() {
  ClaudeCodePermissionsPresentation claudePresentation() {
    return ClaudeCodePermissionsPresentation(
      defaultMode: 'default',
      allow: const ['Read(./fixtures/**)'],
      ask: const [],
      deny: const [],
      hasConfiguredPolicy: true,
      hasUnclassifiedSettings: false,
    );
  }

  CursorPermissionsPresentation cursorPresentation() {
    return CursorPermissionsPresentation(
      mcpAllowlist: const ['github:*'],
      terminalAllowlist: null,
      allowInstructions: null,
      blockInstructions: null,
      hasUnclassifiedSettings: false,
    );
  }

  OpencodePermissionsPresentation opencodePresentation() {
    return OpencodePermissionsPresentation(
      globalAction: 'allow',
      tools: const {},
      hasConfiguredPermission: true,
    );
  }

  CodexPermissionsPresentation codexPresentation() {
    return CodexPermissionsPresentation(
      sandboxMode: 'workspace-write',
      hasSandboxWorkspaceWriteTable: false,
      hasConfiguredPermissions: true,
    );
  }

  KiroPermissionsPresentation kiroPresentation() {
    return KiroPermissionsPresentation(
      rules: [
        KiroPermissionRule(capability: 'shell', effect: 'allow'),
      ],
      hasUnclassifiedSettings: false,
    );
  }

  group('PolicyCardWidgetRegistry', () {
    testWidgets('maps a known adapterId to the Claude card', (tester) async {
      final selection = PolicyCardSelection(
        adapterId: ClaudeCodePermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
        presentation: claudePresentation(),
      );

      final card = PolicyCardWidgetRegistry.shared.buildCard(selection);

      expect(card, isA<ClaudeCodePermissionsCard>());
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: card)));
      expect(find.text('Claude Code permissions'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('maps a known adapterId to the Cursor card', (tester) async {
      final selection = PolicyCardSelection(
        adapterId: CursorPermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
        presentation: cursorPresentation(),
      );

      final card = PolicyCardWidgetRegistry.shared.buildCard(selection);

      expect(card, isA<CursorPermissionsCard>());
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: card)));
      expect(find.text('Cursor Agent permissions'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('returns null when the Cursor builder receives a wrong-type '
        'presentation', () {
      const selection = PolicyCardSelection(
        adapterId: CursorPermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
        presentation: _OtherPresentation(),
      );

      expect(PolicyCardWidgetRegistry.shared.buildCard(selection), isNull);
    });

    testWidgets('maps a known adapterId to the Opencode card', (tester) async {
      final selection = PolicyCardSelection(
        adapterId: OpencodePermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
        presentation: opencodePresentation(),
      );

      final card = PolicyCardWidgetRegistry.shared.buildCard(selection);

      expect(card, isA<OpencodePermissionsCard>());
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: card)));
      expect(find.text('Opencode permissions'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('returns null when the Opencode builder receives a wrong-type '
        'presentation', () {
      const selection = PolicyCardSelection(
        adapterId: OpencodePermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
        presentation: _OtherPresentation(),
      );

      expect(PolicyCardWidgetRegistry.shared.buildCard(selection), isNull);
    });

    test('returns null for an available Opencode selection with a null '
        'presentation without throwing', () {
      const selection = PolicyCardSelection(
        adapterId: OpencodePermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
      );

      expect(PolicyCardWidgetRegistry.shared.buildCard(selection), isNull);
    });

    test('returns null for an available Cursor selection with a null '
        'presentation without throwing', () {
      const selection = PolicyCardSelection(
        adapterId: CursorPermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
      );

      expect(PolicyCardWidgetRegistry.shared.buildCard(selection), isNull);
    });

    testWidgets('maps a known adapterId to the Codex card', (tester) async {
      final selection = PolicyCardSelection(
        adapterId: CodexPermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
        presentation: codexPresentation(),
      );

      final card = PolicyCardWidgetRegistry.shared.buildCard(selection);

      expect(card, isA<CodexPermissionsCard>());
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: card)));
      expect(find.text('Codex permissions'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('returns null when the Codex builder receives a wrong-type '
        'presentation', () {
      const selection = PolicyCardSelection(
        adapterId: CodexPermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
        presentation: _OtherPresentation(),
      );

      expect(PolicyCardWidgetRegistry.shared.buildCard(selection), isNull);
    });

    test('returns null for an available Codex selection with a null '
        'presentation without throwing', () {
      const selection = PolicyCardSelection(
        adapterId: CodexPermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
      );

      expect(PolicyCardWidgetRegistry.shared.buildCard(selection), isNull);
    });

    testWidgets('maps a known adapterId to the Kiro card', (tester) async {
      final selection = PolicyCardSelection(
        adapterId: KiroPermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
        presentation: kiroPresentation(),
      );

      final card = PolicyCardWidgetRegistry.shared.buildCard(selection);

      expect(card, isA<KiroPermissionsCard>());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: card),
          ),
        ),
      );
      expect(find.text('Kiro permissions'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('returns null when the Kiro builder receives a wrong-type '
        'presentation', () {
      const selection = PolicyCardSelection(
        adapterId: KiroPermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
        presentation: _OtherPresentation(),
      );

      expect(PolicyCardWidgetRegistry.shared.buildCard(selection), isNull);
    });

    test('returns null for an available Kiro selection with a null '
        'presentation without throwing', () {
      const selection = PolicyCardSelection(
        adapterId: KiroPermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
      );

      expect(PolicyCardWidgetRegistry.shared.buildCard(selection), isNull);
    });

    test('returns null for an unknown adapterId without throwing', () {
      final selection = PolicyCardSelection(
        adapterId: 'unknown.adapter',
        status: PolicyCardStatus.available,
        presentation: claudePresentation(),
      );

      expect(PolicyCardWidgetRegistry.shared.buildCard(selection), isNull);
    });

    test('returns null for a non-available selection without throwing', () {
      const unsupported = PolicyCardSelection(
        adapterId: ClaudeCodePermissionsAdapter.adapterId,
        status: PolicyCardStatus.unsupported,
        unsupportedReason: 'not supported here',
      );
      const notApplicable = PolicyCardSelection(
        adapterId: PolicyCardRegistry.noAdapterId,
        status: PolicyCardStatus.notApplicable,
      );

      expect(
        PolicyCardWidgetRegistry.shared.buildCard(unsupported),
        isNull,
      );
      expect(
        PolicyCardWidgetRegistry.shared.buildCard(notApplicable),
        isNull,
      );
    });

    test(
      'returns null for an available selection with a null presentation '
      'without throwing',
      () {
        const selection = PolicyCardSelection(
          adapterId: ClaudeCodePermissionsAdapter.adapterId,
          status: PolicyCardStatus.available,
        );

        expect(
          PolicyCardWidgetRegistry.shared.buildCard(selection),
          isNull,
        );
      },
    );

    test('returns null when the Claude builder receives a wrong-type '
        'presentation', () {
      const selection = PolicyCardSelection(
        adapterId: ClaudeCodePermissionsAdapter.adapterId,
        status: PolicyCardStatus.available,
        presentation: _OtherPresentation(),
      );

      expect(PolicyCardWidgetRegistry.shared.buildCard(selection), isNull);
    });
  });
}
