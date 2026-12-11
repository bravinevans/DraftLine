import 'dart:convert';
import 'package:screenplay_core/screenplay_core.dart';
import 'package:test/test.dart';

void main() {
  group('FountainCodec round-trip & metadata', () {
    test('encodes and decodes title page, scenes, dialogue, and revisions', () {
      final original = Screenplay(
        id: 'test-1',
        titlePage: const TitlePageMeta(
          title: 'THE LAST TRAIN OUT',
          credit: 'Written by',
          author: 'Bravin Evans',
          draftDate: 'November 2026',
        ),
        blocks: const [
          ScriptBlock(
            id: 'b1',
            type: BlockType.sceneHeading,
            text: 'INT. SUBWAY CAR - NIGHT',
            sceneNumber: '1',
          ),
          ScriptBlock(
            id: 'b2',
            type: BlockType.action,
            text: 'Fluorescent lights flicker overhead.',
          ),
          ScriptBlock(
            id: 'b3',
            type: BlockType.character,
            text: 'MAYA',
            revision: RevisionColor.blue,
          ),
          ScriptBlock(
            id: 'b4',
            type: BlockType.parenthetical,
            text: '(checking her watch)',
          ),
          ScriptBlock(
            id: 'b5',
            type: BlockType.dialogue,
            text: "If this stops at the next tunnel, we're walking.",
            revision: RevisionColor.blue,
          ),
          ScriptBlock(
            id: 'b6',
            type: BlockType.transition,
            text: 'CUT TO:',
          ),
        ],
        sceneMeta: const {
          'b1': SceneCard(
            sceneBlockId: 'b1',
            sceneNumber: 1,
            heading: 'INT. SUBWAY CAR - NIGHT',
            synopsis: 'Maya realizes the train is stalling.',
          ),
        },
        updatedAt: DateTime(2026, 11, 29),
      );

      final fountainText = FountainCodec.encode(original);
      expect(fountainText, contains('Title: THE LAST TRAIN OUT'));
      expect(fountainText, contains('INT. SUBWAY CAR - NIGHT #1#'));
      expect(fountainText, contains('= Maya realizes the train is stalling.'));
      expect(fountainText, contains('/* REV:blue */'));

      final decoded = FountainCodec.decode(fountainText);
      expect(decoded.title, 'THE LAST TRAIN OUT');
      expect(decoded.titlePage.author, 'Bravin Evans');
      expect(decoded.blocks.length, 6);
      expect(decoded.blocks[0].type, BlockType.sceneHeading);
      expect(decoded.blocks[2].type, BlockType.character);
      expect(decoded.blocks[2].revision, RevisionColor.blue);
      expect(decoded.blocks[3].type, BlockType.parenthetical);
      expect(decoded.blocks[4].type, BlockType.dialogue);
      expect(decoded.blocks[5].type, BlockType.transition);
      expect(
        decoded.sceneMeta[decoded.blocks[0].id]?.synopsis,
        'Maya realizes the train is stalling.',
      );
    });
  });

  group('HollywoodPaginator & Exporters', () {
    test('calculates WGA 1/8th-page metrics and builds scene cards', () {
      final blocks = [
        const ScriptBlock(
          id: 's1',
          type: BlockType.sceneHeading,
          text: 'INT. LAB - DAY',
        ),
        ScriptBlock(
          id: 'a1',
          type: BlockType.action,
          text: List.filled(30, 'A dense block of screenplay action text.').join(' '),
        ),
      ];

      final summary = HollywoodPaginator.paginate(blocks);
      expect(summary.totalEighths, greaterThanOrEqualTo(3));
      expect(summary.formattedPageCount, contains('/8 pg'));

      final cards = HollywoodPaginator.buildSceneCards(
        blocks: blocks,
        existingMeta: const {},
      );
      expect(cards.length, 1);
      expect(cards.first.heading, 'INT. LAB - DAY');
    });

    test('exports valid Final Draft XML (.fdx) and non-empty PDF bytes', () async {
      final script = FountainCodec.decode('''
Title: SIGNAL LOST
Author: Bravin Evans

EXT. ROOFTOP - NIGHT

Rain hammers the relay dish.

KAI
We only get one shot at this window.
''');

      final fdx = FdxExporter.export(script);
      expect(fdx, contains('<FinalDraft DocumentType="Script"'));
      expect(fdx, contains('<Paragraph Type="Scene Heading"'));
      expect(fdx, contains('<Paragraph Type="Character">'));
      expect(fdx, contains('SIGNAL LOST'));

      final pdfBytes = await PdfExporter.export(
        script,
        watermarkText: 'CONFIDENTIAL DRAFT',
      );
      expect(pdfBytes.length, greaterThan(1000));
      expect(ascii.decode(pdfBytes.sublist(0, 5)), '%PDF-');
    });
  
    test('renders locked A/B scene numbers in PDF export', () async {
      final lockedScript = Screenplay(
        id: 'locked-pdf',
        titlePage: const TitlePageMeta(title: 'LOCK TEST', author: 'Bravin Evans'),
        scenesLocked: true,
        blocks: const [
          ScriptBlock(
            id: 's1',
            type: BlockType.sceneHeading,
            text: 'INT. BUNKER - NIGHT',
            sceneNumber: '1A',
          ),
        ],
        updatedAt: DateTime(2026, 12, 12),
      );
      final bytes = await PdfExporter.export(lockedScript, includeTitlePage: false);
      expect(bytes.length, greaterThan(500));
    });
});
}
