import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

class CameraService {
  static List<CameraDescription>? cameras;

  static Future<void> initializeCameras() async {
    try {
      cameras = await availableCameras();
    } catch (e) {
      debugPrint('Kamera başlatma hatası: $e');
    }
  }

  static CameraDescription? getBackCamera() {
    if (cameras == null || cameras!.isEmpty) return null;
    return cameras!.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.back,
      orElse: () => cameras!.first,
    );
  }
}

