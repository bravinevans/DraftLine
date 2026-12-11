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
    bool clearRevision = false,
    String? sceneNumber,
    bool clearSceneNumber = false,
  }) {
    return ScriptBlock(
      id: id ?? this.id,
      type: type ?? this.type,
      text: text ?? this.text,
      revision: clearRevision ? null : (revision ?? this.revision),
      sceneNumber:
          clearSceneNumber ? null : (sceneNumber ?? this.sceneNumber),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'text': text,
        if (revision != null) 'revision': revision!.name,
        if (sceneNumber != null) 'sceneNumber': sceneNumber,
      };

  factory ScriptBlock.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'action';
    final revName = json['revision'] as String?;
    return ScriptBlock(
      id: json['id'] as String? ?? 'b_${DateTime.now().microsecondsSinceEpoch}',
      type: BlockType.values.firstWhere(
        (e) => e.name == typeName,
        orElse: () => BlockType.action,
      ),
      text: json['text'] as String? ?? '',
      revision: revName == null
          ? null
          : RevisionColor.values.firstWhere(
              (e) => e.name == revName,
              orElse: () => RevisionColor.white,
            ),
      sceneNumber: json['sceneNumber'] as String?,
    );
  }
}
