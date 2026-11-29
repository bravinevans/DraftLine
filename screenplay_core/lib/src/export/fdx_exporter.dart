import '../models/screenplay.dart';
import '../models/script_block.dart';

class FdxExporter {
  static String export(Screenplay script) {
    final buf = StringBuffer();
    buf.writeln('<?xml version="1.0" encoding="UTF-8" standalone="no" ?>');
    buf.writeln('<FinalDraft DocumentType="Script" Template="No" Version="5">');
    buf.writeln('  <Content>');

    for (final b in script.blocks) {
      final text = b.text.trim();
      if (text.isEmpty) continue;

      final fdxType = _mapBlockType(b.type);
      final revAttr = b.isRevised ? ' RevisionID="${_revisionId(b.revision!)}"' : '';
      final numAttr = (b.type == BlockType.sceneHeading && b.sceneNumber != null)
          ? ' Number="${_escapeXml(b.sceneNumber!)}"'
          : '';

      buf.writeln('    <Paragraph Type="$fdxType"$numAttr$revAttr>');
      final formattedText = switch (b.type) {
        BlockType.sceneHeading || BlockType.character || BlockType.transition =>
          text.toUpperCase(),
        BlockType.parenthetical => text.startsWith('(') ? text : '($text)',
        _ => text,
      };
      buf.writeln('      <Text>${_escapeXml(formattedText)}</Text>');
      buf.writeln('    </Paragraph>');
    }

    buf.writeln('  </Content>');
    buf.writeln('  <TitlePage>');
    buf.writeln('    <Content>');
    buf.writeln('      <Paragraph Alignment="Center"><Text>${_escapeXml(script.titlePage.title.toUpperCase())}</Text></Paragraph>');
    if (script.titlePage.credit.isNotEmpty) {
      buf.writeln('      <Paragraph Alignment="Center"><Text>${_escapeXml(script.titlePage.credit)}</Text></Paragraph>');
    }
    if (script.titlePage.author.isNotEmpty) {
      buf.writeln('      <Paragraph Alignment="Center"><Text>${_escapeXml(script.titlePage.author)}</Text></Paragraph>');
    }
    if (script.titlePage.draftDate.isNotEmpty) {
      buf.writeln('      <Paragraph Alignment="Left"><Text>${_escapeXml(script.titlePage.draftDate)}</Text></Paragraph>');
    }
    if (script.titlePage.contact.isNotEmpty) {
      buf.writeln('      <Paragraph Alignment="Left"><Text>${_escapeXml(script.titlePage.contact)}</Text></Paragraph>');
    }
    buf.writeln('    </Content>');
    buf.writeln('  </TitlePage>');
    buf.writeln('</FinalDraft>');
    return buf.toString();
  }

  static String _mapBlockType(BlockType type) {
    return switch (type) {
      BlockType.sceneHeading => 'Scene Heading',
      BlockType.action => 'Action',
      BlockType.character => 'Character',
      BlockType.dialogue => 'Dialogue',
      BlockType.parenthetical => 'Parenthetical',
      BlockType.transition => 'Transition',
    };
  }

  static int _revisionId(RevisionColor color) {
    return switch (color) {
      RevisionColor.white => 0,
      RevisionColor.blue => 1,
      RevisionColor.pink => 2,
      RevisionColor.yellow => 3,
      RevisionColor.green => 4,
      RevisionColor.goldenrod => 5,
      RevisionColor.buff => 6,
      RevisionColor.salmon => 7,
    };
  }

  static String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}
