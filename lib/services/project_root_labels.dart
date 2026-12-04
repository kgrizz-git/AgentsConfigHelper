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

  return SidebarLabel(
    rootLabel: _rootLabelFor(root, projectRoots),
    title: item.sourceLabel,
  );
}

String _rootLabelFor(String normalizedRoot, List<String> projectRoots) {
  final normalizedRoots = projectRoots.map(p.normalize).toSet().toList();
  final segmentsByRoot = {
    for (final root in normalizedRoots) root: _displaySegments(root),
  };
  final maxDepth = segmentsByRoot.values.fold<int>(
    0,
    (max, segments) => segments.length > max ? segments.length : max,
  );

  for (var depth = 1; depth <= maxDepth; depth++) {
    final candidate = _labelFromSegments(
      normalizedRoot: normalizedRoot,
      segments: segmentsByRoot[normalizedRoot]!,
      depth: depth,
    );
    final candidates = {
      for (final root in normalizedRoots)
        _labelFromSegments(
          normalizedRoot: root,
          segments: segmentsByRoot[root]!,
          depth: depth,
        ),
    };
    if (candidates.length == normalizedRoots.length) {
      return candidate;
    }
  }

  return normalizedRoot;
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
