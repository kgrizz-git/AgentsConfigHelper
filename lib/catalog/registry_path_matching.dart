import 'dart:io';

import 'package:agents_config_helper/models/tool_config.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:path/path.dart' as p;

/// Resolves an injected case-sensitivity override to a concrete value.
///
/// Null keeps the platform default — case-insensitive on Windows, so a manual
/// entry and a catalog target that differ only in case resolve to one file.
/// Tests pass an explicit value so both arms run on any runner.
bool resolveCaseInsensitive({bool? caseInsensitive}) =>
    caseInsensitive ?? Platform.isWindows;

/// Folds only ASCII letters, matching the case behavior `package:path` applies
/// on Windows and so avoiding two hazards a full Unicode `toLowerCase` would
/// introduce: it would map a Kelvin sign (U+212A) to an ASCII `k`, falsely
/// matching `.Kiro` against the catalog's `.kiro` target, and it would fold
/// every other non-ASCII character whose lowercase form happens to be an ASCII
/// letter.
String foldAsciiCase(String value) {
  final buffer = StringBuffer();
  for (final codeUnit in value.codeUnits) {
    buffer.writeCharCode(
      codeUnit >= _asciiUpperA && codeUnit <= _asciiUpperZ
          ? codeUnit + _asciiCaseBit
          : codeUnit,
    );
  }
  return buffer.toString();
}

/// Compares [expected] and [actual] as exact paths, honoring [ignoreCase].
///
/// Both operands are resolved against the current directory *before* case is
/// folded. Folding first would leave a relative operand's casing to be matched
/// against an absolute operand's folded form, so on a case-sensitive host with
/// a mixed-case working directory equivalent relative and absolute paths would
/// stop resolving to each other.
///
/// The comparison is deliberately not `p.equals`: that follows the host
/// platform, so it stays case-insensitive on Windows even when [ignoreCase] is
/// false and the strict override would be silently ignored.
bool exactMatch(String expected, String actual, {required bool ignoreCase}) {
  final left = p.normalize(p.absolute(expected));
  final right = p.normalize(p.absolute(actual));
  if (!ignoreCase) return left == right;
  return foldAsciiCase(left) == foldAsciiCase(right);
}

const int _asciiCaseBit = 0x20;
const int _asciiUpperA = 0x41;
const int _asciiUpperZ = 0x5a;

/// Outcome of [resolveGlobDirectory].
final class GlobDirectoryResolution {
  /// Creates a resolution.
  const new({
    required this.directory,
    required this.entriesVisited,
    required this.budgetExhausted,
  });

  /// The directory as it exists on disk, or null when it cannot be resolved.
  final String? directory;

  /// Entries enumerated while walking, which count against the caller's visit
  /// budget.
  final int entriesVisited;

  /// True when [entriesVisited] reached the budget before a directory could be
  /// resolved, in which case the caller reports the same truncation it does for
  /// its own enumeration.
  final bool budgetExhausted;
}

