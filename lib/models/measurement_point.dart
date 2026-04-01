import 'dart:math';

enum MeasurementType { point, circle, rectangle, freehand }

class MeasurementPoint {
  final String id;
  final MeasurementType type;
  final double x;
  final double y;
  final double? radius;
  final double? width;
  final double? height;
  final double lStar;
  final double aStar;
  final double bStar;
  final String label;
  final DateTime measuredAt;

  MeasurementPoint({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    this.radius,
    this.width,
    this.height,
    required this.lStar,
    required this.aStar,
    required this.bStar,
    required this.label,
    required this.measuredAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.toString(),
      'x': x,
      'y': y,
      'radius': radius,
      'width': width,
      'height': height,
      'lStar': lStar,
      'aStar': aStar,
      'bStar': bStar,
      'label': label,
      'measuredAt': measuredAt.toIso8601String(),
    };
  }

  factory MeasurementPoint.fromMap(Map<String, dynamic> map) {
    return MeasurementPoint(
      id: map['id'],
      type: MeasurementType.values.firstWhere(
        (e) => e.toString() == map['type'],
      ),
      x: map['x'].toDouble(),
      y: map['y'].toDouble(),
      radius: map['radius']?.toDouble(),
      width: map['width']?.toDouble(),
      height: map['height']?.toDouble(),
      lStar: map['lStar'].toDouble(),
      aStar: map['aStar'].toDouble(),
      bStar: map['bStar'].toDouble(),
      label: map['label'],
      measuredAt: DateTime.parse(map['measuredAt']),
    );
  }

  String get labString =>
      'L*: ${lStar.toStringAsFixed(1)}, a*: ${aStar.toStringAsFixed(1)}, b*: ${bStar.toStringAsFixed(1)}';

  double deltaE(double otherL, double otherA, double otherB) {
    final dL = lStar - otherL;
    final dA = aStar - otherA;
    final dB = bStar - otherB;
    return sqrt(dL * dL + dA * dA + dB * dB);
  }
}

