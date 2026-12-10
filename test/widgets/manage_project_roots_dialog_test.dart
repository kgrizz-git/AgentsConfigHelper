import 'package:agents_config_helper/models/discovered_config.dart';
import 'package:agents_config_helper/models/discovery_preferences.dart';
import 'package:agents_config_helper/models/discovery_request.dart';
import 'package:agents_config_helper/models/discovery_result.dart';
import 'package:agents_config_helper/models/tool_config.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:agents_config_helper/screens/manage_project_roots_dialog.dart';
import 'package:agents_config_helper/services/discovery_preferences_store.dart';
import 'package:agents_config_helper/services/discovery_service.dart';
import 'package:agents_config_helper/state/providers.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// A store that really applies alias writes, so the dialog's write-through path
/// is exercised rather than stubbed.
class _MutableStore implements IDiscoveryPreferencesStore {
  new({
    required this.rootPaths,
    Map<String, String> aliases = const {},
    this.failWrites = false,
  }) : aliases = {...aliases};

  final List<String> rootPaths;
  final Map<String, String> aliases;
  final bool failWrites;
  final List<(String, String?)> writes = [];

  @override
  Future<DiscoveryPreferencesResult> load() async {
    return DiscoveryPreferencesResult(
      preferences: DiscoveryPreferences(
        projectRoots: rootPaths,
        projectRootAliases: Map.unmodifiable(aliases),
      ),
    );
  }

  @override
  Future<void> setProjectRootAlias(String rootPath, String? alias) async {
    writes.add((rootPath, alias));
    if (failWrites) {
      throw StateError('disk full');
    }
    if (alias == null) {
      aliases.remove(rootPath);
    } else {
      aliases[rootPath] = alias;
    }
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
  Future<void> enableTomlStructuredSave() async {}
  @override
  Future<void> disableTomlStructuredSave() async {}
}

/// Always fails, to exercise the dialog's error state.
class _ThrowingDiscoveryService extends DiscoveryService {
  @override
  Future<DiscoveryResult> discoverConfigs(DiscoveryRequest request) async {
    throw StateError('scan failed');
  }
}

/// Succeeds on the first scan and fails afterwards, so a rebuild keeps the
/// previous value while reporting an error.
class _FlakyDiscoveryService extends DiscoveryService {
  new(this.roots);

  final List<String> roots;
  var _calls = 0;

  @override
  Future<DiscoveryResult> discoverConfigs(DiscoveryRequest request) async {
    _calls++;
    if (_calls > 1) throw StateError('scan failed');
    const descriptor = ToolDescriptor(
      id: ToolId.cursor,
      displayName: 'Cursor Agent',
      targets: [],
    );
    return DiscoveryResult(
      items: [
        for (final root in roots)
          DiscoveredConfig.fromPath(
            filePath: '$root/config.json',
            descriptor: descriptor,
            scope: ConfigLocationScope.project,
            kind: ConfigSourceKind.structuredConfig,
            format: ConfigFormat.jsonc,
            sourceLabel: descriptor.displayName,
            fromCatalog: true,
          ),
      ],
      projectRoots: roots,
    );
  }
}

/// Emits one project-scope config per root so discovery state is populated.
class _RootsDiscoveryService extends DiscoveryService {
  new(this.roots);

  final List<String> roots;

