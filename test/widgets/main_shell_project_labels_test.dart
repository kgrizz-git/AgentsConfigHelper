import 'dart:io';

import 'package:agents_config_helper/models/discovered_config.dart';
import 'package:agents_config_helper/models/discovery_preferences.dart';
import 'package:agents_config_helper/models/discovery_request.dart';
import 'package:agents_config_helper/models/discovery_result.dart';
import 'package:agents_config_helper/models/tool_config.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:agents_config_helper/screens/main_shell.dart';
import 'package:agents_config_helper/services/backup_service.dart';
import 'package:agents_config_helper/services/config_service.dart';
import 'package:agents_config_helper/services/discovery_preferences_store.dart';
import 'package:agents_config_helper/services/discovery_service.dart';
import 'package:agents_config_helper/state/providers.dart';
import 'package:agents_config_helper/widgets/sidebar_item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

class _LabelDiscoveryService extends DiscoveryService {
  @override
  Future<DiscoveryResult> discoverConfigs(DiscoveryRequest request) async {
    const descriptor = ToolDescriptor(
      id: ToolId.cursor,
      displayName: 'Cursor Agent',
      targets: [],
    );
    DiscoveredConfig item(String filePath) {
      return DiscoveredConfig.fromPath(
        filePath: filePath,
        descriptor: descriptor,
        scope: ConfigLocationScope.project,
        kind: ConfigSourceKind.structuredConfig,
        format: ConfigFormat.jsonc,
        sourceLabel: descriptor.displayName,
        fromCatalog: true,
      );
    }

    return DiscoveryResult(
      items: [
        item('/alpha/very-long-workspace/app/config.json'),
        item('/beta/another-long-workspace/app/config.json'),
      ],
    );
  }
}

class _MixedScopesDiscoveryService extends DiscoveryService {
  @override
  Future<DiscoveryResult> discoverConfigs(DiscoveryRequest request) async {
    const descriptor = ToolDescriptor(
      id: ToolId.cursor,
      displayName: 'Cursor Agent',
      targets: [],
    );
    return DiscoveryResult(
      items: [
        DiscoveredConfig.fromPath(
          filePath: '/alpha/very-long-workspace/app/config.json',
          descriptor: descriptor,
          scope: ConfigLocationScope.project,
          kind: ConfigSourceKind.structuredConfig,
          format: ConfigFormat.jsonc,
          sourceLabel: descriptor.displayName,
          fromCatalog: true,
        ),
        DiscoveredConfig.fromPath(
          filePath: '/alpha/very-long-workspace/app/.claude/settings.json',
          descriptor: const ToolDescriptor(
            id: ToolId.claudeCode,
            displayName: 'Claude Code',
            targets: [],
          ),
          scope: ConfigLocationScope.user,
          kind: ConfigSourceKind.structuredConfig,
          format: ConfigFormat.json,
          sourceLabel: 'Claude Code',
          fromCatalog: true,
        ),
        DiscoveredConfig.fromPath(
          filePath: '/alpha/very-long-workspace/app/manual.json',
          scope: ConfigLocationScope.manual,
          kind: ConfigSourceKind.structuredConfig,
          format: ConfigFormat.json,
          sourceLabel: 'Unknown configuration',
          fromManual: true,
        ),
      ],
    );
  }
}

class _TwoProjectDiscoveryService extends DiscoveryService {
  new({required this.alphaPath, required this.betaPath});

  final String alphaPath;
  final String betaPath;

  @override
  Future<DiscoveryResult> discoverConfigs(DiscoveryRequest request) async {
    const descriptor = ToolDescriptor(
      id: ToolId.cursor,
      displayName: 'Cursor Agent',
      targets: [],
    );
    DiscoveredConfig item(String path, String id) => DiscoveredConfig(
      id: id,
      filePath: path,
      descriptor: descriptor,
      scope: ConfigLocationScope.project,
      kind: ConfigSourceKind.structuredConfig,
      format: ConfigFormat.jsonc,
      sourceLabel: descriptor.displayName,
      fromCatalog: true,
    );
    return DiscoveryResult(
      items: [item(alphaPath, 'alpha-id'), item(betaPath, 'beta-id')],
    );
  }
}

class _SingleProjectDiscoveryService extends DiscoveryService {
  new({required this.filePath, required this.id});

  final String filePath;
  final String id;