/// Resolves [dirPath] on disk, folding directory-name case when [ignoreCase].
///
/// Returns the path as it exists on disk, or null when no match is found. A
/// case-sensitive filesystem rejects a catalog glob target whose fixed
/// directory component differs in case from what is on disk, which would skip
/// every file under it before per-file matching could apply the override.
///
/// [maxEntries] bounds how many entries the walk may enumerate; exhausting it
/// returns a [GlobDirectoryResolution.budgetExhausted] result so the caller's
/// own truncation warning covers this work too. A regular file whose name
/// folds equal to a segment is never selected; a link resolving to a directory
/// is.
Future<GlobDirectoryResolution> resolveGlobDirectory(
  String dirPath, {
  required bool ignoreCase,
  int? maxEntries,
}) async {
  final dir = Directory(dirPath);
  // Existence probes are the slow part of every check below; each is guarded
  // deliberately rather than called synchronously.
  // ignore: avoid_slow_async_io
  if (await dir.exists()) {
    return GlobDirectoryResolution(
      directory: dirPath,
      entriesVisited: 0,
      budgetExhausted: false,
    );
  }
  if (!ignoreCase) {
    return const GlobDirectoryResolution(
      directory: null,
      entriesVisited: 0,
      budgetExhausted: false,
    );
  }

  var visited = 0;
  bool exhausted() => maxEntries != null && visited >= maxEntries;

  final normalized = p.normalize(dirPath);
  var current = p.rootPrefix(normalized);
  for (final segment
      in normalized.substring(current.length).split(RegExp(r'[/\\]'))) {
    if (segment.isEmpty || segment == '.') continue;
    if (segment == '..') {
      current = p.dirname(current);
      continue;
    }
    final candidate = p.join(current, segment);
    // Fast path: the segment already exists with its written case.
    // ignore: avoid_slow_async_io
    if (await Directory(candidate).exists()) {
      current = candidate;
      continue;
    }
    final parent = Directory(current);
    // The walk stops here when the parent vanished mid-walk; the slow probe
    // rule applies as above.
    // ignore: avoid_slow_async_io
    if (!await parent.exists()) {
      return GlobDirectoryResolution(
        directory: null,
        entriesVisited: visited,
        budgetExhausted: exhausted(),
      );
    }
    final foldedSegment = foldAsciiCase(segment);
    try {
      String? resolved;
      await for (final entry in parent.list(followLinks: false)) {
        visited++;
        if (exhausted()) break;
        if (foldAsciiCase(p.basename(entry.path)) != foldedSegment) continue;
        // Only a directory (or a link resolving to one) may satisfy the
        // segment, so a same-named regular file cannot shadow it. Async like
        // the other probes here; the walk is bounded by [maxEntries].
        // ignore: avoid_slow_async_io
        final type = await FileSystemEntity.type(entry.path);
        if (type != FileSystemEntityType.directory) continue;
        resolved = entry.path;
        break;
      }
      if (resolved == null) {
        return GlobDirectoryResolution(
          directory: null,
          entriesVisited: visited,
          budgetExhausted: exhausted(),
        );
      }
      current = resolved;
    } on FileSystemException {
      return GlobDirectoryResolution(
        directory: null,
        entriesVisited: visited,
        budgetExhausted: exhausted(),
      );
    }
  }
  return GlobDirectoryResolution(
    directory: current,
    entriesVisited: visited,
    budgetExhausted: exhausted(),
  );
}

/// Result of matching a path against the tool descriptor registry.
class RegistryMatchResult {
  new({
    required this.scope,
    required this.format,
    required this.sourceLabel,
    required this.kind,
    this.descriptor,
    this.isPermissions = false,
  });

  /// The matched tool descriptor, or null if this is an unknown manual file.
  final ToolDescriptor? descriptor;

  /// The matched scope.
  final ConfigLocationScope scope;

  /// The determined configuration format.
  final ConfigFormat format;

  /// The label for the source (e.g. tool name or 'Unknown configuration').
  final String sourceLabel;

  /// The kind of the specific [ConfigTarget] that matched.
  final ConfigSourceKind kind;

  /// Whether the matched catalog target is a dedicated permissions file.
  ///
  /// Always false for the unmatched manual fallback.
  final bool isPermissions;
}

/// Exception thrown when a file extension is unsupported.
class ValidationException implements Exception {
  new(this.message);

  /// The validation error message.
  final String message;

  @override
  String toString() => 'ValidationException: $message';
}

/// Path glob matching and catalog lookup helpers for [ToolDescriptor] lists.
class RegistryPathMatching {
  /// ASCII backslash — avoid raw `r'\'` (easy to misread) and escaped `'\\'`.
  static const _pathSeparatorBackslash = '\u005c';

  /// Forward-slash prefix for Copilot CLI user configs under the home tree.
  static const copilotCliUserPrefix = '.copilot/';

