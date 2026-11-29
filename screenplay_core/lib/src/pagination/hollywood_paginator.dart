import 'dart:math' as math;
import '../models/scene_card.dart';
import '../models/script_block.dart';

class PaginationSummary {
  const PaginationSummary({
    required this.totalLines,
    required this.totalEighths,
    required this.exactPages,
    required this.sceneEighths,
  });

  final int totalLines;
  final int totalEighths;
  final double exactPages;
  final Map<String, int> sceneEighths;

  String get formattedPageCount {
    final whole = totalEighths ~/ 8;
    final rem = totalEighths % 8;
    if (totalEighths == 0) return '0/8 pg';
    if (whole == 0) return '$rem/8 pg';
    if (rem == 0) return '$whole pg';
    return '$whole $rem/8 pg';
  }
}

class HollywoodPaginator {
  // Standard WGA US Letter Courier 12pt page holds ~55 lines
  static const int linesPerPage = 55;

  static int estimateBlockLines(ScriptBlock block) {
    final text = block.text.trim();
    if (text.isEmpty) return 0;

    final int wrapWidth;
    final int spacingBefore;

    switch (block.type) {
      case BlockType.sceneHeading:
        wrapWidth = 60;
        spacingBefore = 2;
      case BlockType.action:
        wrapWidth = 60;
        spacingBefore = 1;
      case BlockType.character:
        wrapWidth = 38;
        spacingBefore = 1;
      case BlockType.parenthetical:
        wrapWidth = 25;
        spacingBefore = 0;
      case BlockType.dialogue:
        wrapWidth = 35;
        spacingBefore = 0;
      case BlockType.transition:
        wrapWidth = 20;
        spacingBefore = 1;
    }

    final wrappedLines = (text.length / wrapWidth).ceil().clamp(1, 500);
    return spacingBefore + wrappedLines;
  }

  static PaginationSummary paginate(List<ScriptBlock> blocks) {
    var totalLines = 0;
    final sceneLineCounts = <String, int>{};
    String? currentSceneId;

    for (final b in blocks) {
      if (b.type == BlockType.sceneHeading) {
        currentSceneId = b.id;
        sceneLineCounts.putIfAbsent(b.id, () => 0);
      }
      final lines = estimateBlockLines(b);
      totalLines += lines;
      if (currentSceneId != null) {
        sceneLineCounts[currentSceneId] = (sceneLineCounts[currentSceneId] ?? 0) + lines;
      }
    }

    final totalEighths = totalLines == 0
        ? 0
        : math.max(1, ((totalLines / linesPerPage) * 8).round());

    final sceneEighths = <String, int>{};
    for (final entry in sceneLineCounts.entries) {
      final eighths = math.max(1, ((entry.value / linesPerPage) * 8).round());
      sceneEighths[entry.key] = eighths;
    }

    return PaginationSummary(
      totalLines: totalLines,
      totalEighths: totalEighths,
      exactPages: totalLines / linesPerPage,
      sceneEighths: sceneEighths,
    );
  }

  static List<SceneCard> buildSceneCards({
    required List<ScriptBlock> blocks,
    required Map<String, SceneCard> existingMeta,
  }) {
    final summary = paginate(blocks);
    final cards = <SceneCard>[];
    var sceneNum = 0;

    for (final b in blocks) {
      if (b.type == BlockType.sceneHeading) {
        sceneNum++;
        final prev = existingMeta[b.id];
        final eighths = summary.sceneEighths[b.id] ?? 1;
        cards.add(
          SceneCard(
            sceneBlockId: b.id,
            sceneNumber: sceneNum,
            heading: b.text.trim().isEmpty ? 'UNTITLED SCENE' : b.text.trim().toUpperCase(),
            synopsis: prev?.synopsis ?? '',
            act: prev?.act ?? 1,
            beatColor: prev?.beatColor ?? BeatColor.neutral,
            eighths: eighths,
          ),
        );
      }
    }

    return cards;
  }
}