  @override
  Future<DiscoveryResult> discoverConfigs(DiscoveryRequest request) async {
    const descriptor = ToolDescriptor(
      id: ToolId.cursor,
      displayName: 'Cursor Agent',
      targets: [],
    );
    return DiscoveryResult(
      items: [
        DiscoveredConfig(
          id: id,
          filePath: filePath,
          descriptor: descriptor,
          scope: ConfigLocationScope.project,
          kind: ConfigSourceKind.structuredConfig,
          format: ConfigFormat.jsonc,
          sourceLabel: descriptor.displayName,
          fromCatalog: true,
        ),
      ],
    );
  }
}

class _StaticRootsStore implements IDiscoveryPreferencesStore {
  new(this.roots, {this.aliases = const {}});

  final List<String> roots;
  final Map<String, String> aliases;

  @override
  Future<DiscoveryPreferencesResult> load() async {
    return DiscoveryPreferencesResult(
      preferences: DiscoveryPreferences(
        projectRoots: roots,
        projectRootAliases: aliases,
      ),
    );
  }

  @override
  Future<void> addManualPath(String path) async {}
  @override
  Future<void> removeManualPath(String path) async {}
  @override
  Future<void> addProjectRoot(String path) async {}
  @override
  Future<void> removeProjectRoot(String path) async {}

  @override
  Future<void> setProjectRootAlias(String rootPath, String? alias) =>
      throw UnsupportedError('setProjectRootAlias is not supported here');
  @override
  Future<void> enableTomlStructuredSave() async {}
  @override
  Future<void> disableTomlStructuredSave() async {}
}

class _LabelPreferencesStore extends _StaticRootsStore {
  new()
    : super(const [
        '/alpha/very-long-workspace/app',
        '/beta/another-long-workspace/app',
      ]);
}

