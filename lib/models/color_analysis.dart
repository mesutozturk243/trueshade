class ColorAnalysis {
  final double lStar;
  final double aStar;
  final double bStar;
  final String shade;
  final DateTime analyzedAt;
  final List<Map<String, dynamic>>? measurements;

  ColorAnalysis({
    required this.lStar,
    required this.aStar,
    required this.bStar,
    required this.shade,
    required this.analyzedAt,
    this.measurements,
  });

  Map<String, dynamic> toMap() {
    return {
      'lStar': lStar,
      'aStar': aStar,
      'bStar': bStar,
      'shade': shade,
      'analyzedAt': analyzedAt.toIso8601String(),
      'measurements': measurements,
    };
  }

  factory ColorAnalysis.fromMap(Map<String, dynamic> map) {
    return ColorAnalysis(
      lStar: map['lStar'].toDouble(),
      aStar: map['aStar'].toDouble(),
      bStar: map['bStar'].toDouble(),
      shade: map['shade'],
      analyzedAt: DateTime.parse(map['analyzedAt']),
      measurements: map['measurements'] != null
          ? List<Map<String, dynamic>>.from(map['measurements'])
          : null,
    );
  }

  String get labString =>
      'L*: ${lStar.toStringAsFixed(1)}, a*: ${aStar.toStringAsFixed(1)}, b*: ${bStar.toStringAsFixed(1)}';
}

