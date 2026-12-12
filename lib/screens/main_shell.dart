import 'dart:async';
import 'dart:io';

import 'package:agents_config_helper/models/discovered_config.dart';
import 'package:agents_config_helper/models/tool_config.dart';
import 'package:agents_config_helper/parsers/config_parser.dart';
import 'package:agents_config_helper/screens/config_overview_screen.dart';
import 'package:agents_config_helper/screens/manage_project_roots_dialog.dart';
import 'package:agents_config_helper/screens/recovery_handler.dart';
import 'package:agents_config_helper/screens/shell_sidebar.dart';
import 'package:agents_config_helper/screens/toml_opt_in_controller.dart';
import 'package:agents_config_helper/state/providers.dart';
import 'package:agents_config_helper/theme/app_colors.dart';
import 'package:agents_config_helper/theme/app_text_styles.dart';
import 'package:agents_config_helper/utils/open_directory.dart';
import 'package:agents_config_helper/widgets/add_path_dialog.dart';
import 'package:agents_config_helper/widgets/config_editor.dart';
import 'package:agents_config_helper/widgets/history_modal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:multi_split_view/multi_split_view.dart';

/// The split-pane shell for selecting and editing configurations.
class MainShell extends ConsumerStatefulWidget {
  /// Creates the shell.
  const new({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with RecoveryHandler<MainShell> {
  ToolConfig? _activeConfig;
  String? _activeConfigId;
  DiscoveredConfig? _activeDiscoveredConfig;
  bool _isLoading = false;
  bool _hasUnsavedChanges = false;
  bool _rawRecoveryMode = false;
  String? _error;
  bool _showingOverview = false;

  /// Number of in-flight removals per config id, so only the config being
  /// removed is frozen; any other config the user opens stays editable.
  final Map<String, int> _pendingRemovalCounts = {};
  var _loadGeneration = 0;
  late final TomlOptInController _tomlOptInController = TomlOptInController(
    store: ref.read(discoveryPreferencesStoreProvider),
    isMounted: () => mounted,
    setState: setState,
  );

  @override
  int get loadGeneration => _loadGeneration;

  @override
  ToolConfig? get activeConfig => _activeConfig;
  @override
  set activeConfig(ToolConfig? v) => _activeConfig = v;

  @override
  String? get activeConfigId => _activeConfigId;
  @override
  set activeConfigId(String? v) => _activeConfigId = v;

  @override
  String? get error => _error;
  @override
  set error(String? v) => _error = v;

  @override
  bool get hasUnsavedChanges => _hasUnsavedChanges;
  @override
  set hasUnsavedChanges(bool v) => _hasUnsavedChanges = v;

  @override
  bool get rawRecoveryMode => _rawRecoveryMode;
  @override
  set rawRecoveryMode(bool v) => _rawRecoveryMode = v;

  @override
  void initState() {
    super.initState();
    unawaited(_tomlOptInController.load());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _afterSave(ToolConfig updated) {
    ref.invalidate(backupListProvider(updated.filePath));
    if (mounted) {
      setState(() {
        _activeConfig = updated;
        // A successful save re-parses the content, so the full editor can
        // take over again.
        _rawRecoveryMode = false;
      });
    }
  }

  void _showErrorSnackBar(ScaffoldMessengerState messenger, String message) {
    messenger.showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
  }

  Future<void> _loadConfig(DiscoveredConfig configItem) async {
    final generation = ++_loadGeneration;
    if (_hasUnsavedChanges) {
      final shouldDiscard = await _confirmDiscardChanges();
      if (!shouldDiscard || generation != _loadGeneration) {
        return;
      }
    }
    setState(() {
      _isLoading = true;
      _error = null;
      _activeConfig = null;
      _activeConfigId = configItem.id;
      _activeDiscoveredConfig = configItem;
      _hasUnsavedChanges = false;
      _rawRecoveryMode = false;
      _showingOverview = false;
    });
    try {
      final configService = ref.read(configServiceProvider);
      final config = await configService.loadDiscoveredConfig(configItem);
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      setState(() {
        _activeConfig = config;
      });
    } on Object catch (error) {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _error = error.toString();
          // Don't keep the failed file highlighted as active in the sidebar.
          _activeConfigId = null;
        });
        if (error is ConfigParseException || error is FileSystemException) {
          await showRecoveryDialog(configItem, error, generation);
        } else {
          _showErrorSnackBar(
            ScaffoldMessenger.of(context),
            'Error loading config: $error',
          );
        }
      }
    } finally {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Asks the user to confirm discarding unsaved changes before a destructive
  /// action. [actionLabel] names that action on the confirm button (e.g.
  /// "Discard & Load" when switching configs, "Discard & Remove" when removing
  /// the manual path), keeping the dialog copy honest about what will happen.
  Future<bool> _confirmDiscardChanges([
    String actionLabel = 'Discard & Load',
  ]) async {
    final shouldDiscard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard unsaved changes?'),
        content: const Text('This will discard your unsaved changes.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    return shouldDiscard ?? false;
  }

  Future<void> _removeManualConfig(DiscoveredConfig configItem) async {
    final wasCatalogBacked = configItem.fromCatalog;
    final messenger = ScaffoldMessenger.of(context);
    String? heldRemovalId;
    try {
      if (!wasCatalogBacked &&
          _activeConfigId == configItem.id &&
          _hasUnsavedChanges) {
        final shouldDiscard = await _confirmDiscardChanges('Discard & Remove');
        if (!shouldDiscard || !mounted) return;
      }
      // The editor stays mounted until the removal settles, so a refusal
      // cannot discard a draft the user only agreed to lose if removal worked.
      // It is pointer-inert meanwhile (AbsorbPointer does not stop typing into
      // an already-focused field, but there is no keyboard save shortcut).
      if (_activeConfigId == configItem.id) {
        heldRemovalId = configItem.id;
        setState(() {
          _pendingRemovalCounts.update(
            configItem.id,
            (count) => count + 1,
            ifAbsent: () => 1,
          );
        });
      }
      await ref
          .read(discoveryControllerProvider.notifier)
          .removeManualPath(configItem.filePath);
      if (!mounted) return;
      if (wasCatalogBacked) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Removed from manual paths; '
              'still auto-detected and listed.',
            ),
          ),
        );
        return;
      }
      if (_activeConfigId == configItem.id) {
        setState(() {
          _activeConfig = null;
          _activeConfigId = null;
          _hasUnsavedChanges = false;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        _showErrorSnackBar(messenger, 'Could not remove path: $e');
      }
    } finally {
      // Only release the hold this call took, and only for its own config: a
      // non-active removal must not re-enable another removal's editor.
      if (mounted && heldRemovalId != null) {
        final id = heldRemovalId;
        setState(() {
          final remaining = (_pendingRemovalCounts[id] ?? 1) - 1;
          if (remaining > 0) {
            _pendingRemovalCounts[id] = remaining;
          } else {
            _pendingRemovalCounts.remove(id);
          }
        });
      }
    }
  }

  @override
  void showHistoryModal() {
    if (_activeConfig == null) return;

    showDialog<void>(
      context: context,
      builder: (context) {
        final configService = ref.read(configServiceProvider);
        return HistoryModal(
          config: _activeConfig!,
          onRestore: (backupPath) async {
            // Capture before any await: _loadConfig can null out
            // _activeConfig while the discard dialog is open.
            final activeConfig = _activeConfig;
            if (activeConfig == null) return;
            if (_hasUnsavedChanges) {
              final shouldDiscard = await _confirmDiscardChanges();
              if (!shouldDiscard || !mounted) {
                return;
              }
              setState(() {
                _hasUnsavedChanges = false;
              });
            }
            final targetPath = configService.resolvePath(activeConfig.filePath);
            // Read the backup content first — createBackup prunes entries
            // beyond the 10-backup cap, which could delete the very backup
            // being restored if it's the oldest. Reading first avoids the
            // race.
            final backupContent = await configService.backupService
                .readBackupBytes(backupPath);
            // Preserve the current on-disk file before overwriting it with
            // the restored snapshot, matching saveConfig/saveRawConfig. The
            // exists-check keeps a deleted target (restore-as-recreate) from
            // failing the backup step.
            if (await configService.fileExists(targetPath)) {
              await configService.backupService.createBackup(targetPath);
            }
            await configService.backupService.writeRestoredFile(
              targetPath,
              backupContent,
            );
            final configItem = _activeDiscoveredConfig;
            if (configItem != null && mounted) {
              await _loadConfig(configItem);
            }
          },
        );
      },
    );
  }

  Future<void> _showAddManualPathDialog() async {
    final path = await showDialog<String>(
      context: context,
      builder: (context) => const AddPathDialog(
        title: 'Add Manual Config Path',
        hintText: '/absolute/path/to/config/file',
      ),
    );
    if (path == null || !mounted) return;
    try {
      await ref.read(discoveryControllerProvider.notifier).addManualPath(path);
    } on Object catch (e) {
      if (mounted) {
        _showErrorSnackBar(
          ScaffoldMessenger.of(context),
          'Could not add path: $e',
        );
      }
    }
  }

  Future<void> _showAddProjectRootDialog() async {
    final path = await showDialog<String>(
      context: context,
      builder: (context) => const AddPathDialog(
        title: 'Add Project Root',
        hintText: '/absolute/path/to/project',
      ),
    );
    if (path == null || !mounted) return;
    try {
      await ref.read(discoveryControllerProvider.notifier).addProjectRoot(path);
    } on Object catch (e) {
      if (mounted) {
        _showErrorSnackBar(
          ScaffoldMessenger.of(context),
          'Could not add project root: $e',
        );
      }
    }
  }

  /// Removes a project root, reporting a refusal instead of dropping it.
  Future<void> _removeProjectRoot(String path) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(discoveryControllerProvider.notifier)
          .removeProjectRoot(path);
    } on Object catch (e) {
      if (mounted) {
        _showErrorSnackBar(messenger, 'Could not remove project root: $e');
      }
    }
  }

