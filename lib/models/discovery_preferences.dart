import 'package:equatable/equatable.dart';

/// Persisted user preferences that influence discovery, such as manually
/// added files and project roots.
class DiscoveryPreferences extends Equatable {
  /// Creates discovery preferences.
  const new({
    this.version = 1,
    this.manualFilePaths = const [],
    this.projectRoots = const [],
    this.tomlStructuredSaveEnabled = false,
    this.projectRootAliases = const {},
    this.extraFields = const {},
  });

  /// Parses preferences from a decoded JSON map, tolerating missing or
  /// malformed fields by falling back to defaults. Unknown keys are kept in
  /// [extraFields] so they survive a save/rewrite cycle.
  factory fromJson(Map<String, dynamic> json) {
    const knownKeys = {
      'version',
      'manualFilePaths',
      'projectRoots',
      'tomlStructuredSaveEnabled',
      'projectRootAliases',
    };
    final extraFields = <String, dynamic>{
      for (final entry in json.entries)
        if (!knownKeys.contains(entry.key)) entry.key: entry.value,
    };
    return DiscoveryPreferences(
      version: json['version'] is int ? json['version'] as int : 1,
      manualFilePaths: _parseStringList(json['manualFilePaths']),
      projectRoots: _parseStringList(json['projectRoots']),
      tomlStructuredSaveEnabled: json['tomlStructuredSaveEnabled'] == true,
      projectRootAliases: Map.unmodifiable(
        _parseStringMap(json['projectRootAliases']),
      ),
      extraFields: Map.unmodifiable(extraFields),
    );
  }

  /// The schema version of these persisted preferences.
  final int version;

  /// Paths to configuration files the user manually added.
  final List<String> manualFilePaths;

  /// Additional project root directories the user registered for discovery.
  final List<String> projectRoots;

  /// Whether the user has opted in to structured TOML saves that discard
  /// comments and reformat the document.
  final bool tomlStructuredSaveEnabled;

  /// Display-only aliases for project roots, keyed by the normalized root path.
  ///
  /// The canonical root path remains the identity used for discovery,
  /// matching, deduplication, and reporting; an alias only changes what the
  /// sidebar shows.
  final Map<String, String> projectRootAliases;

  /// Unknown JSON keys found at load time, preserved unmodified so nothing
  /// written by a newer app version is silently dropped.
  final Map<String, dynamic> extraFields;

  /// Returns a copy of this object with updated fields.
  DiscoveryPreferences copyWith({
    int? version,
    List<String>? manualFilePaths,
    List<String>? projectRoots,
    bool? tomlStructuredSaveEnabled,
    Map<String, String>? projectRootAliases,
    Map<String, dynamic>? extraFields,
  }) {
    return DiscoveryPreferences(
      version: version ?? this.version,
      manualFilePaths: manualFilePaths ?? this.manualFilePaths,
      projectRoots: projectRoots ?? this.projectRoots,
      tomlStructuredSaveEnabled:
          tomlStructuredSaveEnabled ?? this.tomlStructuredSaveEnabled,
      projectRootAliases: projectRootAliases ?? this.projectRootAliases,
      extraFields: extraFields ?? this.extraFields,
    );
  }

  /// Serializes these preferences to a JSON-compatible map.
  Map<String, dynamic> toJson() {
    return {
      'version': version,
      'manualFilePaths': manualFilePaths,
      'projectRoots': projectRoots,
      'tomlStructuredSaveEnabled': tomlStructuredSaveEnabled,
      'projectRootAliases': projectRootAliases,
      ...extraFields,
    };
  }

  static Map<String, String> _parseStringMap(dynamic value) {
    if (value is Map) {
      return {
        for (final entry in value.entries)
          if (entry.key is String && entry.value is String)
            entry.key as String: entry.value as String,
      };
    }
    return const {};
  }

  static List<String> _parseStringList(dynamic value) {
    if (value is List) {
      return value.whereType<String>().toList();
    }
    return [];
  }

  @override
  List<Object?> get props => [
    version,
    manualFilePaths,
    projectRoots,
    tomlStructuredSaveEnabled,
    projectRootAliases,
    extraFields,
  ];
}

/// The outcome of loading [DiscoveryPreferences], including any warnings
/// produced while parsing.
class DiscoveryPreferencesResult extends Equatable {
  /// Creates a discovery preferences load result.
  const new({
    required this.preferences,
    this.warnings = const [],
    this.loadFailed = false,
  });

  /// The loaded (or defaulted) preferences.
  final DiscoveryPreferences preferences;

  /// Human-readable warnings encountered while loading preferences.
  final List<String> warnings;

  /// Whether the file could not be read or parsed at all, so [preferences] are
  /// defaults rather than the user's stored values.
  ///
  /// Every mutation refuses to save over a failed read: that would replace
  /// whatever is on disk with defaults. Recoverable problems (individual
  /// malformed entries) leave this false and are reported through [warnings]
  /// instead, so cleanup saves still proceed.
  final bool loadFailed;

  @override
  List<Object?> get props => [preferences, warnings, loadFailed];
}
