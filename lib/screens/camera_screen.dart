import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/photo.dart';
import '../services/camera_service.dart';

class CameraScreen extends StatefulWidget {
  final String patientId;
  final PhotoType photoType;

  const CameraScreen({
    Key? key,
    required this.patientId,
    required this.photoType,
  }) : super(key: key);

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    if (kIsWeb) {
      setState(() {
        _isInitialized = true;
      });
      return;
    }

    final camera = CameraService.getBackCamera();
    if (camera == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kamera bulunamadı')),
        );
      }
      return;
    }

    _controller = CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await _controller!.initialize();
      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (e) {
      debugPrint('Kamera başlatma hatası: $e');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _takePicture() async {
    if (kIsWeb) {
      final ImagePicker picker = ImagePicker();
      final List<XFile> images = await picker.pickMultiImage();

      if (images.isNotEmpty && mounted) {
        final List<String> dataUrls = [];
        for (final image in images) {
          final bytes = await image.readAsBytes();
          final base64String = base64Encode(bytes);
          final dataUrl =
              'data:image/${image.path.split('.').last};base64,$base64String';
          dataUrls.add(dataUrl);
        }
        Navigator.pop(context, dataUrls);
      }
      return;
    }

    if (_controller == null || !_controller!.value.isInitialized) {
      return;
    }

    try {
      final image = await _controller!.takePicture();
      if (mounted) {
        Navigator.pop(context, image.path);
      }
    } catch (e) {
      debugPrint('Fotoğraf çekme hatası: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.photoType == PhotoType.normal
              ? 'Normal Fotoğraf'
              : 'Cross-Polarize Fotoğraf',
        ),
        backgroundColor:
            widget.photoType == PhotoType.normal ? Colors.blue : Colors.purple,
      ),
      body: _isInitialized
          ? Stack(
              children: [
                if (!kIsWeb) CameraPreview(_controller!),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    color: Colors.black54,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Text(
                          widget.photoType == PhotoType.normal
                              ? 'Gri kartı görünür alana yerleştirin'
                              : 'Cross-polarize filtre takılı olmalı',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (kIsWeb) ...[
                          const SizedBox(height: 12),
                          const Text(
                            'Web’de kamera yerine fotoğraf seçici açılabilir.',
                            style: TextStyle(color: Colors.white70),
                            textAlign: TextAlign.center,
                          ),
                        ],
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: _takePicture,
                          style: ElevatedButton.styleFrom(
                            shape: const CircleBorder(),
                            padding: const EdgeInsets.all(20),
                            backgroundColor: Colors.white,
                          ),
                          child: const Icon(
                            Icons.camera,
                            size: 40,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}

