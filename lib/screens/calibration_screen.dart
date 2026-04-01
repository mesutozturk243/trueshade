import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:uuid/uuid.dart';

import '../models/calibration_data.dart';
import '../models/photo.dart';
import '../services/database_service.dart';
import '../services/image_analysis_service.dart';
import 'camera_screen.dart';

class CalibrationScreen extends StatefulWidget {
  const CalibrationScreen({Key? key}) : super(key: key);

  @override
  State<CalibrationScreen> createState() => _CalibrationScreenState();
}

class _CalibrationScreenState extends State<CalibrationScreen> {
  List<CalibrationData> _calibrations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCalibrations();
  }

  Future<void> _loadCalibrations() async {
    setState(() => _isLoading = true);
    try {
      final calibrations = await DatabaseService().getCalibrations();
      if (mounted) {
        setState(() {
          _calibrations = calibrations;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kalibrasyon yüklenemedi: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kalibrasyon'),
        actions: [
          if (_calibrations.length >= 2)
            IconButton(
              icon: const Icon(Icons.compare_arrows),
              onPressed: _compareCalibrations,
              tooltip: 'Kalibrasyonları Karşılaştır',
            ),
          PopupMenuButton(
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [
                    Icon(Icons.file_download),
                    SizedBox(width: 8),
                    Text('Dışa Aktar'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'import',
                child: Row(
                  children: [
                    Icon(Icons.file_upload),
                    SizedBox(width: 8),
                    Text('İçe Aktar'),
                  ],
                ),
              ),
            ],
            onSelected: (value) {
              if (value == 'export') {
                _exportCalibrations();
              } else if (value == 'import') {
                _importCalibrations();
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: _showHelp,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _buildBody(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _startCalibration,
        icon: const Icon(Icons.add_a_photo),
        label: const Text('Yeni Kalibrasyon'),
      ),
    );
  }

  Widget _buildBody() {
    if (_calibrations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.camera_enhance, size: 80, color: Colors.grey[400]),
              const SizedBox(height: 20),
              const Text(
                'Henüz kalibrasyon yok',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Gri kart ile kalibrasyon yaparak daha doğru sonuçlar alın',
                style: TextStyle(color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _startCalibration,
                icon: const Icon(Icons.add_a_photo),
                label: const Text('Kalibrasyon Başlat'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildInfoCard(),
        const SizedBox(height: 16),
        ..._calibrations.map(_buildCalibrationCard),
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _buildInfoCard() {
    CalibrationData? activeCalibration;
    for (final calibration in _calibrations) {
      if (calibration.isActive) {
        activeCalibration = calibration;
        break;
      }
    }

    return Card(
      color: activeCalibration != null ? Colors.green[50] : Colors.orange[50],
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  activeCalibration != null
                      ? Icons.check_circle
                      : Icons.warning_amber,
                  color:
                      activeCalibration != null ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 8),
                Text(
                  activeCalibration != null
                      ? 'Kalibrasyon Aktif'
                      : 'Kalibrasyon Yok',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: activeCalibration != null
                        ? Colors.green[900]
                        : Colors.orange[900],
                  ),
                ),
              ],
            ),
            if (activeCalibration != null) ...[
              const SizedBox(height: 8),
              Text(
                'Son kalibrasyon: ${activeCalibration.calibratedAt.day}/${activeCalibration.calibratedAt.month}/${activeCalibration.calibratedAt.year}',
                style: const TextStyle(fontSize: 12),
              ),
            ] else ...[
              const SizedBox(height: 8),
              const Text(
                'Daha doğru sonuçlar için gri kart ile kalibrasyon yapın',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCalibrationCard(CalibrationData calibration) {
    final quality = _getCalibrationQuality(calibration);
    final qualityColor = _getQualityColor(quality);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: calibration.isActive ? Colors.green : Colors.grey[300],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                calibration.isActive ? Icons.check : Icons.camera,
                color: Colors.white,
                size: 20,
              ),
              Text(
                '${quality.toInt()}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        title: Text(
          '${calibration.calibratedAt.day}/${calibration.calibratedAt.month}/${calibration.calibratedAt.year} ${calibration.calibratedAt.hour}:${calibration.calibratedAt.minute.toString().padLeft(2, '0')}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'L:${calibration.grayCardL.toStringAsFixed(1)} a:${calibration.grayCardA.toStringAsFixed(1)} b:${calibration.grayCardB.toStringAsFixed(1)}',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: qualityColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                _getQualityLabel(quality),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: qualityColor,
                ),
              ),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!calibration.isActive)
              IconButton(
                icon: const Icon(Icons.check_circle_outline),
                onPressed: () => _activateCalibration(calibration),
                tooltip: 'Aktif Et',
              ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => _deleteCalibration(calibration),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startCalibration() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const _GrayCardCaptureScreen(),
      ),
    );

    if (result != null && result is Map<String, double>) {
      final calibration = CalibrationData(
        id: const Uuid().v4(),
        grayCardL: result['L']!,
        grayCardA: result['a']!,
        grayCardB: result['b']!,
        calibratedAt: DateTime.now(),
        isActive: true,
      );

      try {
        await DatabaseService().saveCalibration(calibration);
        await _loadCalibrations();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Kalibrasyon başarıyla kaydedildi'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Hata: $e')),
          );
        }
      }
    }
  }

  Future<void> _activateCalibration(CalibrationData calibration) async {
    try {
      final newCalibration = CalibrationData(
        id: calibration.id,
        grayCardL: calibration.grayCardL,
        grayCardA: calibration.grayCardA,
        grayCardB: calibration.grayCardB,
        calibratedAt: calibration.calibratedAt,
        isActive: true,
      );

      await DatabaseService().saveCalibration(newCalibration);
      await _loadCalibrations();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kalibrasyon aktif edildi'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e')),
        );
      }
    }
  }

  Future<void> _deleteCalibration(CalibrationData calibration) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sil'),
        content:
            const Text('Bu kalibrasyonu silmek istediğinizden emin misiniz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await DatabaseService().deleteCalibration(calibration.id);
        await _loadCalibrations();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Kalibrasyon silindi'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Hata: $e')),
          );
        }
      }
    }
  }

  void _showHelp() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kalibrasyon Hakkında'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Gri kart kullanarak kalibrasyon yapabilirsiniz.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 12),
              Text('• Standart gri kart kullanın (L*=50, a*=0, b*=0)'),
              Text('• İyi ışıklandırma şartlarında çekim yapın'),
              Text('• Kalibrasyon sonuçları daha doğru analizler sağlar'),
              SizedBox(height: 12),
              Text(
                'Not: Kalibrasyon opsiyoneldir. Kullanmadan da analiz yapabilirsiniz.',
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

  double _getCalibrationQuality(CalibrationData calibration) {
    final lError = (calibration.grayCardL - 50.0).abs();
    final aError = calibration.grayCardA.abs();
    final bError = calibration.grayCardB.abs();

    final totalError = lError + aError + bError;
    const maxError = 20.0;

    final quality = ((1 - (totalError / maxError)) * 100).clamp(0.0, 100.0);
    return quality;
  }

  Color _getQualityColor(double quality) {
    if (quality >= 90) return Colors.green;
    if (quality >= 70) return Colors.orange;
    return Colors.red;
  }

  String _getQualityLabel(double quality) {
    if (quality >= 90) return 'Mükemmel';
    if (quality >= 70) return 'İyi';
    if (quality >= 50) return 'Orta';
    return 'Zayıf';
  }

  Future<void> _compareCalibrations() async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kalibrasyon Karşılaştırma'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _calibrations.length,
            itemBuilder: (context, index) {
              final cal = _calibrations[index];
              final quality = _getCalibrationQuality(cal);
              final color = _getQualityColor(quality);

              return Card(
                color: cal.isActive ? Colors.green[50] : null,
                child: ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 2),
                    ),
                    child: Center(
                      child: Text(
                        '${quality.toInt()}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: color,
                        ),
                      ),
                    ),
                  ),
                  title: Text(
                    '${cal.calibratedAt.day}/${cal.calibratedAt.month}/${cal.calibratedAt.year}',
                    style: TextStyle(
                      fontWeight:
                          cal.isActive ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  subtitle: Text(
                    'L:${cal.grayCardL.toStringAsFixed(1)} a:${cal.grayCardA.toStringAsFixed(1)} b:${cal.grayCardB.toStringAsFixed(1)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: cal.isActive
                      ? const Icon(Icons.check_circle, color: Colors.green)
                      : null,
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportCalibrations() async {
    if (_calibrations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dışa aktarılacak kalibrasyon yok')),
      );
      return;
    }

    try {
      final data = _calibrations.map((c) => c.toMap()).toList();
      final jsonString = jsonEncode(data);
      final bytes = utf8.encode(jsonString);

      await FileSaver.instance.saveFile(
        name: 'calibrations_${DateTime.now().millisecondsSinceEpoch}',
        bytes: Uint8List.fromList(bytes),
        ext: 'json',
        mimeType: MimeType.json,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kalibrasyonlar dışa aktarıldı'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dışa aktarma hatası: $e')),
        );
      }
    }
  }

  Future<void> _importCalibrations() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );

      if (result == null) return;

      final bytes = result.files.first.bytes;
      if (bytes == null) throw Exception('Dosya okunamadı');

      final jsonString = utf8.decode(bytes);
      final List<dynamic> data = jsonDecode(jsonString);

      int imported = 0;
      for (final item in data) {
        try {
          final calibration = CalibrationData.fromMap(item);
          await DatabaseService().saveCalibration(
            CalibrationData(
              id: const Uuid().v4(),
              grayCardL: calibration.grayCardL,
              grayCardA: calibration.grayCardA,
              grayCardB: calibration.grayCardB,
              calibratedAt: calibration.calibratedAt,
              isActive: false,
            ),
          );
          imported++;
        } catch (e) {
          debugPrint('Kalibrasyon içe aktarma hatası: $e');
        }
      }

      await _loadCalibrations();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$imported kalibrasyon içe aktarıldı'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('İçe aktarma hatası: $e')),
        );
      }
    }
  }
}

