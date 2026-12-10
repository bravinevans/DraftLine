import '../models/screenplay.dart';
import '../models/script_block.dart';

class FdxImporter {
  static Screenplay import(
    String xmlContent, {
    required String id,
    String fallbackTitle = 'UNTITLED SCRIPT',
  }) {
    final normalized = xmlContent.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

    final titlePageMatch = RegExp(
      r'<TitlePage\b[^>]*>([\s\S]*?)</TitlePage>',
      caseSensitive: false,
    ).firstMatch(normalized);

    final bodyXml = titlePageMatch != null
        ? normalized.replaceRange(titlePageMatch.start, titlePageMatch.end, '')
        : normalized;

    final contentMatch = RegExp(
      r'<Content\b[^>]*>([\s\S]*?)</Content>',
      caseSensitive: false,
    ).firstMatch(bodyXml);
    final scriptContentXml = contentMatch?.group(1) ?? bodyXml;

    final paragraphRegex = RegExp(
      r'<Paragraph\b([^>]*)>([\s\S]*?)</Paragraph>',
      caseSensitive: false,
    );
    final textRunRegex = RegExp(
      r'<Text\b[^>]*>([\s\S]*?)</Text>',
      caseSensitive: false,
    );

    final blocks = <ScriptBlock>[];
    var index = 0;

    for (final match in paragraphRegex.allMatches(scriptContentXml)) {
      final attrs = match.group(1) ?? '';
      final innerXml = match.group(2) ?? '';

      final rawType = _extractAttr(attrs, 'Type');
      final blockType = _mapFdxType(rawType);

      final textBuffer = StringBuffer();
      for (final tMatch in textRunRegex.allMatches(innerXml)) {
        textBuffer.write(_unescapeXml(tMatch.group(1) ?? ''));
      }
      var text = textBuffer.toString().trim();
      if (text.isEmpty) continue;

      if (blockType == BlockType.sceneHeading ||
          blockType == BlockType.character ||
          blockType == BlockType.transition) {
        text = text.toUpperCase();
      } else if (blockType == BlockType.parenthetical &&
          !text.startsWith('(')) {
        text = '($text)';
      }

      final sceneNumber = blockType == BlockType.sceneHeading
          ? _extractAttr(attrs, 'Number')
          : null;
      final revision = _mapRevisionId(_extractAttr(attrs, 'RevisionID'));

      blocks.add(
        ScriptBlock(
          id: 'b_${id}_${index++}',
          type: blockType,
          text: text,
          sceneNumber: (sceneNumber != null && sceneNumber.trim().isNotEmpty)
              ? sceneNumber.trim()
              : null,
          revision: revision,
        ),
      );
    }

    if (blocks.isEmpty) {
      blocks.add(
        ScriptBlock(
          id: 'b_${id}_0',
          type: BlockType.sceneHeading,
          text: 'INT. LOCATION - DAY',
        ),
      );
    }

    final titlePage = _parseTitlePage(
      titlePageMatch?.group(1),
      paragraphRegex,
      textRunRegex,
      fallbackTitle,
    );

    return Screenplay(
      id: id,
      titlePage: titlePage,
      blocks: blocks,
      updatedAt: DateTime.now(),
    );
  }

  static TitlePageMeta _parseTitlePage(
    String? titlePageXml,
    RegExp paragraphRegex,
    RegExp textRunRegex,
    String fallbackTitle,
  ) {
    final cleanFallback = fallbackTitle.trim().isNotEmpty
        ? fallbackTitle.trim().toUpperCase()
        : 'UNTITLED SCRIPT';

    if (titlePageXml == null || titlePageXml.trim().isEmpty) {
      return TitlePageMeta(title: cleanFallback);
    }

    final lines = <String>[];
    for (final match in paragraphRegex.allMatches(titlePageXml)) {
      final innerXml = match.group(2) ?? '';
      final buf = StringBuffer();
      for (final tMatch in textRunRegex.allMatches(innerXml)) {
        buf.write(_unescapeXml(tMatch.group(1) ?? ''));
      }
      final line = buf.toString().trim();
      if (line.isNotEmpty) {
        lines.add(line);
      }
    }

    if (lines.isEmpty) {
      return TitlePageMeta(title: cleanFallback);
    }

    final title = lines[0].toUpperCase();
    var credit = 'Written by';
    var author = '';
    var draftDate = '';
    var contact = '';

    var cursor = 1;
    if (cursor < lines.length &&
        RegExp(r'^(written by|by|screenplay by|story by)', caseSensitive: false)
            .hasMatch(lines[cursor])) {
      credit = lines[cursor];
      cursor++;
    }
    if (cursor < lines.length) {
      author = lines[cursor];
      cursor++;
    }
    if (cursor < lines.length) {
      draftDate = lines[cursor];
      cursor++;
    }
    if (cursor < lines.length) {
      contact = lines.sublist(cursor).join('\n');
    }

    return TitlePageMeta(
      title: title.isNotEmpty ? title : cleanFallback,
      credit: credit,
      author: author,
      draftDate: draftDate,
      contact: contact,
    );
  }

  static String? _extractAttr(String attrs, String name) {
    final match = RegExp(
      '$name\\s*=\\s*"([^"]*)"',
      caseSensitive: false,
    ).firstMatch(attrs);
    return match == null ? null : _unescapeXml(match.group(1) ?? '');
  }

  static BlockType _mapFdxType(String? rawType) {
    switch ((rawType ?? '').trim().toLowerCase()) {
      case 'scene heading':
        return BlockType.sceneHeading;
      case 'character':
        return BlockType.character;
      case 'dialogue':
        return BlockType.dialogue;
      case 'parenthetical':
        return BlockType.parenthetical;
      case 'transition':
        return BlockType.transition;
      case 'action':
      case 'general':
      case 'shot':
      default:
        return BlockType.action;
    }
  }

  static RevisionColor? _mapRevisionId(String? rawId) {
    switch ((rawId ?? '').trim()) {
      case '1':
        return RevisionColor.blue;
      case '2':
        return RevisionColor.pink;
      case '3':
        return RevisionColor.yellow;
      case '4':
        return RevisionColor.green;
      case '5':
        return RevisionColor.goldenrod;
      case '6':
        return RevisionColor.buff;
      case '7':
        return RevisionColor.salmon;
      default:
        return null;
    }
  }

  static String _unescapeXml(String input) {
    return input
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAllMapped(
          RegExp(r'&#(\d+);'),
          (m) => String.fromCharCode(int.tryParse(m.group(1)!) ?? 32),
        )
        .replaceAllMapped(
          RegExp(r'&#x([0-9a-fA-F]+);'),
          (m) => String.fromCharCode(int.tryParse(m.group(1)!, radix: 16) ?? 32),
        )
        .replaceAll('&amp;', '&');
  }
}
