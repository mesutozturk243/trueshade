import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

class BatchPhotoScreen extends StatefulWidget {
  const BatchPhotoScreen({Key? key}) : super(key: key);

  @override
  State<BatchPhotoScreen> createState() => _BatchPhotoScreenState();
}

class _BatchPhotoScreenState extends State<BatchPhotoScreen> {
  final List<PhotoItem> _photos = [];
  bool _isProcessing = false;
  double _batchBrightness = 0.0;
  double _batchContrast = 0.0;
  double _batchSaturation = 0.0;
  bool _autoCompress = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Toplu Fotoğraf İşleme'),
        actions: [
          if (_photos.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              onPressed: _clearAll,
              tooltip: 'Tümünü Temizle',
            ),
        ],
      ),
      body: Column(
        children: [
          _buildSettingsPanel(),
          Expanded(
            child: _photos.isEmpty ? _buildEmptyState() : _buildPhotoGrid(),
          ),
          _buildActionBar(),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _pickPhotos,
        icon: const Icon(Icons.add_photo_alternate),
        label: const Text('Fotoğraf Ekle'),
      ),
    );
  }

  Widget _buildSettingsPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Toplu Ayarlar:',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.brightness_6, size: 16),
              const SizedBox(width: 4),
              const Text('Parlaklık:', style: TextStyle(fontSize: 12)),
              Expanded(
                child: Slider(
                  value: _batchBrightness,
                  min: -100,
                  max: 100,
                  onChanged: (value) => setState(() => _batchBrightness = value),
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _batchBrightness.toStringAsFixed(0),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.contrast, size: 16),
              const SizedBox(width: 4),
              const Text('Kontrast:', style: TextStyle(fontSize: 12)),
              Expanded(
                child: Slider(
                  value: _batchContrast,
                  min: -100,
                  max: 100,
                  onChanged: (value) => setState(() => _batchContrast = value),
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _batchContrast.toStringAsFixed(0),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
          SwitchListTile(
            title: const Text(
              'Otomatik Sıkıştırma',
              style: TextStyle(fontSize: 13),
            ),
            value: _autoCompress,
            onChanged: (value) => setState(() => _autoCompress = value),
            dense: true,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.photo_library, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 16),
          const Text(
            'Henüz fotoğraf eklenmedi',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 8),
          const Text(
            'Toplu işlem için fotoğraf ekleyin',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoGrid() {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: _photos.length,
      itemBuilder: (context, index) {
        final photo = _photos[index];
        return Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey[300]!),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: photo.processedBytes != null
                    ? Image.memory(photo.processedBytes!, fit: BoxFit.cover)
                    : Image.memory(photo.originalBytes, fit: BoxFit.cover),
              ),
            ),
            if (photo.isProcessed)
              const Positioned(
                top: 4,
                right: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.check, size: 16, color: Colors.white),
                  ),
                ),
              ),
            Positioned(
              top: 4,
              left: 4,
              child: IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => _removePhoto(index),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(4),
                  minimumSize: const Size(24, 24),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildActionBar() {
    if (_photos.isEmpty) return const SizedBox.shrink();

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
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${_photos.length} fotoğraf',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          if (_isProcessing)
            const CircularProgressIndicator()
          else
            ElevatedButton.icon(
              onPressed: _processAll,
              icon: const Icon(Icons.auto_fix_high),
              label: const Text('Tümünü İşle'),
            ),
        ],
      ),
    );
  }

  Future<void> _pickPhotos() async {
    try {
      final ImagePicker picker = ImagePicker();
      final List<XFile> images = await picker.pickMultiImage();

      if (images.isEmpty) return;

      for (final image in images) {
        final bytes = await image.readAsBytes();
        setState(() {
          _photos.add(PhotoItem(originalBytes: bytes));
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${images.length} fotoğraf eklendi'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fotoğraf ekleme hatası: $e')),
        );
      }
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _photos.removeAt(index);
    });
  }

  void _clearAll() {
    setState(() {
      _photos.clear();
    });
  }

  Future<void> _processAll() async {
    setState(() {
      _isProcessing = true;
    });

    try {
      for (var i = 0; i < _photos.length; i++) {
        final photo = _photos[i];

        var image = img.decodeImage(photo.originalBytes);
        if (image == null) continue;

        if (_batchBrightness != 0 ||
            _batchContrast != 0 ||
            _batchSaturation != 0) {
          image = img.adjustColor(
            image,
            brightness: _batchBrightness / 100,
            contrast: 1.0 + (_batchContrast / 100),
            saturation: 1.0 + (_batchSaturation / 100),
          );
        }

        if (_autoCompress) {
          if (image.width > 1920 || image.height > 1920) {
            image = img.copyResize(
              image,
              width: image.width > 1920 ? 1920 : null,
              height: image.height > 1920 ? 1920 : null,
            );
          }
        }

        final processedBytes =
            Uint8List.fromList(img.encodeJpg(image, quality: 85));

        setState(() {
          photo.processedBytes = processedBytes;
          photo.isProcessed = true;
        });

        await Future.delayed(const Duration(milliseconds: 100));
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tüm fotoğraflar işlendi'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('İşleme hatası: $e')),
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
}

class PhotoItem {
  final Uint8List originalBytes;
  Uint8List? processedBytes;
  bool isProcessed;

  PhotoItem({
    required this.originalBytes,
    this.processedBytes,
    this.isProcessed = false,
  });
}
