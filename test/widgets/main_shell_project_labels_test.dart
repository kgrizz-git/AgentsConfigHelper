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

class _LabelPreferencesStore implements IDiscoveryPreferencesStore {
  @override
  Future<DiscoveryPreferencesResult> load() async {
    return const DiscoveryPreferencesResult(
      preferences: DiscoveryPreferences(
        projectRoots: [
          '/alpha/very-long-workspace/app',
          '/beta/another-long-workspace/app',
        ],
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
  Future<void> enableTomlStructuredSave() async {}
  @override
  Future<void> disableTomlStructuredSave() async {}
}

Future<void> _pumpShell(WidgetTester tester) async {
  final configService = ConfigService(
    backupService: BackupService(backupDirectory: Directory.systemTemp),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        configServiceProvider.overrideWithValue(configService),
        discoveryServiceProvider.overrideWithValue(_LabelDiscoveryService()),
        discoveryPreferencesStoreProvider.overrideWithValue(
          _LabelPreferencesStore(),
        ),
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
    await _pumpShell(tester);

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

  testWidgets('keeps root labels distinguishable at narrow width', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(260, 600);
    addTearDown(tester.view.reset);

    await _pumpShell(tester);

    expect(find.text('very-long-workspace/app'), findsOneWidget);
    expect(find.text('another-long-workspace/app'), findsOneWidget);
    expect(find.text('Cursor Agent'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is SidebarItem &&
            widget.titlePrefix == 'very-long-workspace/app',
      ),
      findsOneWidget,
    );
  });
}
