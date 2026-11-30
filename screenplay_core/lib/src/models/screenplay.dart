import 'dart:convert';
import 'breakdown_tag.dart';
import 'scene_card.dart';
import 'script_block.dart';

class TitlePageMeta {
  const TitlePageMeta({
    this.title = 'UNTITLED SCRIPT',
    this.credit = 'Written by',
    this.author = '',
    this.draftDate = '',
    this.contact = '',
  });

  final String title;
  final String credit;
  final String author;
  final String draftDate;
  final String contact;

  TitlePageMeta copyWith({
    String? title,
    String? credit,
    String? author,
    String? draftDate,
    String? contact,
  }) {
    return TitlePageMeta(
      title: title ?? this.title,
      credit: credit ?? this.credit,
      author: author ?? this.author,
      draftDate: draftDate ?? this.draftDate,
      contact: contact ?? this.contact,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'credit': credit,
        'author': author,
        'draftDate': draftDate,
        'contact': contact,
      };

  factory TitlePageMeta.fromJson(Map<String, dynamic> json) {
    return TitlePageMeta(
      title: json['title'] as String? ?? 'UNTITLED SCRIPT',
      credit: json['credit'] as String? ?? 'Written by',
      author: json['author'] as String? ?? '',
      draftDate: json['draftDate'] as String? ?? '',
      contact: json['contact'] as String? ?? '',
    );
  }
}

class ScriptSnapshot {
  const ScriptSnapshot({
    required this.id,
    required this.label,
    required this.createdAt,
    required this.blocks,
  });

  final String id;
  final String label;
  final DateTime createdAt;
  final List<ScriptBlock> blocks;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'createdAt': createdAt.toIso8601String(),
        'blocks': blocks.map((b) => b.toJson()).toList(),
      };

  factory ScriptSnapshot.fromJson(Map<String, dynamic> json) {
    final rawBlocks = json['blocks'] as List<dynamic>? ?? const [];
    return ScriptSnapshot(
      id: json['id'] as String? ?? 'snap_${DateTime.now().millisecondsSinceEpoch}',
      label: json['label'] as String? ?? 'Draft Snapshot',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      blocks: rawBlocks
          .map((e) => ScriptBlock.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class Screenplay {
  const Screenplay({
    required this.id,
    required this.titlePage,
    required this.blocks,
    this.sceneMeta = const {},
    this.breakdownTags = const [],
    this.activeRevision = RevisionColor.white,
    required this.updatedAt,
    this.snapshots = const [],
    this.scenesLocked = false,
  });

  final String id;
  final TitlePageMeta titlePage;
  final List<ScriptBlock> blocks;
  final Map<String, SceneCard> sceneMeta;
  final List<BreakdownTag> breakdownTags;
  final RevisionColor activeRevision;
  final DateTime updatedAt;
  final List<ScriptSnapshot> snapshots;
  final bool scenesLocked;

  String get title => titlePage.title;

  int get sceneCount =>
      blocks.where((b) => b.type == BlockType.sceneHeading && b.text.trim().isNotEmpty).length;

  int get wordCount {
    final joined = blocks.map((b) => b.text.trim()).where((t) => t.isNotEmpty).join(' ');
    if (joined.isEmpty) return 0;
    return joined.split(RegExp(r'\s+')).length;
  }

  List<String> get uniqueCharacters {
    final seen = <String>{};
    final result = <String>[];
    for (final b in blocks) {
      if (b.type == BlockType.character) {
        final normalized = b.text
            .trim()
            .toUpperCase()
            .replaceAll(RegExp(r"\s*\((V\.O\.|O\.S\.|O\.C\.|CONT'D)\)\s*$"), '');
        if (normalized.isNotEmpty && seen.add(normalized)) {
          result.add(normalized);
        }
      }
    }
    return result;
  }

  Screenplay copyWith({
    String? id,
    TitlePageMeta? titlePage,
    List<ScriptBlock>? blocks,
    Map<String, SceneCard>? sceneMeta,
    List<BreakdownTag>? breakdownTags,
    RevisionColor? activeRevision,
    DateTime? updatedAt,
    List<ScriptSnapshot>? snapshots,
    bool? scenesLocked,
  }) {
    return Screenplay(
      id: id ?? this.id,
      titlePage: titlePage ?? this.titlePage,
      blocks: blocks ?? this.blocks,
      sceneMeta: sceneMeta ?? this.sceneMeta,
      breakdownTags: breakdownTags ?? this.breakdownTags,
      activeRevision: activeRevision ?? this.activeRevision,
      updatedAt: updatedAt ?? this.updatedAt,
      snapshots: snapshots ?? this.snapshots,
      scenesLocked: scenesLocked ?? this.scenesLocked,
    );
  }

  String toJsonString() => jsonEncode({
        'id': id,
        'titlePage': titlePage.toJson(),
        'blocks': blocks.map((b) => b.toJson()).toList(),
        'sceneMeta': sceneMeta.map((k, v) => MapEntry(k, v.toJson())),
        'breakdownTags': breakdownTags.map((t) => t.toJson()).toList(),
        'activeRevision': activeRevision.name,
        'updatedAt': updatedAt.toIso8601String(),
        'snapshots': snapshots.map((s) => s.toJson()).toList(),
        'scenesLocked': scenesLocked,
      });

  factory Screenplay.fromJsonString(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final rawMeta = map['sceneMeta'] as Map<String, dynamic>? ?? {};
    final revName = map['activeRevision'] as String? ?? 'white';
    return Screenplay(
      snapshots: (map['snapshots'] as List<dynamic>? ?? const []).map((e) => ScriptSnapshot.fromJson(e as Map<String, dynamic>)).toList(),
      scenesLocked: (map['scenesLocked'] as bool?) ?? false,
      id: map['id'] as String? ?? 'script_${DateTime.now().millisecondsSinceEpoch}',
      titlePage: TitlePageMeta.fromJson(
        map['titlePage'] as Map<String, dynamic>? ?? const {},
      ),
      blocks: (map['blocks'] as List<dynamic>? ?? [])
          .map((e) => ScriptBlock.fromJson(e as Map<String, dynamic>))
          .toList(),
      sceneMeta: rawMeta.map(
        (k, v) => MapEntry(k, SceneCard.fromJson(v as Map<String, dynamic>)),
      ),
      breakdownTags: (map['breakdownTags'] as List<dynamic>? ?? [])
          .map((e) => BreakdownTag.fromJson(e as Map<String, dynamic>))
          .toList(),
      activeRevision: RevisionColor.values.firstWhere(
        (e) => e.name == revName,
        orElse: () => RevisionColor.white,
      ),
      updatedAt: DateTime.tryParse(map['updatedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
