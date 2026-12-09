import 'package:agents_config_helper/services/project_root_labels.dart';
import 'package:agents_config_helper/state/providers.dart';
import 'package:agents_config_helper/theme/app_colors.dart';
import 'package:agents_config_helper/theme/app_text_styles.dart';
import 'package:agents_config_helper/widgets/project_alias_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Lists the configured project roots and lets the user rename or remove one.
///
/// Reads roots and aliases straight from discovery state. Renaming writes
/// through the discovery controller and refreshes, so the sidebar updates
/// without closing this dialog; a failed write surfaces as a message rather
/// than being dropped.
class ManageProjectRootsDialog extends ConsumerWidget {
  /// Creates the dialog.
  const new({required this.onRemove, super.key});

  /// Called with the root path the user asked to remove.
  final void Function(String path) onRemove;

  Future<void> _editAlias(
    BuildContext context,
    WidgetRef ref,
    String root, {
    required String derivedLabel,
    required String? currentAlias,
    required List<String> projectRoots,
    required Map<String, String> projectRootAliases,
  }) async {
    // Captured before the await so the error path never touches a context that
    // may have been unmounted while the editor was open.
    final messenger = ScaffoldMessenger.of(context);
    final edit = await showDialog<ProjectAliasEdit>(
      context: context,
      builder: (context) => ProjectAliasDialog(
        rootPath: root,
        derivedLabel: derivedLabel,
        currentAlias: currentAlias,
        projectRoots: projectRoots,
        projectRootAliases: projectRootAliases,
      ),
    );
    if (edit == null) return;

    try {
      await ref
          .read(discoveryControllerProvider.notifier)
          .setProjectRootAlias(root, edit.alias);
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not save the name: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(discoveryControllerProvider).value;
    final projectRoots = result?.projectRoots ?? const <String>[];
    final aliases = result?.projectRootAliases ?? const <String, String>{};
    final labels = effectiveRootLabels(
      projectRoots: projectRoots,
      projectRootAliases: aliases,
    );
    final derived = derivedRootLabels(projectRoots);

    return AlertDialog(
      backgroundColor: AppColors.backgroundDark,
      title: const Text('Manage Project Roots', style: AppTextStyles.uiHeader),
      content: SizedBox(
        width: 500,
        child: projectRoots.isEmpty
            ? const Center(
                child: Text(
                  'No project roots configured.',
                  style: AppTextStyles.uiSecondary,
                ),
              )
            : ListView.builder(
                shrinkWrap: true,
                itemCount: projectRoots.length,
                itemBuilder: (context, index) {
                  final root = projectRoots[index];
                  final currentAlias = aliases[root];
                  return ListTile(
                    title: Text(
                      labels[root] ?? root,
                      style: AppTextStyles.uiSubheader,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      root,
                      style: AppTextStyles.codeBase,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Explicit label and explicit tap action: excluding the
                        // button's own semantics keeps the announcement single,
                        // but then this node must carry the action itself or
                        // assistive tech sees a button it cannot activate.
                        Semantics(
                          container: true,
                          label: 'Rename project root',
                          button: true,
                          onTap: () => _editAlias(
                            context,
                            ref,
                            root,
                            derivedLabel: derived[root] ?? root,
                            currentAlias: currentAlias,
                            projectRoots: projectRoots,
                            projectRootAliases: aliases,
                          ),
                          child: ExcludeSemantics(
                            child: IconButton(
                              icon: const Icon(Icons.edit, size: 16),
                              color: AppColors.textSecondaryDark,
                              tooltip: 'Rename project root',
                              onPressed: () => _editAlias(
                                context,
                                ref,
                                root,
                                derivedLabel: derived[root] ?? root,
                                currentAlias: currentAlias,
                                projectRoots: projectRoots,
                                projectRootAliases: aliases,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 16),
                          color: AppColors.textSecondaryDark,
                          tooltip: 'Remove project root',
                          onPressed: () => onRemove(root),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.textPrimaryDark,
          ),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
