import 'package:agents_config_helper/models/discovered_config.dart';
import 'package:agents_config_helper/models/tool_descriptor.dart';
import 'package:equatable/equatable.dart';
import 'package:path/path.dart' as p;

/// A display-only sidebar label for a discovered configuration.
class SidebarLabel extends Equatable {
  /// Creates a sidebar label.
  const new({required this.title, this.rootLabel});

  /// The project-root label, or null when the entry is not root-attributed.
  final String? rootLabel;

  /// The existing tool/file label.
  final String title;

  @override
  List<Object?> get props => [rootLabel, title];
}

/// Returns the most specific normalized project root containing [absolutePath].
///
/// Nested roots are supported, so the longest containing root wins even when an
/// outer root appears first in [projectRoots]. The returned root is normalized.
String? mostSpecificProjectRootFor({
  required String absolutePath,
  required List<String> projectRoots,
}) {
  final normalizedPath = p.normalize(absolutePath);
  String? mostSpecificRoot;
  var mostSpecificLength = -1;

  for (final root in projectRoots) {
    final normalizedRoot = p.normalize(root);
    if (!p.isWithin(normalizedRoot, normalizedPath)) continue;
    if (normalizedRoot.length > mostSpecificLength) {
      mostSpecificRoot = normalizedRoot;
      mostSpecificLength = normalizedRoot.length;
    }
  }

  return mostSpecificRoot;
}

/// Returns a display label for [item].
///
/// Project-scope entries receive a separate [SidebarLabel.rootLabel]; the title
/// remains the existing source label so callers can render it on its own line.
SidebarLabel sidebarLabelFor({
  required DiscoveredConfig item,
  required List<String> projectRoots,
  Map<String, String> projectRootAliases = const {},
}) {
  if (item.scope != ConfigLocationScope.project) {
    return SidebarLabel(title: item.sourceLabel);
  }

  final root = mostSpecificProjectRootFor(
    absolutePath: item.filePath,
    projectRoots: projectRoots,
  );
  if (root == null) {
    return SidebarLabel(title: item.sourceLabel);
  }

  // The map is recomputed per row, which is fine for the handful of roots a
  // sidebar holds; it keeps the call site a single expression and guarantees
  // every row sees the same collision-safe labelling.
  final labels = effectiveRootLabels(
    projectRoots: projectRoots,
    projectRootAliases: projectRootAliases,
  );

  return SidebarLabel(rootLabel: labels[root], title: item.sourceLabel);
}

/// Returns the derived (alias-free) label for each of [projectRoots].
///
/// Labels escalate parent segments until every root is distinct, so the result
/// is unique by construction. Keys and iteration order follow the normalized,
/// deduplicated input.
Map<String, String> derivedRootLabels(List<String> projectRoots) {
  final normalizedRoots = projectRoots.map(p.normalize).toSet().toList();
  if (normalizedRoots.isEmpty) return const {};

  final segmentsByRoot = {
    for (final root in normalizedRoots) root: _displaySegments(root),
  };
  final maxDepth = segmentsByRoot.values.fold<int>(
    0,
    (max, segments) => segments.length > max ? segments.length : max,
  );

  for (var depth = 1; depth <= maxDepth; depth++) {
    final candidates = {
      for (final root in normalizedRoots)
        root: _labelFromSegments(
          normalizedRoot: root,
          segments: segmentsByRoot[root]!,
          depth: depth,
        ),
    };
    if (candidates.values.toSet().length == normalizedRoots.length) {
      return candidates;
    }
  }

  // No depth separated them — for example two roots on different Windows
  // drives or shares whose relative segments are identical. Fall back to the
  // full normalized root, which is unique because the input is deduplicated.
  // Using the deepest segment label here would return the same text for both
  // and break the uniqueness that `effectiveRootLabels` depends on.
  return {for (final root in normalizedRoots) root: root};
}

/// Returns the display label for each root: its alias when unambiguous,
/// otherwise its derived label.
///
/// Aliases are compared case-sensitively, as displayed. When an alias collides
/// with another root's effective label, every aliased root involved is demoted
/// to its derived label and the set is re-checked, because demotion can itself
/// create a fresh collision. Each pass strictly shrinks the set of roots still
/// using an alias, and the all-derived state is unique, so the loop terminates
/// with a unique label per root.
Map<String, String> effectiveRootLabels({
  required List<String> projectRoots,
  Map<String, String> projectRootAliases = const {},
}) {
  final derived = derivedRootLabels(projectRoots);
  if (derived.isEmpty) return const {};

  final aliasByRoot = <String, String>{};
  for (final root in derived.keys) {
    final alias = projectRootAliases[root]?.trim();
    if (alias != null && alias.isNotEmpty) {
      aliasByRoot[root] = alias;
    }
  }
  if (aliasByRoot.isEmpty) return derived;

  final usingAlias = aliasByRoot.keys.toSet();
  while (usingAlias.isNotEmpty) {
    final labels = {
      for (final root in derived.keys)
        root: usingAlias.contains(root) ? aliasByRoot[root]! : derived[root]!,
    };
    final duplicates = _duplicateLabels(labels);
    if (duplicates.isEmpty) return labels;

    final demoted = usingAlias
        .where((root) => duplicates.contains(labels[root]))
        .toSet();
    if (demoted.isEmpty) break;
    usingAlias.removeAll(demoted);
  }

  return derived;
}

Set<String> _duplicateLabels(Map<String, String> labels) {
  final seen = <String>{};
  final duplicates = <String>{};
  for (final label in labels.values) {
    if (!seen.add(label)) duplicates.add(label);
  }
  return duplicates;
}

List<String> _displaySegments(String normalizedRoot) {
  final rootPrefix = p.rootPrefix(normalizedRoot);
  if (p.equals(rootPrefix, normalizedRoot)) {
    return const [];
  }
  final relativePath = p.relative(normalizedRoot, from: rootPrefix);
  return p
      .split(relativePath)
      .where(
        (segment) =>
            segment.isNotEmpty && segment != '/' && segment != p.separator,
      )
      .map(
        (segment) => p.style == p.Style.windows
            ? segment.replaceAll(r'\', '/')
            : segment,
      )
      .toList();
}

String _labelFromSegments({
  required String normalizedRoot,
  required List<String> segments,
  required int depth,
}) {
  if (segments.isEmpty) return normalizedRoot;
  final count = segments.length < depth ? segments.length : depth;
  return segments.sublist(segments.length - count).join('/');
}
