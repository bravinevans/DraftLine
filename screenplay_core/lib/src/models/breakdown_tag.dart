enum BreakdownCategory {
  cast,
  props,
  wardrobe,
  vehicles,
  sfx,
  vfx,
  locations,
}

extension BreakdownCategoryLabel on BreakdownCategory {
  String get displayName {
    switch (this) {
      case BreakdownCategory.cast:
        return 'CAST';
      case BreakdownCategory.props:
        return 'PROPS';
      case BreakdownCategory.wardrobe:
        return 'WARDROBE';
      case BreakdownCategory.vehicles:
        return 'VEHICLES';
      case BreakdownCategory.sfx:
        return 'SFX';
      case BreakdownCategory.vfx:
        return 'VFX';
      case BreakdownCategory.locations:
        return 'LOCATIONS';
    }
  }
}

class BreakdownTag {
  const BreakdownTag({
    required this.id,
    required this.sceneBlockId,
    required this.category,
    required this.label,
  });

  final String id;
  final String sceneBlockId;
  final BreakdownCategory category;
  final String label;

  Map<String, dynamic> toJson() => {
        'id': id,
        'sceneBlockId': sceneBlockId,
        'category': category.name,
        'label': label,
      };

  factory BreakdownTag.fromJson(Map<String, dynamic> json) {
    final catName = json['category'] as String? ?? 'props';
    return BreakdownTag(
      id: json['id'] as String? ?? 't_${DateTime.now().microsecondsSinceEpoch}',
      sceneBlockId: json['sceneBlockId'] as String? ?? '',
      category: BreakdownCategory.values.firstWhere(
        (e) => e.name == catName,
        orElse: () => BreakdownCategory.props,
      ),
      label: json['label'] as String? ?? '',
    );
  }
}
