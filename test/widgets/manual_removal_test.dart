import 'dart:io';

import 'package:agents_config_helper/screens/main_shell.dart';
import 'package:agents_config_helper/services/backup_service.dart';
import 'package:agents_config_helper/state/providers.dart';
import 'package:agents_config_helper/widgets/config_editor.dart';
import 'package:agents_config_helper/widgets/sidebar_item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../testing/shell_fakes.dart';

void main() {
  testWidgets('a non-active removal cannot release an active removal hold', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final configService = FakeConfigService(
      BackupService(backupDirectory: Directory.systemTemp),
    );
    // Built from the platform temp root so the fixtures, gate keys, removal
    // arguments, and row finders are one canonical path on every platform.
    final rootA = p.normalize(
      p.join(Directory.systemTemp.path, 'acp-removal-a.json'),
    );
    final rootB = p.normalize(
      p.join(Directory.systemTemp.path, 'acp-removal-b.json'),
    );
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
    final rootA = p.normalize(
      p.join(Directory.systemTemp.path, 'acp-freeze-a.json'),
    );
    final rootB = p.normalize(
      p.join(Directory.systemTemp.path, 'acp-freeze-b.json'),
    );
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
}
