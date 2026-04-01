import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:uuid/uuid.dart';

import '../models/detected_button.dart';
import 'image_analysis_service.dart';

class ButtonDetectionService {
  // Basit renk-bazlı button algılama (gerçek AI yerine)
  static Future<List<DetectedButton>> detectButtons(
    Uint8List imageBytes,
  ) async {
    try {
      final image = img.decodeImage(imageBytes);
      if (image == null) throw Exception('Görsel decode edilemedi');

      List<DetectedButton> buttons = [];

      // Görüntüyü analiz et - parlak, düzgün renkli bölgeleri bul
      final blobs = await _findColorBlobsAdvanced(image);

      // Her blob için button oluştur
      for (int i = 0; i < blobs.length && i < 10; i++) {
        final blob = blobs[i];
        buttons.add(
          DetectedButton(
            id: const Uuid().v4(),
            boundingBox: blob['boundingBox'] as Rect,
            center: blob['center'] as Offset,
            confidence: blob['confidence'] as double,
            buttonNumber: i + 1,
            detectedAt: DateTime.now(),
          ),
        );
      }

      return buttons;
    } catch (e) {
      debugPrint('Button detection error: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>> analyzeButtonColor(
    img.Image image,
    int x,
    int y,
    int width,
    int height,
  ) async {
    List<List<int>> rgbValues = [];

    for (int py = y; py < y + height && py < image.height; py++) {
      for (int px = x; px < x + width && px < image.width; px++) {
        final pixel = image.getPixel(px, py);
        rgbValues.add([
          pixel.r.toInt(),
          pixel.g.toInt(),
          pixel.b.toInt(),
        ]);
      }
    }

    if (rgbValues.isEmpty) {
      return {'avgR': 0, 'avgG': 0, 'avgB': 0, 'variance': 0.0};
    }

    // Ortalama RGB
    final avgR =
        rgbValues.map((rgb) => rgb[0]).reduce((a, b) => a + b) / rgbValues.length;
    final avgG =
        rgbValues.map((rgb) => rgb[1]).reduce((a, b) => a + b) / rgbValues.length;
    final avgB =
        rgbValues.map((rgb) => rgb[2]).reduce((a, b) => a + b) / rgbValues.length;

    // Varyans hesapla (homojen renk tespiti için)
    double variance = 0.0;
    for (final rgb in rgbValues) {
      variance += (rgb[0] - avgR) * (rgb[0] - avgR);
      variance += (rgb[1] - avgG) * (rgb[1] - avgG);
      variance += (rgb[2] - avgB) * (rgb[2] - avgB);
    }
    variance = variance / (rgbValues.length * 3);

    return {
      'avgR': avgR,
      'avgG': avgG,
      'avgB': avgB,
      'variance': variance,
    };
  }

  static bool _isEdgePixel(
    img.Image image,
    int x,
    int y,
    int threshold,
  ) {
    if (x < 1 || x >= image.width - 1 || y < 1 || y >= image.height - 1) {
      return false;
    }

    final center = image.getPixel(x, y);
    final centerBrightness = (center.r + center.g + center.b) / 3;

    final neighbors = [
      image.getPixel(x - 1, y),
      image.getPixel(x + 1, y),
      image.getPixel(x, y - 1),
      image.getPixel(x, y + 1),
    ];

    for (final neighbor in neighbors) {
      final neighborBrightness = (neighbor.r + neighbor.g + neighbor.b) / 3;
      if ((centerBrightness - neighborBrightness).abs() > threshold) {
        return true;
      }
    }

    return false;
  }

  static Future<List<Map<String, dynamic>>> _findColorBlobs(
    img.Image image,
  ) async {
    List<Map<String, dynamic>> blobs = [];

    // Basit grid-based detection (gerçek AI yerine)
    // Görüntüyü 5x5 grid'e böl
    const gridSize = 5;
    final cellWidth = image.width / gridSize;
    final cellHeight = image.height / gridSize;

    for (int row = 0; row < gridSize; row++) {
      for (int col = 0; col < gridSize; col++) {
        final x = (col * cellWidth).toInt();
        final y = (row * cellHeight).toInt();
        final w = cellWidth.toInt();
        final h = cellHeight.toInt();

        // Her cell'in ortalama parlaklığını kontrol et
        final brightness = _calculateCellBrightness(
          image,
          x,
          y,
          w,
          h,
        );

        // Yeterince parlaksa (button olabilir)
        if (brightness > 150 && brightness < 240) {
          blobs.add({
            'boundingBox': Rect.fromLTWH(
              x.toDouble(),
              y.toDouble(),
              w.toDouble(),
              h.toDouble(),
            ),
            'center': Offset(
              x + w / 2,
              y + h / 2,
            ),
            'confidence': 0.75 + (brightness / 1000),
          });
        }
      }
    }

    // En yüksek confidence'a göre sırala
    blobs.sort(
      (a, b) =>
          (b['confidence'] as double).compareTo(a['confidence'] as double),
    );

    return blobs;
  }

  static Future<List<Map<String, dynamic>>> _findColorBlobsAdvanced(
    img.Image image,
  ) async {
    List<Map<String, dynamic>> blobs = [];

    // Daha hassas grid (8x8)
    const gridSize = 8;
    final cellWidth = image.width / gridSize;
    final cellHeight = image.height / gridSize;

    for (int row = 0; row < gridSize; row++) {
      for (int col = 0; col < gridSize; col++) {
        final x = (col * cellWidth).toInt();
        final y = (row * cellHeight).toInt();
        final w = cellWidth.toInt();
        final h = cellHeight.toInt();

        final colorInfo = await analyzeButtonColor(image, x, y, w, h);
        final brightness =
            (colorInfo['avgR']! + colorInfo['avgG']! + colorInfo['avgB']!) / 3;
        final variance = colorInfo['variance']!;

        // Button kriterleri:
        // 1. Yeterince parlak (120-250)
        // 2. Düşük varyans (homojen renk) (<500)
        if (brightness > 120 && brightness < 250 && variance < 500) {
          final confidence = _calculateButtonConfidence(
            brightness,
            variance,
            w.toDouble(),
            h.toDouble(),
          );

          if (confidence > 0.5) {
            blobs.add({
              'boundingBox': Rect.fromLTWH(
                x.toDouble(),
                y.toDouble(),
                w.toDouble(),
                h.toDouble(),
              ),
              'center': Offset(
                x + w / 2,
                y + h / 2,
              ),
              'confidence': confidence,
              'brightness': brightness,
              'variance': variance,
            });
          }
        }
      }
    }

    // Overlapping blobs'ları birleştir
    blobs = _mergeOverlappingBlobs(blobs);

    // Confidence'a göre sırala
    blobs.sort(
      (a, b) =>
          (b['confidence'] as double).compareTo(a['confidence'] as double),
    );

    // Maksimum 8 button
    return blobs.take(8).toList();
  }

  static double _calculateButtonConfidence(
    double brightness,
    double variance,
    double width,
    double height,
  ) {
    double score = 0.0;

    // Parlaklık skoru (150-200 ideal)
    final brightnessScore = 1.0 - ((brightness - 175).abs() / 75);
    score += brightnessScore * 0.4;

    // Varyans skoru (düşük varyans = homojen = iyi)
    final varianceScore = 1.0 - (variance / 1000).clamp(0.0, 1.0);
    score += varianceScore * 0.3;

    // Boyut skoru (kare veya kareye yakın = iyi)
    final aspectRatio = width / height;
    final sizeScore = 1.0 - ((aspectRatio - 1.0).abs()).clamp(0.0, 1.0);
    score += sizeScore * 0.3;

    return score.clamp(0.0, 1.0);
  }

  static List<Map<String, dynamic>> _mergeOverlappingBlobs(
    List<Map<String, dynamic>> blobs,
  ) {
    List<Map<String, dynamic>> merged = [];
    List<bool> used = List.filled(blobs.length, false);

    for (int i = 0; i < blobs.length; i++) {
      if (used[i]) continue;

      Rect currentRect = blobs[i]['boundingBox'] as Rect;
      double totalConfidence = blobs[i]['confidence'] as double;
      int count = 1;

      for (int j = i + 1; j < blobs.length; j++) {
        if (used[j]) continue;

        Rect otherRect = blobs[j]['boundingBox'] as Rect;

        // Overlap kontrolü
        if (currentRect.overlaps(otherRect)) {
          used[j] = true;
          totalConfidence += blobs[j]['confidence'] as double;
          count++;
        }
      }

      merged.add({
        'boundingBox': currentRect,
        'center': blobs[i]['center'],
        'confidence': totalConfidence / count,
      });
      used[i] = true;
    }

    return merged;
  }

  static double _calculateCellBrightness(
    img.Image image,
    int x,
    int y,
    int width,
    int height,
  ) {
    int totalBrightness = 0;
    int pixelCount = 0;

    for (int py = y; py < y + height && py < image.height; py++) {
      for (int px = x; px < x + width && px < image.width; px++) {
        final pixel = image.getPixel(px, py);
        final r = pixel.r.toInt();
        final g = pixel.g.toInt();
        final b = pixel.b.toInt();

        // Basit brightness hesaplama
        totalBrightness += ((r + g + b) / 3).toInt();
        pixelCount++;
      }
    }

    return pixelCount > 0 ? totalBrightness / pixelCount : 0;
  }

  // Button'a LAB değerlerini ekle
  static Future<DetectedButton> analyzeButton(
    DetectedButton button,
    Uint8List imageBytes,
  ) async {
    final labValues = await ImageAnalysisService.analyzeRectangle(
      imageBytes,
      button.boundingBox.left,
      button.boundingBox.top,
      button.boundingBox.width,
      button.boundingBox.height,
    );

    return button.copyWith(
      lStar: labValues['L'],
      aStar: labValues['a'],
      bStar: labValues['b'],
    );
  }

  // Button'a shade label ekle
  static DetectedButton labelButton(
    DetectedButton button,
    String shadeLabel,
  ) {
    return button.copyWith(shadeLabel: shadeLabel);
  }
}

