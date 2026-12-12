import 'package:agents_config_helper/models/discovered_config.dart';
import 'package:agents_config_helper/screens/shell_sidebar_header.dart';
import 'package:agents_config_helper/screens/tool_id_icons.dart';
import 'package:agents_config_helper/services/project_root_labels.dart';
import 'package:agents_config_helper/state/providers.dart';
import 'package:agents_config_helper/theme/app_colors.dart';
import 'package:agents_config_helper/theme/app_text_styles.dart';
import 'package:agents_config_helper/widgets/sidebar_item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The shell's left pane: test-root banner, header actions, and config list.
///
/// Extracted from `main_shell.dart` to keep that file under the pre-commit
/// line cap. Watches discovery and test-root state itself, so rebuilds stay
/// scoped to the sidebar rather than the whole shell.
class ShellSidebar extends ConsumerWidget {
  /// Creates the sidebar.
  const new({
    required this.activeConfigId,
    required this.onSelect,
    required this.onRemoveManualConfig,
    required this.onShowOverview,
    required this.onAddManualPath,
    required this.onAddProjectRoot,
    required this.onManageProjectRoots,
    required this.onOpenBackups,
    required this.onRefresh,
    super.key,
  });

  /// Id of the currently open configuration, for active-row highlighting.
  final String? activeConfigId;

  /// Called when a row is tapped.
  final Future<void> Function(DiscoveredConfig item) onSelect;

  /// Called when a manual row's remove action is chosen.
  final Future<void> Function(DiscoveredConfig item) onRemoveManualConfig;

  /// Called when the Overview action is tapped.
  final VoidCallback onShowOverview;

  /// Called when "Add Manual Config Path" is selected.
  ///
  /// Nullable to match [ShellSidebarHeader], which hides the menu item when a
  /// callback is null.
  final VoidCallback? onAddManualPath;

  /// Called when "Add Project Root" is selected.
  final VoidCallback? onAddProjectRoot;

  /// Called when "Manage Project Roots" is selected.
  final VoidCallback? onManageProjectRoots;

  /// Called when "Open Backups Folder" is selected.
  final VoidCallback? onOpenBackups;

  /// Called when Refresh is selected.
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final discoveryState = ref.watch(discoveryControllerProvider);
    final testRoot = ref.watch(testRootPathProvider);

    return Material(
      color: AppColors.sidebarDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (testRoot case final activeTestRoot?)
            Container(
              width: double.infinity,
              color: AppColors.warning,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                'TEST ROOT MODE — $activeTestRoot',
                style: AppTextStyles.uiSecondary.copyWith(
                  color: Colors.black,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ShellSidebarHeader(
            onShowOverview: onShowOverview,
            onAddManualPath: onAddManualPath,
            onAddProjectRoot: onAddProjectRoot,
            onManageProjectRoots: onManageProjectRoots,
            onOpenBackups: onOpenBackups,
            onRefresh: onRefresh,
          ),
          Expanded(
            child: discoveryState.when(
              data: (result) {
                final warningBanner = result.warnings.isEmpty
                    ? null
                    : ConstrainedBox(
                        // Cap height and scroll internally so a burst
                        // of warnings can't overflow or crowd out the
                        // config list.
                        constraints: const BoxConstraints(maxHeight: 160),
                        child: SingleChildScrollView(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              result.warnings.map((w) => w.message).join('\n'),
                              style: const TextStyle(color: AppColors.error),
                            ),
                          ),
                        ),
                      );

                if (result.items.isEmpty) {
                  return warningBanner ??
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'No configurations found.',
                          style: AppTextStyles.uiSecondary,
                        ),
                      );
                }
                final list = ListView.builder(
                  itemCount: result.items.length,
                  itemBuilder: (context, index) {
                    final configItem = result.items[index];
                    final label = sidebarLabelFor(
                      item: configItem,
                      projectRoots: result.projectRoots,
                      projectRootAliases: result.projectRootAliases,
                    );
                    return SidebarItem(
                      titlePrefix: label.rootLabel,
                      title: label.title,
                      subtitle: configItem.filePath,
                      icon: configItem.descriptor != null
                          ? iconForToolId(configItem.descriptor!.id)
                          : Icons.insert_drive_file,
                      isActive: activeConfigId == configItem.id,
                      onTap: () async {
                        await onSelect(configItem);
                      },
                      onRemove: configItem.isManual
                          ? () => onRemoveManualConfig(configItem)
                          : null,
                    );
                  },
                );

                if (warningBanner == null) return list;
                // Surface warnings even when configs were found, so a bad
                // manual path or unresolved home dir isn't silently
                // hidden behind a non-empty list.
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    warningBanner,
                    Expanded(child: list),
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) => Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Error: $e',
                  style: const TextStyle(color: AppColors.error),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
