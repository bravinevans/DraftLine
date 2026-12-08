import '../models/scene_card.dart';
import '../models/screenplay.dart';
import '../models/script_block.dart';

class FountainCodec {
  static final RegExp _scenePrefix = RegExp(
    r'^(INT\.|EXT\.|INT\./EXT\.|I/E\.|EST\.|\.)',
    caseSensitive: false,
  );

  static final RegExp _transitionSuffix = RegExp(
    r'(TO:|FADE IN:|FADE OUT\.|CUT TO BLACK\.)$',
  );

  static String encode(Screenplay script) {
    final buf = StringBuffer();

    // Title page key-value header
    buf.writeln('Title: ${script.titlePage.title}');
    if (script.titlePage.credit.trim().isNotEmpty) {
      buf.writeln('Credit: ${script.titlePage.credit}');
    }
    if (script.titlePage.author.trim().isNotEmpty) {
      buf.writeln('Author: ${script.titlePage.author}');
    }
    if (script.titlePage.draftDate.trim().isNotEmpty) {
      buf.writeln('Draft date: ${script.titlePage.draftDate}');
    }
    if (script.titlePage.contact.trim().isNotEmpty) {
      buf.writeln('Contact: ${script.titlePage.contact}');
    }
    buf.writeln();

    for (var i = 0; i < script.blocks.length; i++) {
      final b = script.blocks[i];
      final text = b.text.trim();
      if (text.isEmpty) continue;

      if (b.isRevised) {
        buf.writeln('/* REV:${b.revision!.name} */');
      }

      switch (b.type) {
        case BlockType.sceneHeading:
          final upper = text.toUpperCase();
          final needsForce = !_scenePrefix.hasMatch(upper);
          final headingLine = needsForce ? '.$upper' : upper;
          final sceneNum = b.sceneNumber != null && b.sceneNumber!.isNotEmpty
              ? ' #${b.sceneNumber}#'
              : '';
          buf.writeln('$headingLine$sceneNum');
          final meta = script.sceneMeta[b.id];
          if (meta != null && meta.synopsis.trim().isNotEmpty) {
            buf.writeln('= ${meta.synopsis.trim()}');
          }
          buf.writeln();
        case BlockType.action:
          buf.writeln(text);
          buf.writeln();
        case BlockType.character:
          final upper = text.toUpperCase();
          final needsAt = upper != text;
          buf.writeln(needsAt ? '@$upper' : upper);
        case BlockType.parenthetical:
          final wrapped = text.startsWith('(') ? text : '($text)';
          buf.writeln(wrapped);
        case BlockType.dialogue:
          buf.writeln(text);
          final nextIsSpeech = i + 1 < script.blocks.length &&
              (script.blocks[i + 1].type == BlockType.parenthetical ||
                  script.blocks[i + 1].type == BlockType.dialogue);
          if (!nextIsSpeech) {
            buf.writeln();
          }
        case BlockType.transition:
          final upper = text.toUpperCase();
          final needsGreater = !_transitionSuffix.hasMatch(upper);
          buf.writeln(needsGreater ? '> $upper' : upper);
          buf.writeln();
      }
    }

    return '${buf.toString().trimRight()}\n';
  }

