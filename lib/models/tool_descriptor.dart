import 'package:agents_config_helper/models/tool_config.dart'; // To get ConfigFormat
import 'package:equatable/equatable.dart';

/// Identifiers for supported AI agent and IDE tools.
enum ToolId {
  /// Claude Code.
  claudeCode,

  /// Codex.
  codex,

  /// Opencode.
  opencode,

  /// Paseo.
  paseo,

  /// Cursor.
  cursor,

  /// Cursor IDE.
  cursorIde,

  /// Kiro.
  kiro,

  /// Devin.
  devin,

  /// Antigravity.
  antigravity,

  /// Antigravity IDE.
  antigravityIde,

  /// Antigravity Desktop App.
  antigravityApp,

  /// Agy-ACP.
  agyAcp,

  /// Kilo.
  kilo,

  /// Cline.
  cline,

  /// LM Studio.
  lmStudio,

  /// GitHub Copilot.
  copilot,

  /// Shared project/user AGENTS.md instruction file (agents.md convention)
  /// consumed by multiple tools — not owned by a single agent.
  agentsMd,
}

/// The location scope of a discovered configuration.
enum ConfigLocationScope {
  /// A global configuration file found in the user's home directory.
  user,

  /// A repository-level configuration file found in an explicitly added
  /// project root.
  project,

  /// A configuration file manually added by the user at a specific path.
  manual,
}

/// The kind of configuration source.
enum ConfigSourceKind {
  /// A structured config file (JSON, YAML, TOML) that the app can fully
  /// parse and edit.
  structuredConfig,

  /// A markdown or raw text rule/instruction file (e.g., AGENTS.md, .cursorrules).
  instructionDocument,
}

/// The host operating systems a catalog target applies to.
///
/// This is a pure domain enum (not Flutter's `TargetPlatform`) so the catalog
/// stays usable from Dart-only code and tests.
enum ConfigPlatform {
  /// Applies on every supported platform.
  any,

  /// Applies only on macOS.
  macOS,

  /// Applies only on Linux.
  linux,

  /// Applies only on Windows.
  windows,

  /// Applies on macOS and Linux, which share a POSIX-style config layout.
  posix,
}

/// A specific target path and format associated with a tool.
class ConfigTarget extends Equatable {
  /// Creates a config target.
  const new({
    required this.relativePath,
    required this.format,
    required this.scope,
    required this.kind,
    this.platform = ConfigPlatform.any,
    this.optional = false,
    this.isPermissions = false,
  });

  /// The expected relative path, such as `.claude/settings.json`.
  /// For [ConfigLocationScope.user], this is relative to the user's home
  /// directory. For [ConfigLocationScope.project], this is relative to the
  /// project root.
  final String relativePath;

  /// The serialization format expected at this target.
  final ConfigFormat format;

  /// The scope where this target applies.
  final ConfigLocationScope scope;

  /// The kind of configuration source.
  final ConfigSourceKind kind;

  /// The host platforms this target applies to. Defaults to
  /// [ConfigPlatform.any].
  final ConfigPlatform platform;

  /// Whether the target is a documented optional/alternate/legacy file that a
  /// healthy install may legitimately lack. Defaults to `false`.
  final bool optional;

  /// Whether this target is itself a dedicated permissions file.
  ///
  /// True only for reviewed catalog targets such as Cursor Agent
  /// `.cursor/permissions.json` and Kiro
  /// `.kiro/settings/permissions.yaml`. General settings files that merely
  /// contain a permissions subtree remain `false`. This is catalog evidence,
  /// not a basename or content inference.
  final bool isPermissions;

  @override
  List<Object?> get props => [
    relativePath,
    format,
    scope,
    kind,
    platform,
    optional,
    isPermissions,
  ];
}

/// A pure domain descriptor for a supported tool and its known
/// configuration targets.
class ToolDescriptor extends Equatable {
  /// Creates a tool descriptor.
  const new({
    required this.id,
    required this.displayName,
    required this.targets,
  });

  /// The stable identifier for this tool.
  final ToolId id;

  /// The human-readable name of the tool.
  final String displayName;

  /// The known configuration targets for this tool.
  final List<ConfigTarget> targets;

  @override
  List<Object?> get props => [id, displayName, targets];
}
