import 'dart:ui';

class DetectedButton {
  final String id;
  final Rect boundingBox;
  final Offset center;
  final double confidence;
  final int buttonNumber;
  final String? shadeLabel;
  final double? lStar;
  final double? aStar;
  final double? bStar;
  final DateTime detectedAt;

  DetectedButton({
    required this.id,
    required this.boundingBox,
    required this.center,
    required this.confidence,
    required this.buttonNumber,
    this.shadeLabel,
    this.lStar,
    this.aStar,
    this.bStar,
    required this.detectedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'boundingBox': {
        'left': boundingBox.left,
        'top': boundingBox.top,
        'width': boundingBox.width,
        'height': boundingBox.height,
      },
      'center': {
        'x': center.dx,
        'y': center.dy,
      },
      'confidence': confidence,
      'buttonNumber': buttonNumber,
      'shadeLabel': shadeLabel,
      'lStar': lStar,
      'aStar': aStar,
      'bStar': bStar,
      'detectedAt': detectedAt.toIso8601String(),
    };
  }

  factory DetectedButton.fromMap(Map<String, dynamic> map) {
    return DetectedButton(
      id: map['id'],
      boundingBox: Rect.fromLTWH(
        map['boundingBox']['left'],
        map['boundingBox']['top'],
        map['boundingBox']['width'],
        map['boundingBox']['height'],
      ),
      center: Offset(
        map['center']['x'],
        map['center']['y'],
      ),
      confidence: map['confidence'].toDouble(),
      buttonNumber: map['buttonNumber'],
      shadeLabel: map['shadeLabel'],
      lStar: map['lStar']?.toDouble(),
      aStar: map['aStar']?.toDouble(),
      bStar: map['bStar']?.toDouble(),
      detectedAt: DateTime.parse(map['detectedAt']),
    );
  }

  DetectedButton copyWith({
    String? id,
    Rect? boundingBox,
    Offset? center,
    double? confidence,
    int? buttonNumber,
    String? shadeLabel,
    double? lStar,
    double? aStar,
    double? bStar,
    DateTime? detectedAt,
  }) {
    return DetectedButton(
      id: id ?? this.id,
      boundingBox: boundingBox ?? this.boundingBox,
      center: center ?? this.center,
      confidence: confidence ?? this.confidence,
      buttonNumber: buttonNumber ?? this.buttonNumber,
      shadeLabel: shadeLabel ?? this.shadeLabel,
      lStar: lStar ?? this.lStar,
      aStar: aStar ?? this.aStar,
      bStar: bStar ?? this.bStar,
      detectedAt: detectedAt ?? this.detectedAt,
    );
  }

  bool get isLabeled => shadeLabel != null;
  bool get hasLabValues => lStar != null && aStar != null && bStar != null;
}