  static Screenplay decode(
    String raw, {
    String? id,
    String fallbackTitle = 'IMPORTED SCRIPT',
  }) {
    final normalized = raw.replaceAll('\r\n', '\n');
    final lines = normalized.split('\n');

    var title = fallbackTitle;
    var credit = 'Written by';
    var author = '';
    var draftDate = '';
    var contact = '';

    var startIndex = 0;
    // Parse leading Title Page block if first non-empty line is Key: Value
    while (startIndex < lines.length && lines[startIndex].trim().isEmpty) {
      startIndex++;
    }
    if (startIndex < lines.length &&
        RegExp(r'^(Title|Credit|Author|Authors|Source|Draft date|Contact):',
                caseSensitive: false)
            .hasMatch(lines[startIndex].trim())) {
      while (startIndex < lines.length && lines[startIndex].trim().isNotEmpty) {
        final line = lines[startIndex].trim();
        final idx = line.indexOf(':');
        if (idx > 0) {
          final key = line.substring(0, idx).trim().toLowerCase();
          final val = line.substring(idx + 1).trim();
          if (key == 'title') title = val;
          if (key == 'credit') credit = val;
          if (key == 'author' || key == 'authors') author = val;
          if (key == 'draft date') draftDate = val;
          if (key == 'contact') contact = val;
        }
        startIndex++;
      }
    }

    final blocks = <ScriptBlock>[];
    final sceneMeta = <String, SceneCard>{};
    RevisionColor? pendingRevision;
    String? lastSceneBlockId;
    var sceneCounter = 0;
    var inDialogueBlock = false;
    var counter = 0;

    String nextId() {
      counter++;
      return 'blk_$counter';
    }

    for (var i = startIndex; i < lines.length; i++) {
      final rawLine = lines[i];
      final trimmed = rawLine.trim();

      if (trimmed.isEmpty) {
        inDialogueBlock = false;
        continue;
      }

      // Revision metadata comment
      final revMatch = RegExp(r'^/\*\s*REV:([a-zA-Z]+)\s*\*/$').firstMatch(trimmed);
      if (revMatch != null) {
        final name = revMatch.group(1)!.toLowerCase();
        pendingRevision = RevisionColor.values.firstWhere(
          (e) => e.name == name,
          orElse: () => RevisionColor.white,
        );
        continue;
      }

      // Synopsis line (= Synopsis) attached to preceding scene
      if (trimmed.startsWith('=') && !trimmed.startsWith('===')) {
        if (lastSceneBlockId != null) {
          final existing = sceneMeta[lastSceneBlockId];
          if (existing != null) {
            sceneMeta[lastSceneBlockId] = existing.copyWith(
              synopsis: trimmed.substring(1).trim(),
            );
          }
        }
        continue;
      }

      // Forced or standard Scene Heading
      if (_scenePrefix.hasMatch(trimmed) && !trimmed.startsWith('..')) {
        sceneCounter++;
        var clean = trimmed.startsWith('.') ? trimmed.substring(1).trim() : trimmed;
        String? sceneNum;
        final numMatch = RegExp(r'\s+#([^#]+)#\s*$').firstMatch(clean);
        if (numMatch != null) {
          sceneNum = numMatch.group(1)!.trim();
          clean = clean.substring(0, numMatch.start).trim();
        }
        final blkId = nextId();
        blocks.add(
          ScriptBlock(
            id: blkId,
            type: BlockType.sceneHeading,
            text: clean.toUpperCase(),
            revision: pendingRevision,
            sceneNumber: sceneNum ?? '$sceneCounter',
          ),
        );
        sceneMeta[blkId] = SceneCard(
          sceneBlockId: blkId,
          sceneNumber: sceneCounter,
          heading: clean.toUpperCase(),
        );
        lastSceneBlockId = blkId;
        pendingRevision = null;
        inDialogueBlock = false;
        continue;
      }

      // Transition
      if ((trimmed.startsWith('>') && !trimmed.endsWith('<')) ||
          (_transitionSuffix.hasMatch(trimmed) && trimmed == trimmed.toUpperCase())) {
        final clean = trimmed.startsWith('>') ? trimmed.substring(1).trim() : trimmed;
        blocks.add(
          ScriptBlock(
            id: nextId(),
            type: BlockType.transition,
            text: clean.toUpperCase(),
            revision: pendingRevision,
          ),
        );
        pendingRevision = null;
        inDialogueBlock = false;
        continue;
      }

      // Parenthetical inside dialogue
      if (inDialogueBlock && trimmed.startsWith('(') && trimmed.endsWith(')')) {
        blocks.add(
          ScriptBlock(
            id: nextId(),
            type: BlockType.parenthetical,
            text: trimmed,
            revision: pendingRevision,
          ),
        );
        pendingRevision = null;
        continue;
      }

      // Dialogue line following Character or Parenthetical
      if (inDialogueBlock) {
        blocks.add(
          ScriptBlock(
            id: nextId(),
            type: BlockType.dialogue,
            text: trimmed,
            revision: pendingRevision,
          ),
        );
        pendingRevision = null;
        continue;
      }

      // Character cue (all caps followed by non-empty line, or forced @CHARACTER)
      final nextNonEmpty = (i + 1 < lines.length) ? lines[i + 1].trim().isNotEmpty : false;
      final isForcedChar = trimmed.startsWith('@');
      final isShotHeading = RegExp(
        r'^(?:NEW ANGLE|ANGLE ON|CLOSE ON|CLOSE UP|WIDE SHOT|POV|INSERT|BACK TO)\b',
      ).hasMatch(trimmed);
      final isAllCapsChar = !trimmed.startsWith('!') &&
          !isShotHeading &&
          trimmed.length <= 42 &&
          trimmed == trimmed.toUpperCase() &&
          RegExp(r'[A-Z]').hasMatch(trimmed) &&
          nextNonEmpty;

      if (isForcedChar || isAllCapsChar) {
        final clean = isForcedChar ? trimmed.substring(1).trim() : trimmed;
        blocks.add(
          ScriptBlock(
            id: nextId(),
            type: BlockType.character,
            text: clean.toUpperCase(),
            revision: pendingRevision,
          ),
        );
        pendingRevision = null;
        inDialogueBlock = true;
        continue;
      }

      // Default: Action
      final actionText = trimmed.startsWith('!') ? trimmed.substring(1).trim() : trimmed;
      blocks.add(
        ScriptBlock(
          id: nextId(),
          type: BlockType.action,
          text: actionText,
          revision: pendingRevision,
        ),
      );
      pendingRevision = null;
      inDialogueBlock = false;
    }

    return Screenplay(
      id: id ?? 'script_${DateTime.now().millisecondsSinceEpoch}',
      titlePage: TitlePageMeta(
        title: title,
        credit: credit,
        author: author,
        draftDate: draftDate,
        contact: contact,
      ),
      blocks: blocks.isEmpty
          ? [const ScriptBlock(id: 'blk_1', type: BlockType.sceneHeading, text: '')]
          : blocks,
      sceneMeta: sceneMeta,
      updatedAt: DateTime.now(),
    );
  }
}
