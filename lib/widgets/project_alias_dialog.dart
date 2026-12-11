import 'package:agents_config_helper/services/discovery_preferences_store.dart';
import 'package:agents_config_helper/services/project_root_labels.dart';
import 'package:agents_config_helper/theme/app_colors.dart';
import 'package:agents_config_helper/theme/app_text_styles.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The outcome of [ProjectAliasDialog].
class ProjectAliasEdit {
  /// Saves [alias] as the display name.
  const new(this.alias);

  /// Clears the display name, restoring the derived label.
  static const ProjectAliasEdit cleared = ProjectAliasEdit(null);

  /// The alias to store, or null to clear it.
  final String? alias;
}

/// Edits the display alias for one project root.
///
/// Returns a [ProjectAliasEdit] through `Navigator.pop`, or null when the user
/// cancels. Validation mirrors the preferences store — trimmed, at most
/// [maxProjectRootAliasLength] code points, no control characters — and
/// additionally rejects a name that would collide with another root, using the
/// same resolver the sidebar renders with.
class ProjectAliasDialog extends ConsumerStatefulWidget {
  /// Creates the dialog.
  const new({
    required this.rootPath,
    required this.derivedLabel,
    required this.currentAlias,
    required this.projectRoots,
    required this.projectRootAliases,
    super.key,
  });

  /// The canonical root path being renamed.
  final String rootPath;

  /// The label this root shows when no alias is set.
  final String derivedLabel;

  /// The alias currently stored for [rootPath], or null.
  final String? currentAlias;

  /// All registered roots, needed for collision detection.
  final List<String> projectRoots;

  /// All stored aliases, needed for collision detection.
  final Map<String, String> projectRootAliases;

  @override
  ConsumerState<ProjectAliasDialog> createState() => _ProjectAliasDialogState();
}

class _ProjectAliasDialogState extends ConsumerState<ProjectAliasDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.currentAlias ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Returns an error message when [candidate] is not a usable alias.
  String? _validate(String candidate) {
    final trimmed = candidate.trim();
    if (trimmed.isEmpty) return null; // Clearing is valid.
    final hasControl = candidate.runes.any(
      (rune) => rune <= 0x1f || (rune >= 0x7f && rune <= 0x9f),
    );
    if (hasControl) {
      return 'Names cannot contain line breaks or control characters.';
    }
    if (trimmed.runes.length > maxProjectRootAliasLength) {
      return 'Names must be $maxProjectRootAliasLength code points or fewer.';
    }

    // Compare the whole set before and after the pending edit. A candidate is
    // rejected when it would be demoted back to its derived label, or when it
    // would *hide* another root's chosen name. A change that merely restores a
    // previously hidden alias is a repair, so it is allowed.
    final baseline = effectiveRootLabels(
      projectRoots: widget.projectRoots,
      projectRootAliases: widget.projectRootAliases,
    );
    final candidateAliases = {
      ...widget.projectRootAliases,
      widget.rootPath: trimmed,
    };
    final candidateLabels = effectiveRootLabels(
      projectRoots: widget.projectRoots,
      projectRootAliases: candidateAliases,
    );
    if (candidateLabels[widget.rootPath] != trimmed) {
      return 'Another project root already uses that name.';
    }
    bool usesAlias(Map<String, String> labels, String root) {
      // candidateAliases already contains the stored aliases plus the edit, so
      // a lookahead here would always be null when this is null.
      final alias = candidateAliases[root];
      return alias != null && labels[root] == alias;
    }

    for (final root in baseline.keys) {
      if (root == widget.rootPath) continue;
      final wasUsingAlias =
          widget.projectRootAliases[root] != null &&
          baseline[root] == widget.projectRootAliases[root];
      if (wasUsingAlias && !usesAlias(candidateLabels, root)) {
        return 'Another project root already uses that name.';
      }
    }
    return null;
  }

  void _submit() {
    final value = _controller.text;
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      Navigator.of(context).pop(ProjectAliasEdit.cleared);
      return;
    }
    final error = _validate(value);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(ProjectAliasEdit(trimmed));
  }

  void _clear() => Navigator.of(context).pop(ProjectAliasEdit.cleared);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.backgroundDark,
      title: const Text('Project Root Name', style: AppTextStyles.uiHeader),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.rootPath,
              style: AppTextStyles.codeBase,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              style: AppTextStyles.uiBase,
              decoration: InputDecoration(
                labelText: 'Display name',
                hintText: widget.derivedLabel,
                errorText: _error,
              ),
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 8),
            const Text(
              'Shown in the sidebar only. The path above stays the identity '
              'used for discovery.',
              style: AppTextStyles.uiSecondary,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: widget.currentAlias == null ? null : _clear,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.textPrimaryDark,
          ),
          child: const Text('Reset'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.textPrimaryDark,
          ),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