  /// Forward-slash prefix for the Cline Linux/WSL global-rules fallback.
  static const clineRulesFallbackPrefix = 'Cline/Rules/';

  /// Whether [relativePath] is a Copilot CLI user target under `.copilot/`.
  static bool isCopilotCliUserTarget(String relativePath) =>
      _forwardSlashes(relativePath).startsWith(copilotCliUserPrefix);

  /// Whether [relativePath] is the Cline `~/Cline/Rules` fallback target.
  static bool isClineRulesFallbackTarget(String relativePath) =>
      _forwardSlashes(relativePath).startsWith(clineRulesFallbackPrefix);

  /// Resolves a user-scope [relativePath], honoring [normalizedCopilotHomePath]
  /// for Copilot CLI targets (replaces `~/.copilot`).
  ///
  /// Returns null when the target cannot be resolved (no home for non-Copilot
  /// targets, or no Copilot home for Copilot targets when home is also absent).
  static String? resolveUserTargetPattern({
    required String relativePath,
    String? normalizedHomePath,
    String? normalizedCopilotHomePath,
  }) {
    if (normalizedCopilotHomePath != null &&
        isCopilotCliUserTarget(relativePath)) {
      final rest = _forwardSlashes(relativePath)
          .substring(copilotCliUserPrefix.length);
      return p.normalize(p.join(normalizedCopilotHomePath, rest));
    }
    if (normalizedHomePath == null) return null;
    return p.normalize(p.join(normalizedHomePath, relativePath));
  }

  static String _forwardSlashes(String path) =>
      path.replaceAll(_pathSeparatorBackslash, '/');

  /// Returns true if [actualNormalizedPath] matches [expectedPattern].
  ///
  /// `*` matches a single path segment; `**` matches zero or more segments
  /// (including across separators). A trailing `**/` may match zero segments
  /// so that `dir/**/*.ext` also matches direct children of `dir`.
  ///
  /// Both sides are compared with forward-slash separators so recursive
  /// patterns work when the actual path has normalized Windows backslashes.
  /// Matching is case-insensitive on Windows.
  ///
  /// [caseInsensitive] overrides that default. Null keeps the platform
  /// behavior; an explicit value lets tests exercise both arms on any runner.
  static bool isMatch(
    String expectedPattern,
    String actualNormalizedPath, {
    bool? caseInsensitive,
  }) {
    final ignoreCase = resolveCaseInsensitive(caseInsensitive: caseInsensitive);
    final expected = _canonicalizeForMatch(expectedPattern);
    final actual = _canonicalizeForMatch(actualNormalizedPath);
    if (!expected.contains('*')) {
      return exactMatch(expected, actual, ignoreCase: ignoreCase);
    }
    // Escape first, then restore glob wildcards. Handle `**/` before `**`
    // before `*` so nested globs keep correct semantics. After canonicalizing
    // to `/`, only forward-slash forms are needed.
    //
    // Case folding uses [foldAsciiCase] on both sides and a case-sensitive
    // regex, matching the exact arm's semantics. A case-insensitive regex
    // would fold Unicode, so a pattern written with a Kelvin sign would match
    // an ASCII letter and disagree with exact matching on the same path.
    final patternSource = ignoreCase ? foldAsciiCase(expected) : expected;
    final actualSource = ignoreCase ? foldAsciiCase(actual) : actual;
    final regexStr = RegExp.escape(patternSource)
        .replaceAll(r'\*\*/', '(?:.*/)?')
        .replaceAll(r'\*\*', '.*')
        .replaceAll(r'\*', '[^/]*');
    final regex = RegExp('^$regexStr\$');
    return regex.hasMatch(actualSource);
  }

  /// Normalizes [path] to forward slashes for glob comparison.
  static String _canonicalizeForMatch(String path) =>
      path.replaceAll(_pathSeparatorBackslash, '/');

