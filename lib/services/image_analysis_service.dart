import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../models/calibration_data.dart';

class ImageAnalysisService {
  static Future<Map<String, double>> analyzePoint(
    Uint8List imageBytes,
    double x,
    double y,
  ) async {
    final image = img.decodeImage(imageBytes);
    if (image == null) throw Exception('Görsel okunamadı');

    final px = x.toInt().clamp(0, image.width - 1);
    final py = y.toInt().clamp(0, image.height - 1);
    final pixel = image.getPixel(px, py);
    final lab = _rgbToLab(pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt());

    return {'L': lab[0], 'a': lab[1], 'b': lab[2]};
  }

  static Future<Map<String, double>> analyzeCircle(
    Uint8List imageBytes,
    double centerX,
    double centerY,
    double radius,
  ) async {
    final image = img.decodeImage(imageBytes);
    if (image == null) throw Exception('Görsel okunamadı');

    List<List<double>> labValues = [];

    for (int x = (centerX - radius).toInt(); x <= (centerX + radius).toInt(); x++) {
      for (int y = (centerY - radius).toInt(); y <= (centerY + radius).toInt(); y++) {
        final distance = sqrt(pow(x - centerX, 2) + pow(y - centerY, 2));
        if (distance <= radius &&
            x >= 0 &&
            x < image.width &&
            y >= 0 &&
            y < image.height) {
          final pixel = image.getPixel(x, y);
          final lab = _rgbToLab(pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt());
          labValues.add(lab);
        }
      }
    }

    if (labValues.isEmpty) throw Exception('Bölgede pixel bulunamadı');

    final avgL = labValues.map((e) => e[0]).reduce((a, b) => a + b) / labValues.length;
    final avgA = labValues.map((e) => e[1]).reduce((a, b) => a + b) / labValues.length;
    final avgB = labValues.map((e) => e[2]).reduce((a, b) => a + b) / labValues.length;

    return {'L': avgL, 'a': avgA, 'b': avgB};
  }

  static Future<Map<String, double>> analyzeRectangle(
    Uint8List imageBytes,
    double x,
    double y,
    double width,
    double height,
  ) async {
    final image = img.decodeImage(imageBytes);
    if (image == null) throw Exception('Görsel okunamadı');

    List<List<double>> labValues = [];

    for (int px = x.toInt(); px < (x + width).toInt(); px++) {
      for (int py = y.toInt(); py < (y + height).toInt(); py++) {
        if (px >= 0 && px < image.width && py >= 0 && py < image.height) {
          final pixel = image.getPixel(px, py);
          final lab = _rgbToLab(pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt());
          labValues.add(lab);
        }
      }
    }

    if (labValues.isEmpty) throw Exception('Bölgede pixel bulunamadı');

    final avgL = labValues.map((e) => e[0]).reduce((a, b) => a + b) / labValues.length;
    final avgA = labValues.map((e) => e[1]).reduce((a, b) => a + b) / labValues.length;
    final avgB = labValues.map((e) => e[2]).reduce((a, b) => a + b) / labValues.length;

    return {'L': avgL, 'a': avgA, 'b': avgB};
  }

  static List<double> _rgbToLab(int r, int g, int b) {
    double rLinear = _gammaCorrection(r / 255.0);
    double gLinear = _gammaCorrection(g / 255.0);
    double bLinear = _gammaCorrection(b / 255.0);

    double x = rLinear * 0.4124564 + gLinear * 0.3575761 + bLinear * 0.1804375;
    double y = rLinear * 0.2126729 + gLinear * 0.7151522 + bLinear * 0.0721750;
    double z = rLinear * 0.0193339 + gLinear * 0.1191920 + bLinear * 0.9503041;

    const xn = 0.95047;
    const yn = 1.00000;
    const zn = 1.08883;

    double fx = _labFunction(x / xn);
    double fy = _labFunction(y / yn);
    double fz = _labFunction(z / zn);

    double lStar = 116 * fy - 16;
    double aStar = 500 * (fx - fy);
    double bStar = 200 * (fy - fz);

    return [lStar, aStar, bStar];
  }

  static double _gammaCorrection(double value) {
    if (value > 0.04045) {
      return pow((value + 0.055) / 1.055, 2.4).toDouble();
    } else {
      return value / 12.92;
    }
  }

  static double _labFunction(double t) {
    const delta = 6.0 / 29.0;
    if (t > pow(delta, 3)) {
      return pow(t, 1.0 / 3.0).toDouble();
    } else {
      return t / (3 * delta * delta) + 4.0 / 29.0;
    }
  }

  static String determineShade(double l, double a, double b) {
    if (l > 75) return 'A1';
    if (l > 70) return 'A2';
    if (l > 65) return 'A3';
    if (l > 60) return 'B2';
    if (l > 55) return 'C2';
    return 'D3';
  }

  static Future<Map<String, double>> applyCalibration(
    Map<String, double> rawLab,
    CalibrationData calibration,
  ) async {
    return {
      'L': rawLab['L']! * calibration.lFactor,
      'a': rawLab['a']! + calibration.aFactor,
      'b': rawLab['b']! + calibration.bFactor,
    };
  }
}

