import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models/patient.dart';
import '../models/photo.dart';
import '../models/session.dart';
import 'camera_screen.dart';

class CrossPolarizeScreen extends StatefulWidget {
  final Patient patient;
  final Session session;

  const CrossPolarizeScreen({
    Key? key,
    required this.patient,
    required this.session,
  }) : super(key: key);

  @override
  State<CrossPolarizeScreen> createState() => _CrossPolarizeScreenState();
}

class _CrossPolarizeScreenState extends State<CrossPolarizeScreen> {
  Uint8List? _normalPhoto;
  Uint8List? _polarizedPhoto;
  bool _showComparison = false;
  double _comparisonSlider = 0.5;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cross-Polarize Fotoğraf'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: _showInstructions,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildInstructionBanner(),
          Expanded(
            child: _buildPhotoArea(),
          ),
          _buildControlPanel(),
        ],
      ),
    );
  }

  Widget _buildInstructionBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.purple[50],
      child: Row(
        children: [
          Icon(Icons.lightbulb_outline, color: Colors.purple[700]),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Cross-polarize mod yansımaları elimine eder ve gerçek diş rengini gösterir',
              style: TextStyle(color: Colors.purple[900], fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoArea() {
    if (_normalPhoto == null && _polarizedPhoto == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.camera_alt, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 24),
            const Text(
              'Fotoğraf çekmeye başlayın',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    if (_showComparison && _normalPhoto != null && _polarizedPhoto != null) {
      return _buildComparisonView();
    }

    return _buildSinglePhotoView();
  }

  Widget _buildSinglePhotoView() {
    final photo = _polarizedPhoto ?? _normalPhoto;
    if (photo == null) return const SizedBox.shrink();

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _polarizedPhoto != null ? 'Polarize Fotoğraf' : 'Normal Fotoğraf',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Image.memory(photo, fit: BoxFit.contain),
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonView() {
    return Stack(
      children: [
        Positioned.fill(
          child: Image.memory(_polarizedPhoto!, fit: BoxFit.contain),
        ),
        Positioned.fill(
          child: ClipRect(
            clipper: _ComparisonClipper(_comparisonSlider),
            child: Image.memory(_normalPhoto!, fit: BoxFit.contain),
          ),
        ),
        Positioned.fill(
          child: GestureDetector(
            onHorizontalDragUpdate: (details) {
              setState(() {
                final width = MediaQuery.of(context).size.width;
                _comparisonSlider =
                    (details.localPosition.dx / width).clamp(0.0, 1.0);
              });
            },
            child: CustomPaint(
              painter: _ComparisonLinePainter(_comparisonSlider),
            ),
          ),
        ),
        Positioned(
          left: 10,
          top: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text(
              'NORMAL',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        Positioned(
          right: 10,
          top: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text(
              'POLARİZE',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildControlPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        children: [
          if (_normalPhoto != null && _polarizedPhoto != null) ...[
            SwitchListTile(
              title: const Text('Karşılaştırmalı Görünüm'),
              value: _showComparison,
              onChanged: (value) {
                setState(() {
                  _showComparison = value;
                });
              },
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _captureNormalPhoto,
                  icon: const Icon(Icons.camera),
                  label: Text(
                    _normalPhoto == null ? 'Normal Fotoğraf' : 'Yeniden Çek',
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: BorderSide(
                      color: _normalPhoto != null ? Colors.green : Colors.grey,
                      width: 2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _capturePolarizedPhoto,
                  icon: const Icon(Icons.camera_enhance),
                  label: Text(
                    _polarizedPhoto == null
                        ? 'Polarize Fotoğraf'
                        : 'Yeniden Çek',
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    backgroundColor: _polarizedPhoto != null ? Colors.purple : null,
                  ),
                ),
              ),
            ],
          ),
          if (_polarizedPhoto != null) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _proceedToAnalysis,
              icon: const Icon(Icons.arrow_forward),
              label: const Text('Analize Devam Et'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                minimumSize: const Size(double.infinity, 48),
                backgroundColor: Colors.green,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _captureNormalPhoto() async {
    try {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CameraScreen(
            patientId: widget.patient.id,
            photoType: PhotoType.normal,
          ),
        ),
      );

      final bytes = await _readCameraResultBytes(result);
      if (bytes == null || !mounted) return;

      setState(() {
        _normalPhoto = bytes;
        _showComparison = false;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fotoğraf hatası: $e')),
        );
      }
    }
  }

  Future<void> _capturePolarizedPhoto() async {
    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.tips_and_updates, color: Colors.purple[700]),
            const SizedBox(width: 8),
            const Text('Polarize Fotoğraf Çekimi'),
          ],
        ),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Adımlar:', style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text('1. Polarize filtre takın (kamera + ışık kaynağı)'),
              SizedBox(height: 4),
              Text('2. Filtreyi 90° döndürün (cross-polarize)'),
              SizedBox(height: 4),
              Text('3. Yansımalar kaybolana kadar ayarlayın'),
              SizedBox(height: 4),
              Text('4. Fotoğrafı aynı açıdan çekin'),
              SizedBox(height: 12),
              Text(
                'Not: Yansımaların tamamen kaybolduğundan emin olun!',
                style: TextStyle(fontStyle: FontStyle.italic, fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CameraScreen(
                    patientId: widget.patient.id,
                    photoType: PhotoType.polarized,
                  ),
                ),
              );

              try {
                final bytes = await _readCameraResultBytes(result);
                if (bytes == null || !mounted) return;

                setState(() {
                  _polarizedPhoto = bytes;
                });
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Fotoğraf hatası: $e')),
                  );
                }
              }
            },
            child: const Text('Anladım, Çek'),
          ),
        ],
      ),
    );
  }

  void _proceedToAnalysis() async {
    if (_polarizedPhoto == null) return;

    final shouldProceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Analize Devam Et?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Polarize fotoğraf kullanılarak analiz yapılacak.'),
            const SizedBox(height: 12),
            if (_normalPhoto != null)
              const Text(
                '✓ Normal fotoğraf da kaydedilecek (karşılaştırma için)',
                style: TextStyle(fontSize: 12, color: Colors.green),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Devam Et'),
          ),
        ],
      ),
    );

    if (shouldProceed == true && mounted) {
      Navigator.pop(context, {
        'polarized': _polarizedPhoto,
        'normal': _normalPhoto,
      });
    }
  }

  void _showInstructions() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cross-Polarize Fotoğraf Nedir?'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Neden Kullanılır?',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 4),
              Text('• Yüzey yansımalarını elimine eder'),
              Text('• Gerçek diş rengini gösterir'),
              Text('• Daha doğru renk analizi sağlar'),
              SizedBox(height: 12),
              Text(
                'Nasıl Çalışır?',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 4),
              Text('1. İki polarize filtre kullanılır'),
              Text('2. Biri ışık kaynağında, biri kamerada'),
              Text('3. Filtreler 90° açıyla yerleştirilir'),
              Text('4. Yansımalar bloke edilir'),
              SizedBox(height: 12),
              Text(
                'Gerekli Ekipman:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 4),
              Text('• Polarize filtre (kamera için)'),
              Text('• Polarize filtre (ışık kaynağı için)'),
              Text('• Tutarlı ışıklandırma'),
              SizedBox(height: 12),
              Text(
                'İpucu: İki fotoğrafı karşılaştırarak yansımaların kaybolduğunu doğrulayın!',
                style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Anladım'),
          ),
        ],
      ),
    );
  }

  Future<Uint8List?> _readCameraResultBytes(dynamic result) async {
    if (result == null) return null;

    String? path;
    if (result is String) {
      path = result;
    } else if (result is List && result.isNotEmpty && result.first is String) {
      path = result.first as String;
    }

    if (path == null) return null;

    if (kIsWeb) {
      if (path.startsWith('data:')) {
        final base64String = path.split(',')[1];
        return base64Decode(base64String);
      }

      final response = await http.get(Uri.parse(path));
      return response.bodyBytes;
    }

    final file = File(path);
    return file.readAsBytes();
  }
}

class _ComparisonClipper extends CustomClipper<Rect> {
  final double position;
  _ComparisonClipper(this.position);

  @override
  Rect getClip(Size size) {
    return Rect.fromLTRB(0, 0, size.width * position, size.height);
  }

  @override
  bool shouldReclip(covariant CustomClipper<Rect> oldClipper) => true;
}

class _ComparisonLinePainter extends CustomPainter {
  final double position;
  _ComparisonLinePainter(this.position);

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width * position;

    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);

    final circlePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(x, size.height / 2), 24, circlePaint);

    final arrowPaint = Paint()
      ..color = Colors.black
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(x - 10, size.height / 2),
      Offset(x - 4, size.height / 2 - 6),
      arrowPaint,
    );
    canvas.drawLine(
      Offset(x - 10, size.height / 2),
      Offset(x - 4, size.height / 2 + 6),
      arrowPaint,
    );
    canvas.drawLine(
      Offset(x + 10, size.height / 2),
      Offset(x + 4, size.height / 2 - 6),
      arrowPaint,
    );
    canvas.drawLine(
      Offset(x + 10, size.height / 2),
      Offset(x + 4, size.height / 2 + 6),
      arrowPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