Future<void> _pumpShell(
  WidgetTester tester, {
  required DiscoveryService discovery,
  required IDiscoveryPreferencesStore store,
}) async {
  final configService = ConfigService(
    backupService: BackupService(backupDirectory: Directory.systemTemp),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        configServiceProvider.overrideWithValue(configService),
        discoveryServiceProvider.overrideWithValue(discovery),
        discoveryPreferencesStoreProvider.overrideWithValue(store),
      ],
      child: const MaterialApp(home: MainShell()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders separate distinct root labels from preferences', (
    tester,
  ) async {
    await _pumpShell(
      tester,
      discovery: _LabelDiscoveryService(),
      store: _LabelPreferencesStore(),
    );

    expect(find.text('very-long-workspace/app'), findsOneWidget);
    expect(find.text('another-long-workspace/app'), findsOneWidget);
    expect(find.text('Cursor Agent'), findsNWidgets(2));
    expect(
      find.text('/alpha/very-long-workspace/app/config.json'),
      findsOneWidget,
    );
    expect(
      find.text('/beta/another-long-workspace/app/config.json'),
      findsOneWidget,
    );
  });

  testWidgets('does not prefix user or manual sidebar entries', (tester) async {
    await _pumpShell(
      tester,
      discovery: _MixedScopesDiscoveryService(),
      store: _LabelPreferencesStore(),
    );

    final userRow = find.byWidgetPredicate(
      (widget) => widget is SidebarItem && widget.title == 'Claude Code',
    );
    final manualRow = find.byWidgetPredicate(
      (widget) =>
          widget is SidebarItem && widget.title == 'Unknown configuration',
    );

    expect(userRow, findsOneWidget);
    expect(manualRow, findsOneWidget);
    expect(tester.widget<SidebarItem>(userRow).titlePrefix, isNull);
    expect(tester.widget<SidebarItem>(manualRow).titlePrefix, isNull);
  });

  testWidgets('keeps root labels distinguishable at minimum width', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(210, 600);
    addTearDown(tester.view.reset);

    await _pumpShell(
      tester,
      discovery: _LabelDiscoveryService(),
      store: _LabelPreferencesStore(),
    );

    final firstRoot = find.text('very-long-workspace/app');
    final secondRoot = find.text('another-long-workspace/app');
    expect(firstRoot, findsOneWidget);
    expect(secondRoot, findsOneWidget);
    expect(find.text('Cursor Agent'), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    final firstText = tester.widget<Text>(firstRoot);
    final secondText = tester.widget<Text>(secondRoot);
    expect(firstText.softWrap, isTrue);
    expect(secondText.softWrap, isTrue);
    expect(firstText.maxLines, isNull);
    expect(secondText.maxLines, isNull);
    expect(firstText.overflow, isNull);
    expect(secondText.overflow, isNull);
  });

  testWidgets('selecting a configured row preserves its discovered id', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('ach-labels-select');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final root = p.join(tempDir.path, 'my-root');
    final configPath = p.join(root, '.cursor', 'permissions.json');
    File(configPath)
      ..createSync(recursive: true)
      ..writeAsStringSync('{}');

    await _pumpShell(
      tester,
      discovery: _SingleProjectDiscoveryService(
        filePath: configPath,
        id: 'selection-identity-id',
      ),
      store: _StaticRootsStore([root]),
    );

    await tester.runAsync(() async {
      await tester.tap(find.text('my-root'));
      for (var i = 0; i < 50; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        final activeRows = tester.widgetList<SidebarItem>(
          find.byWidgetPredicate(
            (widget) => widget is SidebarItem && widget.isActive,
          ),
        );
        if (activeRows.isNotEmpty) return;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pump();

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is SidebarItem &&
            widget.isActive &&
            widget.titlePrefix == 'my-root' &&
            widget.subtitle == configPath,
      ),
      findsOneWidget,
    );
  });
  testWidgets('renders the project alias above the tool label', (tester) async {
    await _pumpShell(
      tester,
      discovery: _LabelDiscoveryService(),
      store: _StaticRootsStore(
        const [
          '/alpha/very-long-workspace/app',
          '/beta/another-long-workspace/app',
        ],
        aliases: {p.normalize('/alpha/very-long-workspace/app'): 'acme'},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('acme'), findsOneWidget);
    // Both rows share the same tool label; only the root prefix differs.
    expect(find.text('Cursor Agent'), findsNWidgets(2));
    // The other root keeps its derived label, which escalates one segment
    // because both roots end in 'app'.
    expect(find.text('another-long-workspace/app'), findsOneWidget);
    expect(find.text('very-long-workspace/app'), findsNothing);
  });

  testWidgets('an alias leaves the canonical path as the subtitle', (
    tester,
  ) async {
    await _pumpShell(
      tester,
      discovery: _LabelDiscoveryService(),
      store: _StaticRootsStore(
        const ['/alpha/very-long-workspace/app'],
        aliases: {p.normalize('/alpha/very-long-workspace/app'): 'acme'},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('acme'), findsOneWidget);
    expect(
      find.text('/alpha/very-long-workspace/app/config.json'),
      findsOneWidget,
    );
  });

  testWidgets('selecting an aliased row activates that row, not its sibling', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('ach-alias-select');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final alphaRoot = p.join(tempDir.path, 'alpha-root');
    final betaRoot = p.join(tempDir.path, 'beta-root');
    final alphaPath = p.join(alphaRoot, '.cursor', 'permissions.json');
    final betaPath = p.join(betaRoot, '.cursor', 'permissions.json');
    for (final path in [alphaPath, betaPath]) {
      File(path)
        ..createSync(recursive: true)
        ..writeAsStringSync('{}');
    }

    await _pumpShell(
      tester,
      discovery: _TwoProjectDiscoveryService(
        alphaPath: alphaPath,
        betaPath: betaPath,
      ),
      store: _StaticRootsStore(
        [alphaRoot, betaRoot],
        aliases: {alphaRoot: 'acme'},
      ),
    );

    expect(find.text('acme'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('acme'));
      for (var i = 0; i < 50; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        final activeRows = tester.widgetList<SidebarItem>(
          find.byWidgetPredicate(
            (widget) => widget is SidebarItem && widget.isActive,
          ),
        );
        if (activeRows.isNotEmpty) return;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pump();

    // Exactly one row is active and it is the tapped one. This cannot fully
    // distinguish id-based from label-based activation, because the labels are
    // unique by construction; id identity is covered by the selection-identity
    // test and by the resolver tests.
    final active = tester
        .widgetList<SidebarItem>(
          find.byWidgetPredicate(
            (widget) => widget is SidebarItem && widget.isActive,
          ),
        )
        .toList();
    expect(active, hasLength(1));
    expect(active.single.titlePrefix, 'acme');
    expect(active.single.subtitle, alphaPath);
    expect(active.single.title, 'Cursor Agent');
  });
}