  /// Matches a normalized absolute path against [catalog].
  ///
  /// Checks for an exact match against known user targets
  /// (if [normalizedHomePath] is provided) and known project targets
  /// (if [normalizedProjectRoots] are provided).
  /// If no exact match is found, treats it as a manual file and attempts
  /// to derive the format.
  /// Throws a [ValidationException] if the extension is unsupported.
  ///
  /// [caseInsensitive] overrides case-sensitivity for the target comparison,
  /// matching [isMatch]; null keeps the platform default.
  static RegistryMatchResult matchPath(
    String normalizedAbsolutePath, {
    required List<ToolDescriptor> catalog,
    String? normalizedHomePath,
    List<String> normalizedProjectRoots = const [],
    String? normalizedCopilotHomePath,
    bool enableClineRulesFallback = true,
    bool? caseInsensitive,
  }) {
    for (final descriptor in catalog) {
      for (final target in descriptor.targets) {
        if (target.scope == ConfigLocationScope.user) {
          final canResolveUserTarget =
              normalizedHomePath != null ||
              (normalizedCopilotHomePath != null &&
                  isCopilotCliUserTarget(target.relativePath));
          if (!canResolveUserTarget) continue;
          if (!enableClineRulesFallback &&
              isClineRulesFallbackTarget(target.relativePath)) {
            continue;
          }
          final expected = resolveUserTargetPattern(
            normalizedHomePath: normalizedHomePath,
            relativePath: target.relativePath,
            normalizedCopilotHomePath: normalizedCopilotHomePath,
          );
          if (expected == null) continue;
          if (isMatch(
            expected,
            normalizedAbsolutePath,
            caseInsensitive: caseInsensitive,
          )) {
            return RegistryMatchResult(
              descriptor: descriptor,
              scope: ConfigLocationScope.user,
              format: target.format,
              sourceLabel: descriptor.displayName,
              kind: target.kind,
              isPermissions: target.isPermissions,
            );
          }
        } else if (target.scope == ConfigLocationScope.project) {
          for (final root in normalizedProjectRoots) {
            final expected = p.normalize(p.join(root, target.relativePath));
            if (isMatch(
              expected,
              normalizedAbsolutePath,
              caseInsensitive: caseInsensitive,
            )) {
              return RegistryMatchResult(
                descriptor: descriptor,
                scope: ConfigLocationScope.project,
                format: target.format,
                sourceLabel: descriptor.displayName,
                kind: target.kind,
                isPermissions: target.isPermissions,
              );
            }
          }
        }
      }
    }

    final ext = p.extension(normalizedAbsolutePath).toLowerCase();
    ConfigFormat format;
    switch (ext) {
      case '.json':
        format = ConfigFormat.json;
      case '.jsonc':
        format = ConfigFormat.jsonc;
      case '.yaml':
      case '.yml':
        format = ConfigFormat.yaml;
      case '.toml':
        format = ConfigFormat.toml;
      case '.md':
        format = ConfigFormat.markdown;
      case '.mdc':
        // Cursor .mdc rule files resolve to text via the catalog project
        // target; keep the manual-path fallback identical so both paths agree.
        format = ConfigFormat.text;
      case '.txt':
      case '.rules':
        format = ConfigFormat.text;
      default:
        if (ext.isEmpty ||
            p.basename(normalizedAbsolutePath) == '.cursorrules') {
          format = ConfigFormat.text;
        } else {
          throw ValidationException(
            'Unsupported configuration file extension: $ext',
          );
        }
    }

    final ConfigSourceKind kind;
    switch (format) {
      case ConfigFormat.json:
      case ConfigFormat.jsonc:
      case ConfigFormat.yaml:
      case ConfigFormat.toml:
      case ConfigFormat.unknown:
        kind = ConfigSourceKind.structuredConfig;
      case ConfigFormat.markdown:
      case ConfigFormat.text:
        kind = ConfigSourceKind.instructionDocument;
    }

    return RegistryMatchResult(
      scope: ConfigLocationScope.manual,
      format: format,
      kind: kind,
      sourceLabel: 'Unknown configuration',
    );
  }
}
