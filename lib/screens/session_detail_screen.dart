import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:uuid/uuid.dart';

import '../models/color_analysis.dart';
import '../models/measurement_point.dart';
import '../models/patient.dart';
import '../models/photo.dart';
import '../models/session.dart';
import '../services/database_service.dart';
import '../services/pdf_service.dart';
import 'analysis_result_screen.dart';
import 'cross_polarize_screen.dart';
import '../widgets/confirmation_dialog.dart';
import '../utils/formatters.dart';
import '../utils/snackbar_utils.dart';

class SessionDetailScreen extends StatefulWidget {
  final Session session;
  final Patient patient;

  const SessionDetailScreen({
    Key? key,
    required this.session,
    required this.patient,
  }) : super(key: key);

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  List<Photo> _photos = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPhotos();
  }

  Future<void> _loadPhotos() async {
    setState(() => _isLoading = true);

    final allPhotos = await DatabaseService().getPatientPhotos(widget.patient.id);
    final sessionPhotos =
        allPhotos.where((p) => widget.session.photoIds.contains(p.id)).toList();

    setState(() {
      _photos = sessionPhotos;
      _isLoading = false;
    });
  }

  Photo? _getPhotoByType(PhotoType type) {
    try {
      return _photos.firstWhere((p) => p.type == type);
    } catch (e) {
      return null;
    }
  }

  Future<void> _deleteSession() async {
    final confirm = await ConfirmationDialog.show(
      context,
      title: 'Seansı Sil',
      message:
          'Bu seansı silmek istediğinizden emin misiniz? Bu işlem geri alınamaz.',
      confirmText: 'Sil',
    );

    if (confirm) {
      try {
        await DatabaseService().deleteSession(widget.session.id);

        for (final photoId in widget.session.photoIds) {
          await DatabaseService().deletePhoto(photoId);
        }

        if (mounted) {
          Navigator.pop(context);
          SnackbarUtils.showSuccess(context, 'Seans silindi');
        }
      } catch (e) {
        debugPrint('Seans silme hatası: $e');
        if (mounted) {
          SnackbarUtils.showError(context, 'Hata: $e');
        }
      }
    }
  }

  Future<void> _generatePdf() async {
    if (widget.session.analysis == null) return;

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('PDF oluşturuluyor...'),
                ],
              ),
            ),
          ),
        ),
      );

      final analysis = ColorAnalysis.fromMap(widget.session.analysis!);
      final normalPhoto = _getPhotoByType(PhotoType.normal);
      Uint8List? photoBytes;
      try {
        if (normalPhoto != null) {
          if (kIsWeb) {
            if (normalPhoto.filePath.startsWith('data:')) {
              final base64String = normalPhoto.filePath.split(',')[1];
              photoBytes = base64Decode(base64String);
            }
          } else {
            final file = File(normalPhoto.filePath);
            photoBytes = await file.readAsBytes();
          }
        }
      } catch (e) {
        debugPrint('Fotoğraf yüklenemedi: $e');
      }

      final pdfBytes = await PdfService.generateAnalysisReport(
        patient: widget.patient,
        session: widget.session,
        analysis: analysis,
        photoBytes: photoBytes,
      );

      if (mounted) {
        Navigator.pop(context);

        await Printing.sharePdf(
          bytes: pdfBytes,
          filename:
              'analiz_${widget.patient.name}_${DateTime.now().millisecondsSinceEpoch}.pdf',
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF oluşturma hatası: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final normalPhoto = _getPhotoByType(PhotoType.normal);
    final polarizedPhoto = _getPhotoByType(PhotoType.polarized);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Seans Detayı'),
        actions: [
          if (widget.session.analysis != null)
            IconButton(
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: _generatePdf,
              tooltip: 'PDF Rapor',
            ),
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Paylaş',
            onPressed: () {
              SnackbarUtils.showInfo(
                context,
                'Paylaşma özelliği yakında eklenecek',
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            tooltip: 'Sil',
            onPressed: _deleteSession,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoCard(),
                  const SizedBox(height: 16),
                  _buildPhotosCard(normalPhoto, polarizedPhoto),
                  if (widget.session.notes != null) ...[
                    const SizedBox(height: 16),
                    _buildNotesCard(),
                  ],
                  const SizedBox(height: 16),
                  _buildAnalysisSection(),
                ],
              ),
            ),
    );
  }

  Widget _buildInfoCard() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person, color: Colors.blue, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.patient.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        Formatters.formatDate(widget.session.date),
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Saat: ${Formatters.formatTime(widget.session.date)}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotosCard(Photo? normalPhoto, Photo? polarizedPhoto) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Fotoğraflar',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildPhotoDisplay(
                    'Normal',
                    normalPhoto,
                    Colors.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildPhotoDisplay(
                    'Cross-Polarize',
                    polarizedPhoto,
                    Colors.purple,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CrossPolarizeScreen(
                      patient: widget.patient,
                      session: widget.session,
                    ),
                  ),
                );

                if (result != null && result is Map<String, Uint8List?>) {
                  final newPhotoIds = List<String>.from(widget.session.photoIds);

                  Future<void> savePhotoBytes(Uint8List? bytes, PhotoType type) async {
                    if (bytes == null) return;
                    final photo = Photo(
                      id: const Uuid().v4(),
                      patientId: widget.patient.id,
                      filePath: 'data:image/png;base64,${base64Encode(bytes)}',
                      type: type,
                      takenAt: DateTime.now(),
                    );
                    await DatabaseService().insertPhoto(photo);
                    newPhotoIds.add(photo.id);
                  }

                  await savePhotoBytes(result['normal'], PhotoType.normal);
                  await savePhotoBytes(result['polarized'], PhotoType.polarized);

                  await DatabaseService().updateSession(
                    widget.session.copyWith(photoIds: newPhotoIds),
                  );
                  await _loadPhotos();

                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Cross-polarize fotoğraflar kaydedildi'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.camera_enhance),
              label: const Text('Cross-Polarize Fotoğraf'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purple,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoDisplay(String title, Photo? photo, Color color) {
    return Column(
      children: [
        GestureDetector(
          onTap: () {
            if (photo != null) {
              showDialog(
                context: context,
                builder: (context) => Dialog(
                  backgroundColor: Colors.transparent,
                  child: Stack(
                    children: [
                      Center(
                        child: Image.network(
                          photo.filePath,
                          fit: BoxFit.contain,
                        ),
                      ),
                      Positioned(
                        top: 40,
                        right: 20,
                        child: IconButton(
                          icon: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 32,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
          },
          child: Container(
            height: 180,
            decoration: BoxDecoration(
              border: Border.all(color: color, width: 2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: photo != null
                  ? Image.network(
                      photo.filePath,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: Colors.grey[200],
                          child: const Icon(Icons.error, size: 48),
                        );
                      },
                    )
                  : Container(
                      color: Colors.grey[200],
                      child: const Icon(
                        Icons.photo,
                        size: 48,
                        color: Colors.grey,
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildNotesCard() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.note, color: Colors.orange),
                SizedBox(width: 8),
                Text(
                  'Notlar',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              widget.session.notes!,
              style: const TextStyle(fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnalysisSection() {
    final analysis = widget.session.analysis;

    if (analysis == null) {
      return Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Icon(
                Icons.analytics_outlined,
                size: 64,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 12),
              Text(
                'Analiz Yapılmadı',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Bu seans için henüz renk analizi yapılmamış',
                style: TextStyle(color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final colorAnalysis = ColorAnalysis.fromMap(analysis);
    final measurements = colorAnalysis.measurements;

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.analytics, color: Colors.blue),
                SizedBox(width: 8),
                Text(
                  'Renk Analizi',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(height: 24),
            _buildAnalysisRow('Vita Shade', colorAnalysis.shade, isLarge: true),
            const SizedBox(height: 12),
            _buildAnalysisRow(
              'L* (Açıklık)',
              Formatters.formatLab(colorAnalysis.lStar),
            ),
            const SizedBox(height: 8),
            _buildAnalysisRow(
              'a* (Kırmızı-Yeşil)',
              Formatters.formatLab(colorAnalysis.aStar),
            ),
            const SizedBox(height: 8),
            _buildAnalysisRow(
              'b* (Sarı-Mavi)',
              Formatters.formatLab(colorAnalysis.bStar),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: Column(
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => AnalysisResultScreen(
                            analysis: ColorAnalysis.fromMap(analysis),
                            session: widget.session,
                            patient: widget.patient,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.science),
                    label: const Text('Composite Önerileri'),
                  ),
                ],
              ),
            ),
            if (measurements != null && measurements.isNotEmpty) ...[
              const Divider(height: 24),
              Text(
                'Ölçümler (${measurements.length})',
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 8),
              ...measurements.take(3).map((m) {
                final mp = MeasurementPoint.fromMap(m);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• ${mp.label}: ${mp.labString}',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                );
              }),
              if (measurements.length > 3)
                const Text(
                  '+ daha fazla ölçüm',
                  style: TextStyle(fontSize: 12, color: Colors.blue),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAnalysisRow(
    String label,
    String value, {
    bool isLarge = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: isLarge ? FontWeight.bold : FontWeight.w500,
            color: Colors.grey[700],
            fontSize: isLarge ? 16 : 14,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: isLarge ? 24 : 16,
            color: isLarge ? Colors.blue : Colors.black,
          ),
        ),
      ],
    );
  }
}