  void _showManageProjectRootsDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => ManageProjectRootsDialog(
        onRemove: (path) => unawaited(_removeProjectRoot(path)),
      ),
    );
  }

  Future<void> _openBackupsFolder() async {
    if (ref.read(testRootPathProvider) != null) return;
    final configService = ref.read(configServiceProvider);
    final opened = await openDirectory(
      configService.backupService.backupDirectory,
    );
    if (!opened && mounted) {
      _showErrorSnackBar(
        ScaffoldMessenger.of(context),
        'Could not open the backups folder.',
      );
    }
  }

  void _toggleOverview() {
    setState(() {
      _showingOverview = !_showingOverview;
    });
  }

  late final MultiSplitViewController _controller = MultiSplitViewController(
    areas: [
      Area(
        size: 250,
        min: 200,
        builder: (context, area) {
          return ShellSidebar(
            activeConfigId: _activeConfigId,
            onSelect: _loadConfig,
            onRemoveManualConfig: _removeManualConfig,
            onShowOverview: _toggleOverview,
            onAddManualPath: () => unawaited(_showAddManualPathDialog()),
            onAddProjectRoot: () => unawaited(_showAddProjectRootDialog()),
            onManageProjectRoots: _showManageProjectRootsDialog,
            onOpenBackups: () => unawaited(_openBackupsFolder()),
            onRefresh: () => unawaited(
              ref.read(discoveryControllerProvider.notifier).refresh(),
            ),
          );
        },
      ),
      Area(
        flex: 1,
        builder: (context, area) {
          if (_showingOverview) {
            return const ConfigOverviewScreen();
          }
          if (_isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_error != null) {
            return Center(
              child: Text(
                'Error: $_error',
                style: const TextStyle(color: AppColors.error),
              ),
            );
          }
          if (_activeConfig == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.tune,
                    size: 64,
                    color: AppColors.textSecondaryDark,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No configuration selected',
                    style: AppTextStyles.uiHeader.copyWith(
                      color: AppColors.textSecondaryDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Select a configuration from the sidebar to start editing.',
                    style: AppTextStyles.uiBase.copyWith(
                      color: AppColors.textSecondaryDark,
                    ),
                  ),
                ],
              ),
            );
          }

          final configService = ref.read(configServiceProvider);
          final editor = ConfigEditor(
            config: _activeConfig!,
            discoveredConfig: _activeDiscoveredConfig,
            // Save feedback (success/error SnackBars) is shown by
            // ConfigEditor itself; this callback only persists the change
            // and updates the active config. Errors propagate to
            // ConfigEditor's own try/catch.
            onSave:
                (config, {rawContent, allowRewrite, overwriteConfirmed}) async {
                  final updated = rawContent != null
                      ? await configService.saveRawConfig(
                          config,
                          rawContent,
                          allowRewrite: allowRewrite ?? false,
                          overwriteConfirmed: overwriteConfirmed ?? false,
                        )
                      : await configService.saveConfig(
                          config,
                          allowRewrite: allowRewrite ?? false,
                          overwriteConfirmed: overwriteConfirmed ?? false,
                        );
                  _afterSave(updated);
                  return updated;
                },
            commitPreview: (preview) async {
              final updated = await configService.commitSavePreview(preview);
              _afterSave(updated);
              return updated;
            },
            resolvePath: configService.resolvePath,
            hasUsableBaseline: configService.hasUsableBaseline,
            rawContentParsedAsJsonc: configService.rawContentParsedAsJsonc,
            currentSourceParsedAsJsonc:
                configService.currentSourceParsedAsJsonc,
            previewSaveContent:
                (config, {rawContent, overwriteConfirmed = false}) async {
                  return rawContent != null
                      ? await configService.previewSaveRaw(
                          config,
                          rawContent,
                          allowRewrite: true,
                          overwriteConfirmed: overwriteConfirmed,
                        )
                      : await configService.previewSaveConfig(
                          config,
                          allowRewrite: true,
                          overwriteConfirmed: overwriteConfirmed,
                        );
                },
            onShowHistory: showHistoryModal,
            allowOpenDirectory: ref.watch(testRootPathProvider) == null,
            rawOnly: _rawRecoveryMode,
            tomlStructuredSaveEnabled:
                _tomlOptInController.tomlStructuredSaveEnabled,
            onEnableTomlStructuredSave: _tomlOptInController.enable,
            onDisableTomlStructuredSave: _tomlOptInController.disable,
            onDirtyChanged: (hasUnsavedChanges) {
              if (mounted) {
                setState(() {
                  _hasUnsavedChanges = hasUnsavedChanges;
                });
              }
            },
          );
          // Always wrapped so toggling pending does not change the tree shape
          // and remount the editor, which would drop the draft we are keeping.
          return AbsorbPointer(
            absorbing: (_pendingRemovalCounts[_activeConfigId] ?? 0) > 0,
            child: editor,
          );
        },
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MultiSplitViewTheme(
        data: MultiSplitViewThemeData(
          dividerPainter: DividerPainters.grooved1(
            color: AppColors.borderDark,
            highlightedColor: AppColors.primaryAccent,
            size: 10,
          ),
        ),
        child: MultiSplitView(controller: _controller),
      ),
    );
  }
}
