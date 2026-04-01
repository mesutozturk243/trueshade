import '../models/detected_button.dart';

class ShadePredictor {
  // LAB değerlerine göre muhtemel Vita shade'i tahmin et
  static String predictShade(double lStar, double aStar, double bStar) {
    // Vita shade LAB referans değerleri (yaklaşık)
    final shadeRanges = {
      'A1': {
        'L': [77, 82],
        'a': [-1, 1],
        'b': [13, 17]
      },
      'A2': {
        'L': [72, 77],
        'a': [0, 2],
        'b': [15, 19]
      },
      'A3': {
        'L': [67, 72],
        'a': [1, 3],
        'b': [17, 21]
      },
      'A3.5': {
        'L': [64, 69],
        'a': [1, 3],
        'b': [18, 22]
      },
      'A4': {
        'L': [62, 67],
        'a': [2, 4],
        'b': [19, 23]
      },
      'B1': {
        'L': [75, 80],
        'a': [-1, 1],
        'b': [11, 15]
      },
      'B2': {
        'L': [70, 75],
        'a': [0, 2],
        'b': [13, 17]
      },
      'B3': {
        'L': [65, 70],
        'a': [0, 2],
        'b': [15, 19]
      },
      'B4': {
        'L': [62, 67],
        'a': [1, 3],
        'b': [17, 21]
      },
      'C1': {
        'L': [75, 80],
        'a': [-2, 0],
        'b': [10, 14]
      },
      'C2': {
        'L': [70, 75],
        'a': [-1, 1],
        'b': [12, 16]
      },
      'C3': {
        'L': [65, 70],
        'a': [0, 2],
        'b': [14, 18]
      },
      'C4': {
        'L': [62, 67],
        'a': [1, 3],
        'b': [16, 20]
      },
      'D2': {
        'L': [68, 73],
        'a': [-2, 0],
        'b': [11, 15]
      },
      'D3': {
        'L': [63, 68],
        'a': [-1, 1],
        'b': [13, 17]
      },
      'D4': {
        'L': [60, 65],
        'a': [0, 2],
        'b': [15, 19]
      },
    };

    String bestMatch = 'A2'; // Default
    double bestScore = double.infinity;

    for (final entry in shadeRanges.entries) {
      final shade = entry.key;
      final ranges = entry.value;

      final lRange = ranges['L']!;
      final aRange = ranges['a']!;
      final bRange = ranges['b']!;

      // Her parametre için merkeze olan uzaklığı hesapla
      final lCenter = (lRange[0] + lRange[1]) / 2;
      final aCenter = (aRange[0] + aRange[1]) / 2;
      final bCenter = (bRange[0] + bRange[1]) / 2;

      final distance = _euclideanDistance(
        lStar,
        aStar,
        bStar,
        lCenter,
        aCenter,
        bCenter,
      );

      if (distance < bestScore) {
        bestScore = distance;
        bestMatch = shade;
      }
    }

    return bestMatch;
  }

  static double _euclideanDistance(
    double l1,
    double a1,
    double b1,
    double l2,
    double a2,
    double b2,
  ) {
    return ((l1 - l2) * (l1 - l2) +
            (a1 - a2) * (a1 - a2) +
            (b1 - b2) * (b1 - b2))
        .abs();
  }

  // Birden fazla button'ın ortalamasından shade tahmin et
  static String predictFromButtons(List<DetectedButton> buttons) {
    if (buttons.isEmpty) return 'A2';

    final validButtons = buttons.where((b) => b.hasLabValues).toList();
    if (validButtons.isEmpty) return 'A2';

    final avgL =
        validButtons.map((b) => b.lStar!).reduce((a, b) => a + b) /
            validButtons.length;
    final avgA =
        validButtons.map((b) => b.aStar!).reduce((a, b) => a + b) /
            validButtons.length;
    final avgB =
        validButtons.map((b) => b.bStar!).reduce((a, b) => a + b) /
            validButtons.length;

    return predictShade(avgL, avgA, avgB);
  }
}

