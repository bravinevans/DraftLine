enum BeatColor {
  neutral,
  slate,
  amber,
  crimson,
  emerald,
  cobalt,
}

class SceneCard {
  const SceneCard({
    required this.sceneBlockId,
    required this.sceneNumber,
    required this.heading,
    this.synopsis = '',
    this.act = 1,
    this.beatColor = BeatColor.neutral,
    this.eighths = 1,
  });

  final String sceneBlockId;
  final int sceneNumber;
  final String heading;
  final String synopsis;
  final int act;
  final BeatColor beatColor;
  final int eighths;

  String get formattedEighths {
    final whole = eighths ~/ 8;
    final rem = eighths % 8;
    if (whole == 0) return '${rem == 0 ? 1 : rem}/8 pg';
    if (rem == 0) return '$whole pg';
    final gcd = _gcd(rem, 8);
    return '$whole ${rem ~/ gcd}/${8 ~/ gcd} pg';
  }

  static int _gcd(int a, int b) => b == 0 ? a : _gcd(b, a % b);

  SceneCard copyWith({
    String? sceneBlockId,
    int? sceneNumber,
    String? heading,
    String? synopsis,
    int? act,
    BeatColor? beatColor,
    int? eighths,
  }) {
    return SceneCard(
      sceneBlockId: sceneBlockId ?? this.sceneBlockId,
      sceneNumber: sceneNumber ?? this.sceneNumber,
      heading: heading ?? this.heading,
      synopsis: synopsis ?? this.synopsis,
      act: act ?? this.act,
      beatColor: beatColor ?? this.beatColor,
      eighths: eighths ?? this.eighths,
    );
  }

  Map<String, dynamic> toJson() => {
        'sceneBlockId': sceneBlockId,
        'sceneNumber': sceneNumber,
        'heading': heading,
        'synopsis': synopsis,
        'act': act,
        'beatColor': beatColor.name,
        'eighths': eighths,
      };

  factory SceneCard.fromJson(Map<String, dynamic> json) {
    final colorName = json['beatColor'] as String? ?? 'neutral';
    return SceneCard(
      sceneBlockId: json['sceneBlockId'] as String? ?? '',
      sceneNumber: json['sceneNumber'] as int? ?? 1,
      heading: json['heading'] as String? ?? '',
      synopsis: json['synopsis'] as String? ?? '',
      act: json['act'] as int? ?? 1,
      beatColor: BeatColor.values.firstWhere(
        (e) => e.name == colorName,
        orElse: () => BeatColor.neutral,
      ),
      eighths: json['eighths'] as int? ?? 1,
    );
  }
}
