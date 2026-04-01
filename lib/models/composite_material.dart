import 'dart:math';

class CompositeMaterial {
  final String id;
  final String brand;
  final String name;
  final String shade;
  final double lStar;
  final double aStar;
  final double bStar;
  final String type;
  final String? notes;

  CompositeMaterial({
    required this.id,
    required this.brand,
    required this.name,
    required this.shade,
    required this.lStar,
    required this.aStar,
    required this.bStar,
    required this.type,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'brand': brand,
      'name': name,
      'shade': shade,
      'lStar': lStar,
      'aStar': aStar,
      'bStar': bStar,
      'type': type,
      'notes': notes,
    };
  }

  factory CompositeMaterial.fromMap(Map<String, dynamic> map) {
    return CompositeMaterial(
      id: map['id'],
      brand: map['brand'],
      name: map['name'],
      shade: map['shade'],
      lStar: map['lStar'].toDouble(),
      aStar: map['aStar'].toDouble(),
      bStar: map['bStar'].toDouble(),
      type: map['type'],
      notes: map['notes'],
    );
  }

  double deltaE(double targetL, double targetA, double targetB) {
    final deltaL = lStar - targetL;
    final deltaA = aStar - targetA;
    final deltaB = bStar - targetB;
    return sqrt(deltaL * deltaL + deltaA * deltaA + deltaB * deltaB);
  }
}

