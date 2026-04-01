class CalibrationData {
  final String id;
  final double grayCardL;
  final double grayCardA;
  final double grayCardB;
  final DateTime calibratedAt;
  final bool isActive;

  CalibrationData({
    required this.id,
    required this.grayCardL,
    required this.grayCardA,
    required this.grayCardB,
    required this.calibratedAt,
    this.isActive = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'grayCardL': grayCardL,
      'grayCardA': grayCardA,
      'grayCardB': grayCardB,
      'calibratedAt': calibratedAt.toIso8601String(),
      'isActive': isActive,
    };
  }

  factory CalibrationData.fromMap(Map<String, dynamic> map) {
    return CalibrationData(
      id: map['id'],
      grayCardL: map['grayCardL'].toDouble(),
      grayCardA: map['grayCardA'].toDouble(),
      grayCardB: map['grayCardB'].toDouble(),
      calibratedAt: DateTime.parse(map['calibratedAt']),
      isActive: map['isActive'] ?? true,
    );
  }

  static const double referenceL = 50.0;
  static const double referenceA = 0.0;
  static const double referenceB = 0.0;

  double get lFactor => referenceL / grayCardL;
  double get aFactor => grayCardA != 0 ? referenceA - grayCardA : 0;
  double get bFactor => grayCardB != 0 ? referenceB - grayCardB : 0;
}
