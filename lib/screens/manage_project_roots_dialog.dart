import 'package:agents_config_helper/state/providers.dart';
import 'package:agents_config_helper/theme/app_colors.dart';
import 'package:agents_config_helper/theme/app_text_styles.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Lists the configured project roots and lets the user remove one.
///
/// Extracted from `main_shell.dart` to keep that file under the pre-commit
/// line cap. Reads the roots straight from discovery state and reports removals
/// through [onRemove].
class ManageProjectRootsDialog extends ConsumerWidget {
  /// Creates the dialog.
  const new({required this.onRemove, super.key});

  /// Called with the root path the user asked to remove.
  final void Function(String path) onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projectRoots =
        ref.watch(discoveryControllerProvider).value?.projectRoots ?? [];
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
                  return ListTile(
                    title: Text(
                      root,
                      style: AppTextStyles.codeBase,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      color: AppColors.textSecondaryDark,
                      tooltip: 'Remove project root',
                      onPressed: () => onRemove(root),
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
