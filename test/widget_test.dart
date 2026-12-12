// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:io';

import 'package:agents_config_helper/main.dart';
import 'package:agents_config_helper/screens/main_shell.dart';
import 'package:agents_config_helper/services/backup_service.dart';
import 'package:agents_config_helper/services/config_service.dart';
import 'package:agents_config_helper/state/providers.dart';
import 'package:agents_config_helper/widgets/config_editor.dart';
import 'package:agents_config_helper/widgets/sidebar_item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'testing/shell_fakes.dart';

void main() {
  testWidgets('shows startup errors instead of a blank app window', (
    tester,
  ) async {
    await tester.pumpWidget(
      StartupErrorApp(error: ArgumentError('Unexpected staging marker')),
    );

    expect(find.textContaining('could not start'), findsOneWidget);
    expect(find.textContaining('Unexpected staging marker'), findsOneWidget);
  });

  testWidgets('MainShell renders sidebar and content area', (tester) async {
    final configService = ConfigService(
      backupService: BackupService(backupDirectory: Directory.systemTemp),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(FakeDiscoveryService()),
          discoveryPreferencesStoreProvider.overrideWithValue(
            FakePreferencesStore(),
          ),
        ],
        child: const AgentsConfigHelperApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Agents Config'), findsOneWidget);
    expect(find.text('Claude Code'), findsOneWidget);
  });

  testWidgets('shows the persistent test-root mode banner', (tester) async {
    final configService = ConfigService(
      backupService: BackupService(backupDirectory: Directory.systemTemp),
    );
    const testRoot = '/tmp/agents-config-helper-test-root';

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(FakeDiscoveryService()),
          discoveryPreferencesStoreProvider.overrideWithValue(
            FakePreferencesStore(),
          ),
          testRootPathProvider.overrideWithValue(testRoot),
        ],
        child: const AgentsConfigHelperApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TEST ROOT MODE — $testRoot'), findsOneWidget);
  });

  testWidgets('renders warnings alongside discovered configs', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final configService = ConfigService(
      backupService: BackupService(backupDirectory: Directory.systemTemp),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(WarningDiscoveryService()),
          discoveryPreferencesStoreProvider.overrideWithValue(
            FakePreferencesStore(),
          ),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    // The warning must render even though a config was discovered.
    expect(find.text('Claude Code'), findsOneWidget);
    expect(find.text('Manual path does not exist.'), findsOneWidget);
  });

  testWidgets('confirms before discarding edits to load another config', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final configService = FakeConfigService(
      BackupService(backupDirectory: Directory.systemTemp),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(FakeDiscoveryService()),
          discoveryPreferencesStoreProvider.overrideWithValue(
            FakePreferencesStore(),
          ),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Claude Code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Item').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'unsaved rule');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cursor'));
    await tester.pumpAndSettle();
    expect(find.text('Discard unsaved changes?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('unsaved rule'), findsOneWidget);

    await tester.tap(find.text('Cursor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard & Load'));
    await tester.pumpAndSettle();
    expect(find.text('Cursor'), findsNWidgets(2));
  });

  testWidgets('adds a manual config path via the sidebar "+" menu', (
    tester,
  ) async {
    final configService = ConfigService(
      backupService: BackupService(backupDirectory: Directory.systemTemp),
    );
    final prefsStore = FakePreferencesStore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(FakeDiscoveryService()),
          discoveryPreferencesStoreProvider.overrideWithValue(prefsStore),
          homeDirectoryResolverProvider.overrideWithValue(
            () => '/tmp/fake-home',
          ),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Manual Config Path'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField),
      '/tmp/fake-home/custom.json',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(prefsStore.addedManualPaths, equals(['/tmp/fake-home/custom.json']));
  });

  testWidgets('adds a project root via the sidebar "+" menu', (tester) async {
    final configService = ConfigService(
      backupService: BackupService(backupDirectory: Directory.systemTemp),
    );
    final prefsStore = FakePreferencesStore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(FakeDiscoveryService()),
          discoveryPreferencesStoreProvider.overrideWithValue(prefsStore),
          homeDirectoryResolverProvider.overrideWithValue(
            () => '/tmp/fake-home',
          ),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Project Root'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '/workspace/my-project');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(prefsStore.addedProjectRoots, equals(['/workspace/my-project']));
  });

  testWidgets('shows Open Backups Folder in the add menu', (tester) async {
    final configService = ConfigService(
      backupService: BackupService(backupDirectory: Directory.systemTemp),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(FakeDiscoveryService()),
          discoveryPreferencesStoreProvider.overrideWithValue(
            FakePreferencesStore(),
          ),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.text('Open Backups Folder'), findsOneWidget);
  });

  testWidgets('removes a project root via the "Manage Project Roots" dialog', (
    tester,
  ) async {
    final configService = ConfigService(
      backupService: BackupService(backupDirectory: Directory.systemTemp),
    );
    final prefsStore = FakePreferencesStore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(FakeDiscoveryService()),
          discoveryPreferencesStoreProvider.overrideWithValue(prefsStore),
          homeDirectoryResolverProvider.overrideWithValue(
            () => '/tmp/fake-home',
          ),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    // First add a project root so there's something to remove.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Project Root'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '/workspace/my-project');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(prefsStore.addedProjectRoots, equals(['/workspace/my-project']));

    // Open the manage dialog.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage Project Roots'));
    await tester.pumpAndSettle();

    // Verify the root is listed.
    expect(find.text('/workspace/my-project'), findsOneWidget);
    expect(find.byTooltip('Remove project root'), findsOneWidget);

    // Tap the remove button next to the root.
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // Verify removeProjectRoot was called.
    expect(prefsStore.removedProjectRoots, equals(['/workspace/my-project']));
  });

  testWidgets('a refused project-root removal reports the error', (
    tester,
  ) async {
    final configService = ConfigService(
      backupService: BackupService(backupDirectory: Directory.systemTemp),
    );
    final prefsStore = FakePreferencesStore(
      removeRootError: Exception('preferences unreadable'),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(FakeDiscoveryService()),
          discoveryPreferencesStoreProvider.overrideWithValue(prefsStore),
          homeDirectoryResolverProvider.overrideWithValue(
            () => '/tmp/fake-home',
          ),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    // Add it through the UI so the controller's root list is populated.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Project Root'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '/workspace/my-project');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(prefsStore.addedProjectRoots, equals(['/workspace/my-project']));

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage Project Roots'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // The store refused; the user must see that instead of a silent no-op.
    expect(
      find.textContaining('Could not remove project root'),
      findsOneWidget,
    );
    expect(prefsStore.removedProjectRoots, isEmpty);
  });

  testWidgets('empty config loads into normal editor, not recovery dialog', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final configService = EmptyConfigService(
      BackupService(backupDirectory: Directory.systemTemp),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(FakeDiscoveryService()),
          discoveryPreferencesStoreProvider.overrideWithValue(
            FakePreferencesStore(),
          ),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Claude Code'));
    await tester.pumpAndSettle();

    // Should NOT show recovery dialog.
    expect(find.text('Configuration could not be loaded'), findsNothing);
    // Should show the normal editor area (not an error).
    expect(find.text('No configuration selected'), findsNothing);
  });

  testWidgets(
    'removal dialog shows "Discard & Remove" for dirty manual config',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final configService = FakeConfigService(
        BackupService(backupDirectory: Directory.systemTemp),
      );
      final prefsStore = DelayedPreferencesStore(['/tmp/manual-config.json']);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            configServiceProvider.overrideWithValue(configService),
            discoveryServiceProvider.overrideWithValue(
              FakeDiscoveryService(includeManualPaths: true),
            ),
            discoveryPreferencesStoreProvider.overrideWithValue(prefsStore),
          ],
          child: const MaterialApp(home: MainShell()),
        ),
      );
      await tester.pumpAndSettle();

      // Load the manual config and make it dirty.
      await tester.tap(find.text('Manual Config'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Item').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(1), 'unsaved rule');
      await tester.pumpAndSettle();

      // Tap the remove button on the manual sidebar item.
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // The dialog must appear with removal-specific copy.
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      expect(find.text('Discard & Remove'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      // Cancel preserves the editor.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('unsaved rule'), findsOneWidget);

      // Re-open and confirm, then let the removal finish.
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard & Remove'));
      prefsStore.removeCompleter.complete();
      await tester.pumpAndSettle();

      // Editor cleared once the removal succeeded — no stale state.
      expect(find.text('No configuration selected'), findsOneWidget);
    },
  );

  testWidgets('a failed manual removal keeps the draft and the row', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final configService = FakeConfigService(
      BackupService(backupDirectory: Directory.systemTemp),
    );
    final prefsStore = DelayedPreferencesStore([
      '/tmp/manual-config.json',
    ], removeError: Exception('disk error'));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(
            FakeDiscoveryService(includeManualPaths: true),
          ),
          discoveryPreferencesStoreProvider.overrideWithValue(prefsStore),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    // Load the manual config and make it dirty so removal clears selection.
    await tester.tap(find.text('Manual Config'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Item').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'unsaved rule');
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard & Remove'));
    // Render a frame while the removal is still in flight: the editor must
    // still own its draft at this point.
    await tester.pump();
    expect(find.text('unsaved rule'), findsOneWidget);
    expect(find.text('No configuration selected'), findsNothing);

    prefsStore.removeCompleter.complete();
    await tester.pumpAndSettle();

    // The removal failed, so the draft survives untouched and the row stays
    // selected; clearing the editor before the result arrived would lose both.
    expect(find.textContaining('Could not remove path'), findsOneWidget);
    expect(find.text('unsaved rule'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is SidebarItem && widget.isActive,
      ),
      findsOneWidget,
    );
  });

  testWidgets('a non-active removal cannot release an active removal hold', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final configService = FakeConfigService(
      BackupService(backupDirectory: Directory.systemTemp),
    );
    // Normalized so the fixtures, gate keys, removal arguments, and row
    // finders agree on Windows as well as POSIX.
    final rootA = p.normalize('/tmp/a.json');
    final rootB = p.normalize('/tmp/b.json');
    final prefsStore = DelayedPreferencesStore([rootA, rootB]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(
            FakeDiscoveryService(includeManualPaths: true),
          ),
          discoveryPreferencesStoreProvider.overrideWithValue(prefsStore),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    Finder removeFor(String path) => find.descendant(
      of: find.ancestor(
        of: find.text(path),
        matching: find.byType(SidebarItem),
      ),
      matching: find.byIcon(Icons.close),
    );
    final absorbedEditor = find.byWidgetPredicate(
      (widget) =>
          widget is AbsorbPointer &&
          widget.absorbing &&
          widget.child is ConfigEditor,
    );

    // Register the gates before any removal starts, so each removal awaits
    // its own path instead of the shared default completer.
    final aGate = prefsStore.completerFor(rootA);
    final bGate = prefsStore.completerFor(rootB);

    // Make A the active config and start removing it.
    await tester.tap(find.text('Manual Config').first);
    await tester.pumpAndSettle();
    await tester.tap(removeFor(rootA));
    await tester.pump();
    expect(absorbedEditor, findsOneWidget);

    // Remove the other manual row while A's removal is still pending, then
    // let that unrelated removal finish first.
    await tester.tap(removeFor(rootB));
    await tester.pump();
    bGate.complete();
    await tester.pump();
    await tester.pump();

    // B never took the hold, so releasing it must not re-enable the editor
    // while A is still in flight.
    expect(absorbedEditor, findsOneWidget);

    aGate.complete();
    await tester.pumpAndSettle();
    expect(find.text('No configuration selected'), findsOneWidget);
  });

  testWidgets('a pending removal only freezes the config it belongs to', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final configService = FakeConfigService(
      BackupService(backupDirectory: Directory.systemTemp),
    );
    final rootA = p.normalize('/tmp/a.json');
    final rootB = p.normalize('/tmp/b.json');
    final prefsStore = DelayedPreferencesStore([rootA, rootB]);
    final aGate = prefsStore.completerFor(rootA);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(
            FakeDiscoveryService(includeManualPaths: true),
          ),
          discoveryPreferencesStoreProvider.overrideWithValue(prefsStore),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    final absorbedEditor = find.byWidgetPredicate(
      (widget) =>
          widget is AbsorbPointer &&
          widget.absorbing &&
          widget.child is ConfigEditor,
    );

    // Start removing A while it is the displayed config.
    await tester.tap(find.text(rootA));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text(rootA),
          matching: find.byType(SidebarItem),
        ),
        matching: find.byIcon(Icons.close),
      ),
    );
    await tester.pump();
    expect(absorbedEditor, findsOneWidget);

    // Open B while A's removal is still pending: B is a different config, so
    // its editor must stay usable.
    await tester.tap(find.text(rootB));
    await tester.pumpAndSettle();
    expect(find.text('No configuration selected'), findsNothing);
    expect(absorbedEditor, findsNothing);

    aGate.complete();
    await tester.pumpAndSettle();

    // A's completion must not close the config the user moved to.
    expect(find.text('No configuration selected'), findsNothing);
    expect(find.byType(ConfigEditor), findsOneWidget);
  });

  testWidgets('removal keeps the draft until it succeeds', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final configService = FakeConfigService(
      BackupService(backupDirectory: Directory.systemTemp),
    );
    final prefsStore = DelayedPreferencesStore(['/tmp/manual-config.json']);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          configServiceProvider.overrideWithValue(configService),
          discoveryServiceProvider.overrideWithValue(
            FakeDiscoveryService(includeManualPaths: true),
          ),
          discoveryPreferencesStoreProvider.overrideWithValue(prefsStore),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    // Load the manual config and make it dirty.
    await tester.tap(find.text('Manual Config'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Item').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'unsaved rule');
    await tester.pumpAndSettle();

    // Open removal dialog and confirm.
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard & Remove'));
    await tester.pumpAndSettle();

    // While the write is in flight the editor stays mounted with its draft,
    // but inert, so the draft cannot be typed away or saved mid-removal.
    expect(find.text('No configuration selected'), findsNothing);
    expect(find.text('unsaved rule'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is AbsorbPointer &&
            widget.absorbing &&
            widget.child is ConfigEditor,
      ),
      findsOneWidget,
    );

    prefsStore.removeCompleter.complete();
    await tester.pumpAndSettle();

    // Once the removal succeeds the editor closes, discarding the draft the
    // user confirmed.
    expect(find.text('No configuration selected'), findsOneWidget);
    expect(find.text('unsaved rule'), findsNothing);
  });
}