class _GrayCardCaptureScreen extends StatefulWidget {
  const _GrayCardCaptureScreen();

  @override
  State<_GrayCardCaptureScreen> createState() => _GrayCardCaptureScreenState();
}

class _GrayCardCaptureScreenState extends State<_GrayCardCaptureScreen> {
  Uint8List? _imageBytes;
  bool _isProcessing = false;
  Map<String, double>? _labValues;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gri Kart Kalibrasyon'),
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
            child: _imageBytes == null
                ? _buildCaptureButton()
                : _buildImagePreview(),
          ),
          if (_labValues != null) _buildLabValues(),
          if (_imageBytes != null) _buildActionButtons(),
        ],
      ),
    );
  }

  Widget _buildInstructionBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.blue[50],
      child: Row(
        children: [
          Icon(Icons.info_outline, color: Colors.blue[700]),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Standart gri kartı iyi ışıklandırılmış ortamda çekin',
              style: TextStyle(color: Colors.blue[900]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCaptureButton() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.camera_alt, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _captureGrayCard,
            icon: const Icon(Icons.camera),
            label: const Text('Gri Kart Çek'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImagePreview() {
    return Center(
      child: _isProcessing
          ? const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Analiz ediliyor...'),
              ],
            )
          : Image.memory(_imageBytes!),
    );
  }

  Widget _buildLabValues() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green[50],
        border: Border(top: BorderSide(color: Colors.green[200]!)),
      ),
      child: Column(
        children: [
          const Text(
            'Ölçülen Değerler:',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildLabValueItem('L*', _labValues!['L']!, Colors.grey),
              _buildLabValueItem('a*', _labValues!['a']!, Colors.red),
              _buildLabValueItem('b*', _labValues!['b']!, Colors.yellow),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Referans: L*=50, a*=0, b*=0',
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildLabValueItem(String label, double value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            value.toStringAsFixed(2),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color.computeLuminance() > 0.5 ? Colors.black : color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () {
                setState(() {
                  _imageBytes = null;
                  _labValues = null;
                });
              },
              child: const Text('Yeniden Çek'),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ElevatedButton(
              onPressed: _labValues != null ? _saveCalibration : null,
              child: const Text('Kaydet'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _captureGrayCard() async {
    try {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const CameraScreen(
            patientId: 'calibration',
            photoType: PhotoType.normal,
          ),
        ),
      );

      if (result != null && result is String) {
        setState(() {
          _isProcessing = true;
        });

        Uint8List bytes;
        if (kIsWeb) {
          if (result.startsWith('data:')) {
            final base64String = result.split(',')[1];
            bytes = base64Decode(base64String);
          } else {
            final response = await http.get(Uri.parse(result));
            bytes = response.bodyBytes;
          }
        } else {
          final file = File(result);
          bytes = await file.readAsBytes();
        }

        setState(() {
          _imageBytes = bytes;
        });

        await _analyzeGrayCard();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fotoğraf çekme hatası: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _analyzeGrayCard() async {
    if (_imageBytes == null) return;

    try {
      setState(() {
        _isProcessing = true;
      });

      final grayCardRegion = await _detectGrayCardRegion();
      Map<String, double> labValues;

      if (grayCardRegion != null) {
        labValues = await ImageAnalysisService.analyzeRectangle(
          _imageBytes!,
          grayCardRegion['x']!,
          grayCardRegion['y']!,
          grayCardRegion['width']!,
          grayCardRegion['height']!,
        );

        setState(() {
          _labValues = labValues;
          _isProcessing = false;
        });
      } else {
        final image = img.decodeImage(_imageBytes!);
        if (image == null) throw Exception('Görsel okunamadı');

        final centerX = image.width ~/ 2;
        final centerY = image.height ~/ 2;
        final sampleSize = (image.width * 0.15).toInt();

        labValues = await ImageAnalysisService.analyzeRectangle(
          _imageBytes!,
          centerX - sampleSize / 2,
          centerY - sampleSize / 2,
          sampleSize.toDouble(),
          sampleSize.toDouble(),
        );

        setState(() {
          _labValues = labValues;
          _isProcessing = false;
        });
      }

      final lDiff = (_labValues!['L']! - 50.0).abs();
      final aDiff = _labValues!['a']!.abs();
      final bDiff = _labValues!['b']!.abs();

      if (lDiff > 10 || aDiff > 5 || bDiff > 5) {
        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.warning_amber, color: Colors.orange[700]),
                  const SizedBox(width: 8),
                  const Text('Dikkat'),
                ],
              ),
              content: const Text(
                'Ölçülen değerler standart gri karttan (L*=50, a*=0, b*=0) oldukça farklı. '
                'Lütfen ışıklandırmayı kontrol edin ve tekrar deneyin.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Anladım'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    setState(() {
                      _imageBytes = null;
                      _labValues = null;
                    });
                  },
                  child: const Text('Yeniden Çek'),
                ),
              ],
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Analiz hatası: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<Map<String, double>?> _detectGrayCardRegion() async {
    if (_imageBytes == null) return null;

    try {
      final image = img.decodeImage(_imageBytes!);
      if (image == null) return null;

      int bestX = 0, bestY = 0, bestSize = 0;
      double lowestSaturation = double.infinity;

      final sampleSize = (image.width * 0.2).toInt();
      final step = sampleSize ~/ 2;

      for (int y = 0; y < image.height - sampleSize; y += step) {
        for (int x = 0; x < image.width - sampleSize; x += step) {
          double totalSaturation = 0;
          int pixelCount = 0;

          for (int dy = 0; dy < sampleSize; dy += 5) {
            for (int dx = 0; dx < sampleSize; dx += 5) {
              final pixel = image.getPixel(x + dx, y + dy);
              final r = pixel.r.toInt();
              final g = pixel.g.toInt();
              final b = pixel.b.toInt();

              final max = [r, g, b].reduce((a, b) => a > b ? a : b);
              final min = [r, g, b].reduce((a, b) => a < b ? a : b);
              final saturation = max == 0 ? 0 : (max - min) / max;

              totalSaturation += saturation;
              pixelCount++;
            }
          }

          final avgSaturation = totalSaturation / pixelCount;

          if (avgSaturation < lowestSaturation) {
            lowestSaturation = avgSaturation;
            bestX = x;
            bestY = y;
            bestSize = sampleSize;
          }
        }
      }

      if (lowestSaturation < 0.2) {
        return {
          'x': bestX.toDouble(),
          'y': bestY.toDouble(),
          'width': bestSize.toDouble(),
          'height': bestSize.toDouble(),
        };
      }

      return null;
    } catch (e) {
      debugPrint('Gri kart algılama hatası: $e');
      return null;
    }
  }

  void _saveCalibration() {
    Navigator.pop(context, _labValues);
  }

  void _showInstructions() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kalibrasyon Talimatları'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '1. Hazırlık',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 4),
              Text('• Standart gri kart (L*=50, a*=0, b*=0) kullanın'),
              Text('• Kartın temiz ve lekesiz olduğundan emin olun'),
              SizedBox(height: 12),
              Text(
                '2. Işıklandırma',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 4),
              Text('• İyi, doğal ışık tercih edin'),
              Text('• Gölge veya parlama olmamasına dikkat edin'),
              Text('• Mümkünse D65 standart ışık kullanın'),
              SizedBox(height: 12),
              Text(
                '3. Çekim',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 4),
              Text('• Gri kartı dik açıda tutun'),
              Text('• Kamerayı karta 20-30 cm uzaklıkta tutun'),
              Text('• Kartın tüm görüntüyü kaplamasını sağlayın'),
              SizedBox(height: 12),
              Text(
                '4. Doğrulama',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 4),
              Text('• L* değeri 45-55 arasında olmalı'),
              Text('• a* ve b* değerleri -5 ile +5 arasında olmalı'),
              Text('• Bu değerler dışındaysa yeniden çekin'),
              SizedBox(height: 12),
              Text(
                'Not: Düzenli kalibrasyon (30 günde bir) önerilir.',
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
}