  @override
  Future<DiscoveryResult> discoverConfigs(DiscoveryRequest request) async {
    const descriptor = ToolDescriptor(
      id: ToolId.cursor,
      displayName: 'Cursor Agent',
      targets: [],
    );
    return DiscoveryResult(
      items: [
        for (final root in roots)
          DiscoveredConfig.fromPath(
            filePath: '$root/config.json',
            descriptor: descriptor,
            scope: ConfigLocationScope.project,
            kind: ConfigSourceKind.structuredConfig,
            format: ConfigFormat.jsonc,
            sourceLabel: descriptor.displayName,
            fromCatalog: true,
          ),
      ],
      projectRoots: roots,
    );
  }
}

Future<void> _openDialog(
  WidgetTester tester, {
  required IDiscoveryPreferencesStore store,
  required List<String> roots,
  List<String>? removed,
  DiscoveryService? discovery,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        discoveryPreferencesStoreProvider.overrideWithValue(store),
        discoveryServiceProvider.overrideWithValue(
          discovery ?? _RootsDiscoveryService(roots),
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => ManageProjectRootsDialog(
                  onRemove: (path) => removed?.add(path),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  // Normalized once so alias keys match the resolver's normalized lookups on
  // every platform (Windows normalizes to backslashes).
  final rootA = p.normalize('/workspace/alpha');
  final rootB = p.normalize('/workspace/beta');

  testWidgets('lists the alias, the derived label, and the canonical path', (
    tester,
  ) async {
    await _openDialog(
      tester,
      store: _MutableStore(rootPaths: [rootA, rootB], aliases: {rootA: 'acme'}),
      roots: [rootA, rootB],
    );

    expect(find.text('acme'), findsOneWidget);
    expect(find.text('beta'), findsOneWidget);
    expect(find.text(rootA), findsOneWidget);
    expect(find.text(rootB), findsOneWidget);
  });

  testWidgets('renaming writes the alias and refreshes the row', (
    tester,
  ) async {
    final store = _MutableStore(rootPaths: [rootA, rootB]);
    await _openDialog(tester, store: store, roots: [rootA, rootB]);

    await tester.tap(find.byTooltip('Rename project root').first);
    await tester.pumpAndSettle();

    expect(find.text('Project Root Name'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'acme');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(store.writes, [(rootA, 'acme')]);
    expect(find.text('acme'), findsOneWidget);
  });

  testWidgets('Reset clears the alias', (tester) async {
    final store = _MutableStore(
      rootPaths: [rootA, rootB],
      aliases: {rootA: 'acme'},
    );
    await _openDialog(tester, store: store, roots: [rootA, rootB]);

    await tester.tap(find.byTooltip('Rename project root').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    expect(store.writes, [(rootA, null)]);
    expect(find.text('acme'), findsNothing);
    expect(find.text('alpha'), findsOneWidget);
  });

  testWidgets('a duplicate name is rejected without writing', (tester) async {
    final store = _MutableStore(
      rootPaths: [rootA, rootB],
      aliases: {rootB: 'beta-name'},
    );
    await _openDialog(tester, store: store, roots: [rootA, rootB]);

    await tester.tap(find.byTooltip('Rename project root').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'beta-name');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.textContaining('already uses that name'), findsOneWidget);
    expect(store.writes, isEmpty);
  });

  testWidgets("a rename that un-hides another root's name is allowed", (
    tester,
  ) async {
    // /work/alpha holds the alias 'beta', which collides with /work/beta's
    // derived label, so alpha is currently demoted. Renaming beta to 'gamma'
    // makes every label unique and restores alpha's chosen name; that is a
    // repair, not a collision.
    final alpha = p.normalize('/work/alpha');
    final beta = p.normalize('/work/beta');
    final store = _MutableStore(
      rootPaths: [alpha, beta],
      aliases: {alpha: 'beta'},
    );
    await _openDialog(tester, store: store, roots: [alpha, beta]);

    await tester.tap(find.byTooltip('Rename project root').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'gamma');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.textContaining('already uses that name'), findsNothing);
    expect(store.writes, [(beta, 'gamma')]);
    // alpha's alias is visible again, beta shows its new name.
    expect(find.text('beta'), findsOneWidget);
    expect(find.text('gamma'), findsOneWidget);
  });

  testWidgets('an over-long name is rejected without writing', (tester) async {
    final store = _MutableStore(rootPaths: [rootA], aliases: {});
    await _openDialog(tester, store: store, roots: [rootA]);

    await tester.tap(find.byTooltip('Rename project root'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'a' * 61);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.textContaining('60 code points or fewer'), findsOneWidget);
    expect(store.writes, isEmpty);
  });

  testWidgets('rejects control characters including C1', (tester) async {
    final store = _MutableStore(rootPaths: [rootA]);
    await _openDialog(tester, store: store, roots: [rootA]);

    await tester.tap(find.byTooltip('Rename project root'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'a\u0085b');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.textContaining('control characters'), findsOneWidget);
    expect(store.writes, isEmpty);
  });

  testWidgets('measures the limit in code points, not UTF-16 units', (
    tester,
  ) async {
    final store = _MutableStore(rootPaths: [rootA]);
    await _openDialog(tester, store: store, roots: [rootA]);

    final emoji = String.fromCharCode(0x1f600);

    // 60 supplementary-plane code points is 120 UTF-16 units; a unit-based
    // limit would reject it and drift from the store.
    await tester.tap(find.byTooltip('Rename project root'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), emoji * 60);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(store.writes, [(rootA, emoji * 60)]);

    // 61 code points is over the limit.
    await tester.tap(find.byTooltip('Rename project root'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), emoji * 61);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.textContaining('code points or fewer'), findsOneWidget);
    expect(store.writes, hasLength(1));
  });

  testWidgets('the rename control exposes a tap semantic action', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await _openDialog(
        tester,
        store: _MutableStore(rootPaths: [rootA]),
        roots: [rootA],
      );

      final node = tester.getSemantics(
        find.bySemanticsLabel('Rename project root'),
      );

      // Excluding the IconButton's own semantics keeps the announcement
      // single, so this node must carry the tap action itself or the labelled
      // button is inert to assistive technology.
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
    } finally {
      // Guarantees disposal even when an assertion fails.
      handle.dispose();
    }
  });

  testWidgets('a failed write surfaces a message', (tester) async {
    final store = _MutableStore(rootPaths: [rootA], failWrites: true);
    await _openDialog(tester, store: store, roots: [rootA]);

    await tester.tap(find.byTooltip('Rename project root'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'acme');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not save the name'), findsOneWidget);
  });

  testWidgets('the empty state still renders', (tester) async {
    await _openDialog(
      tester,
      store: _MutableStore(rootPaths: const []),
      roots: const [],
    );

    expect(find.text('No project roots configured.'), findsOneWidget);
  });

  testWidgets('a failing scan reports a load error, not an empty list', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          discoveryPreferencesStoreProvider.overrideWithValue(
            _MutableStore(rootPaths: [rootA]),
          ),
          discoveryServiceProvider.overrideWithValue(
            _ThrowingDiscoveryService(),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) =>
                      ManageProjectRootsDialog(onRemove: (_) {}),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Could not load project roots.'), findsOneWidget);
    expect(find.text('No project roots configured.'), findsNothing);
  });

  testWidgets('a failed rebuild after a success still reports the error', (
    tester,
  ) async {
    // Riverpod keeps the previous value across a failed provider rebuild, so
    // hasError and a non-null value coexist. The dialog must show the error,
    // not the stale list.
    final flaky = _FlakyDiscoveryService([rootA]);
    await _openDialog(
      tester,
      store: _MutableStore(rootPaths: [rootA]),
      roots: [rootA],
      discovery: flaky,
    );
    expect(find.text(rootA), findsOneWidget);

    ProviderScope.containerOf(
      tester.element(find.byType(ManageProjectRootsDialog)),
    ).invalidate(discoveryControllerProvider);
    await tester.pumpAndSettle();

    // Assert the premise explicitly: the rebuild failed *and* Riverpod kept the
    // previous value, which is the state the old ordering mishandled.
    final state = ProviderScope.containerOf(
      tester.element(find.byType(ManageProjectRootsDialog)),
    ).read(discoveryControllerProvider);
    expect(state.hasError, isTrue);
    expect(state.value, isNotNull);

    expect(find.text('Could not load project roots.'), findsOneWidget);
    expect(find.text(rootA), findsNothing);
  });

  testWidgets('removal still reports through the callback', (tester) async {
    final removed = <String>[];
    await _openDialog(
      tester,
      store: _MutableStore(rootPaths: [rootA]),
      roots: [rootA],
      removed: removed,
    );

    await tester.tap(find.byTooltip('Remove project root'));
    await tester.pumpAndSettle();

    expect(removed, [rootA]);
  });
}
