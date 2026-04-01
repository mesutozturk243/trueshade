import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/patient.dart';
import '../models/photo.dart';
import '../models/session.dart';
import '../services/database_service.dart';
import '../utils/snackbar_utils.dart';
import 'camera_screen.dart';
import 'photo_analysis_screen.dart';

class NewSessionScreen extends StatefulWidget {
  final Patient patient;

  const NewSessionScreen({Key? key, required this.patient}) : super(key: key);

  @override
  State<NewSessionScreen> createState() => _NewSessionScreenState();
}

class _NewSessionScreenState extends State<NewSessionScreen> {
  final _notesController = TextEditingController();
  String? _normalPhotoPath;
  String? _polarizedPhotoPath;
  bool _isSaving = false;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _takePhoto(PhotoType type) async {
    final imagePath = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CameraScreen(
          patientId: widget.patient.id,
          photoType: type,
        ),
      ),
    );

    if (imagePath != null) {
      setState(() {
        if (type == PhotoType.normal) {
          _normalPhotoPath = imagePath;
        } else {
          _polarizedPhotoPath = imagePath;
        }
      });
    }
  }

  Future<void> _saveSession() async {
    if (_normalPhotoPath == null || _polarizedPhotoPath == null) {
      SnackbarUtils.showInfo(context, 'Lütfen her iki fotoğrafı da çekin');
      return;
    }

    setState(() => _isSaving = true);

    try {
      final uuid = const Uuid();
      final normalPhotoId = uuid.v4();
      final polarizedPhotoId = uuid.v4();

      final normalPhoto = Photo(
        id: normalPhotoId,
        patientId: widget.patient.id,
        filePath: _normalPhotoPath!,
        type: PhotoType.normal,
        takenAt: DateTime.now(),
      );

      final polarizedPhoto = Photo(
        id: polarizedPhotoId,
        patientId: widget.patient.id,
        filePath: _polarizedPhotoPath!,
        type: PhotoType.polarized,
        takenAt: DateTime.now(),
      );

      await DatabaseService().insertPhoto(normalPhoto);
      await DatabaseService().insertPhoto(polarizedPhoto);

      if (mounted) {
        final analysisData = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PhotoAnalysisScreen(
              normalPhoto: normalPhoto,
              polarizedPhoto: polarizedPhoto,
              patientId: widget.patient.id,
            ),
          ),
        );

        if (analysisData != null) {
          final session = Session(
            id: uuid.v4(),
            patientId: widget.patient.id,
            date: DateTime.now(),
            notes:
                _notesController.text.isNotEmpty ? _notesController.text : null,
            photoIds: [normalPhotoId, polarizedPhotoId],
            analysis: analysisData,
          );

          await DatabaseService().insertSession(session);

          if (mounted) {
            Navigator.pop(context, true);
            SnackbarUtils.showSuccess(context, 'Seans başarıyla kaydedildi!');
          }
        } else {
          setState(() => _isSaving = false);
        }
      }
    } catch (e) {
      debugPrint('Seans kaydetme hatası: $e');
      if (mounted) {
        setState(() => _isSaving = false);
        SnackbarUtils.showError(context, 'Hata: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yeni Seans'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    const Icon(Icons.person, color: Colors.blue, size: 32),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.patient.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Yeni Seans',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue[200]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue[700]),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Her iki fotoğrafı da çekmelisiniz',
                      style: TextStyle(color: Colors.blue[900]),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Fotoğraflar',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildPhotoCard(
                    'Normal Fotoğraf',
                    Icons.camera_alt,
                    Colors.blue,
                    _normalPhotoPath,
                    PhotoType.normal,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildPhotoCard(
                    'Cross-Polarize',
                    Icons.camera_enhance,
                    Colors.purple,
                    _polarizedPhotoPath,
                    PhotoType.polarized,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Notlar (Opsiyonel)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesController,
              decoration: const InputDecoration(
                hintText: 'Seans notları, gözlemler, özel durumlar...',
                border: OutlineInputBorder(),
              ),
              maxLines: 5,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveSession,
                icon: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save),
                label: Text(
                  _isSaving ? 'Kaydediliyor...' : 'Seansı Kaydet',
                  style: const TextStyle(fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoCard(
    String title,
    IconData icon,
    Color color,
    String? photoPath,
    PhotoType type,
  ) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Container(
            height: 120,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: Colors.grey[100],
            ),
            child: photoPath != null
                ? GestureDetector(
                    onTap: () {
                      if (photoPath != null) {
                        showDialog(
                          context: context,
                          builder: (context) => Dialog(
                            child: Image.network(photoPath),
                          ),
                        );
                      }
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        photoPath,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Icon(icon, size: 48, color: color);
                        },
                      ),
                    ),
                  )
                : Center(child: Icon(icon, size: 48, color: color)),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _takePhoto(type),
              icon: Icon(
                photoPath != null ? Icons.refresh : Icons.add_a_photo,
                size: 18,
              ),
              label: Text(
                photoPath != null ? 'Değiştir' : 'Çek',
                style: const TextStyle(fontSize: 12),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

