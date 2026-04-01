import 'dart:math';

import 'package:flutter/material.dart';

import '../models/detected_button.dart';

class ColorMatcher {
  // İki renk arasındaki Delta E mesafesi
  static double calculateDeltaE(
    double l1,
    double a1,
    double b1,
    double l2,
    double a2,
    double b2,
  ) {
    final dL = l1 - l2;
    final dA = a1 - a2;
    final dB = b1 - b2;

    return sqrt(dL * dL + dA * dA + dB * dB);
  }

  // Button'ları hedef LAB değerine göre sırala
  static List<DetectedButton> sortByMatch(
    List<DetectedButton> buttons,
    double targetL,
    double targetA,
    double targetB,
  ) {
    final validButtons = buttons.where((b) => b.hasLabValues).toList();

    validButtons.sort((a, b) {
      final deltaA = calculateDeltaE(
        a.lStar!,
        a.aStar!,
        a.bStar!,
        targetL,
        targetA,
        targetB,
      );
      final deltaB = calculateDeltaE(
        b.lStar!,
        b.aStar!,
        b.bStar!,
        targetL,
        targetA,
        targetB,
      );

      return deltaA.compareTo(deltaB);
    });

    return validButtons;
  }

  // En yakın button'ı bul
  static DetectedButton? findClosestButton(
    List<DetectedButton> buttons,
    double targetL,
    double targetA,
    double targetB,
  ) {
    final sorted = sortByMatch(buttons, targetL, targetA, targetB);
    return sorted.isNotEmpty ? sorted.first : null;
  }

  // Match quality göstergesi
  static String getMatchQuality(double deltaE) {
    if (deltaE < 2.0) return 'Mükemmel';
    if (deltaE < 5.0) return 'İyi';
    if (deltaE < 10.0) return 'Kabul Edilebilir';
    return 'Zayıf';
  }

  static Color getMatchQualityColor(double deltaE) {
    if (deltaE < 2.0) return const Color(0xFF4CAF50); // Green
    if (deltaE < 5.0) return const Color(0xFFFF9800); // Orange
    if (deltaE < 10.0) return const Color(0xFFFFC107); // Amber
    return const Color(0xFFF44336); // Red
  }
}

