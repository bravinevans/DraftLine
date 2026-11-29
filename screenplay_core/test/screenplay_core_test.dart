import 'package:screenplay_core/screenplay_core.dart';
import 'package:test/test.dart';

void main() {
  test('ScriptBlock tracks revision state accurately', () {
    const draftBlock = ScriptBlock(
      id: 'b1',
      type: BlockType.sceneHeading,
      text: 'INT. STUDIO - NIGHT',
    );
    expect(draftBlock.isRevised, isFalse);

    final blueBlock = draftBlock.copyWith(revision: RevisionColor.blue);
    expect(blueBlock.isRevised, isTrue);
    expect(blueBlock.text, 'INT. STUDIO - NIGHT');
  });
}
