enum BlockType {
  sceneHeading,
  action,
  character,
  dialogue,
  parenthetical,
  transition,
}

enum RevisionColor {
  white,
  blue,
  pink,
  yellow,
  green,
  goldenrod,
  buff,
  salmon,
}

class ScriptBlock {
  const ScriptBlock({
    required this.id,
    required this.type,
    required this.text,
    this.revision,
    this.sceneNumber,
  });

  final String id;
  final BlockType type;
  final String text;
  final RevisionColor? revision;
  final String? sceneNumber;

  bool get isRevised => revision != null && revision != RevisionColor.white;

  ScriptBlock copyWith({
    String? id,
    BlockType? type,
    String? text,
    RevisionColor? revision,
    String? sceneNumber,
  }) {
    return ScriptBlock(
      id: id ?? this.id,
      type: type ?? this.type,
      text: text ?? this.text,
      revision: revision ?? this.revision,
      sceneNumber: sceneNumber ?? this.sceneNumber,
    );
  }
}
