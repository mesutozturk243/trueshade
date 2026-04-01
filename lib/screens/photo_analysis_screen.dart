import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:exif/exif.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/detected_button.dart';
import '../models/calibration_data.dart';
import '../models/measurement_point.dart';
import '../models/photo.dart';
import '../services/button_detection_service.dart';
import '../services/database_service.dart';
import '../services/image_analysis_service.dart';
import '../utils/shade_predictor.dart';
import '../widgets/button_info_card.dart';

enum AnalysisMode { buttonLabeling, measurement, complete }

class PhotoAnalysisScreen extends StatefulWidget {
  final Photo normalPhoto;
  final Photo? polarizedPhoto;
  final String patientId;

  const PhotoAnalysisScreen({
    Key? key,
    required this.normalPhoto,
    this.polarizedPhoto,
    required this.patientId,
  }) : super(key: key);

  @override
  State<PhotoAnalysisScreen> createState() => _PhotoAnalysisScreenState();
}

class _PhotoAnalysisScreenState extends State<PhotoAnalysisScreen> {
  List<MeasurementPoint> _measurements = [];
  MeasurementType _selectedTool = MeasurementType.circle;
  double _toolSize = 50.0;
  bool _isAnalyzing = false;
  Uint8List? _imageBytes;
  List<DetectedButton> _detectedButtons = [];
  bool _isDetecting = false;
  bool _showButtonOverlay = true;
  double _brightness = 0.0;
  double _contrast = 0.0;
  double _saturation = 0.0;
  double _hue = 0.0;
  bool _showAdjustments = false;
  double _zoomLevel = 1.0;
  final TransformationController _transformationController =
      TransformationController();
  List<Uint8List> _additionalPhotos = [];
  int _currentPhotoIndex = 0;
  bool _showHistogram = false;
  List<int> _histogramR = [];
  List<int> _histogramG = [];
  List<int> _histogramB = [];
  List<int> _histogramL = [];
  List<int> _histogramA = [];
  List<int> _histogramLabB = [];
  String _histogramMode = 'RGB';
  Map<String, dynamic>? _exifData;
  bool _showExifPanel = false;
  String _selectedFilter = 'None';
  final List<String> _filters = [
    'None',
    'Grayscale',
    'Sepia',
    'Invert',
    'Sharpen',
  ];
  Uint8List? _originalImageBytes;
  bool _showBeforeAfter = false;
  double _compareSliderPosition = 0.5;
  double _temperature = 0.0;
  double _tint = 0.0;
  double _exposure = 0.0;
  double _shadows = 0.0;
  double _highlights = 0.0;
  double _sharpness = 0.0;
  double _noiseReduction = 0.0;
  double _vignette = 0.0;
  bool _showCurvesDialog = false;
  List<double> _curvesPoints = [0, 0.25, 0.5, 0.75, 1.0];
  bool _watermarkEnabled = false;
  String _watermarkText = 'TrueShade';
  bool _colorPickerMode = false;
  Color? _pickedColor;
  final List<Uint8List> _imageHistory = [];
  int _historyIndex = -1;
  Map<String, Map<String, double>> _customPresets = {};
  final Map<String, Map<String, double>> _presets = {
    'Dental Optimal': {
      'brightness': 10.0,
      'contrast': 15.0,
      'saturation': 5.0,
      'hue': 0.0,
    },
    'Parlak': {
      'brightness': 20.0,
      'contrast': 10.0,
      'saturation': 10.0,
      'hue': 0.0,
    },
    'Soft': {
      'brightness': -5.0,
      'contrast': -10.0,
      'saturation': -5.0,
      'hue': 0.0,
    },
    'Vivid': {
      'brightness': 5.0,
      'contrast': 20.0,
      'saturation': 30.0,
      'hue': 0.0,
    },
    'Doğal': {
      'brightness': 0.0,
      'contrast': 5.0,
      'saturation': 0.0,
      'hue': 0.0,
    },
  };

  AnalysisMode _currentMode = AnalysisMode.buttonLabeling;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    try {
      Uint8List bytes;

      if (kIsWeb) {
        if (widget.normalPhoto.filePath.startsWith('data:')) {
          final base64String = widget.normalPhoto.filePath.split(',')[1];
          bytes = base64Decode(base64String);
        } else {
          final response =
              await http.get(Uri.parse(widget.normalPhoto.filePath));
          if (response.statusCode != 200) {
            throw Exception('Görsel indirilemedi');
          }
          bytes = response.bodyBytes;
        }
      } else {
        final file = File(widget.normalPhoto.filePath);
        bytes = await file.readAsBytes();
      }

      if (mounted) {
        final shouldUse = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Fotoğraf Önizleme'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  constraints: const BoxConstraints(maxHeight: 300),
                  child: Image.memory(bytes),
                ),
                const SizedBox(height: 16),
                Text('${(bytes.length / 1024).toStringAsFixed(1)} KB'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('İptal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Kullan'),
              ),
            ],
          ),
        );

        if (shouldUse != true) {
          return;
        }

        final compressedBytes = await _compressImage(bytes);
        _originalImageBytes = compressedBytes;
        setState(() {
          _imageBytes = compressedBytes;
        });
        await _readExifData();
        _imageHistory.clear();
        _historyIndex = -1;
        _saveToHistory(_imageBytes!);
      }

      if (_imageBytes != null) {
        await _detectButtons();
      }
    } catch (e) {
      debugPrint('Image load error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Görsel yüklenemedi: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildAppBar(),
      drawer: _buildButtonDrawer(),
      body: _buildBody(),
      floatingActionButton: _buildFAB(),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_getAppBarTitle()),
              const SizedBox(width: 8),
              Chip(
                label: const Text(
                  'MOCK TEST',
                  style: TextStyle(fontSize: 10),
                ),
                backgroundColor: Colors.orange,
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          if (_imageBytes != null)
            Text(
              '${(_imageBytes!.length / 1024).toStringAsFixed(1)} KB',
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
            ),
        ],
      ),
      actions: [
        if (_currentMode == AnalysisMode.measurement) ...[
          FutureBuilder<CalibrationData?>(
            future: DatabaseService().getActiveCalibration(),
            builder: (context, snapshot) {
              if (snapshot.hasData && snapshot.data != null) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Chip(
                    avatar: const Icon(
                      Icons.check_circle,
                      size: 16,
                      color: Colors.white,
                    ),
                    label: const Text(
                      'Kalibre',
                      style: TextStyle(fontSize: 11, color: Colors.white),
                    ),
                    backgroundColor: Colors.green,
                    padding: EdgeInsets.zero,
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
          if (_imageBytes != null && _currentMode == AnalysisMode.measurement) ...[
            IconButton(
              icon: const Icon(Icons.undo),
              onPressed: _historyIndex > 0 ? _undo : null,
              tooltip: 'Geri Al',
            ),
            IconButton(
              icon: const Icon(Icons.redo),
              onPressed:
                  _historyIndex < _imageHistory.length - 1 ? _redo : null,
              tooltip: 'Yinele',
            ),
          ],
          if (_imageBytes != null && _currentMode == AnalysisMode.measurement)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: _editImage,
              tooltip: 'Fotoğrafı Düzenle',
            ),
          if (_imageBytes != null && _currentMode == AnalysisMode.measurement)
            IconButton(
              icon:
                  Icon(_showHistogram ? Icons.bar_chart : Icons.bar_chart_outlined),
              onPressed: () {
                setState(() {
                  _showHistogram = !_showHistogram;
                });
                if (_showHistogram && _histogramR.isEmpty) {
                  _calculateHistogram();
                }
              },
              tooltip: 'Histogram',
            ),
          if (_imageBytes != null && _currentMode == AnalysisMode.measurement)
            IconButton(
              icon: Icon(_showExifPanel ? Icons.info : Icons.info_outline),
              onPressed: () {
                setState(() {
                  _showExifPanel = !_showExifPanel;
                });
              },
              tooltip: 'EXIF Bilgisi',
            ),
          if (_imageBytes != null && _currentMode == AnalysisMode.measurement)
            IconButton(
              icon: const Icon(Icons.show_chart),
              onPressed: _showCurvesAdjustment,
              tooltip: 'Curves',
            ),
          if (_imageBytes != null &&
              _originalImageBytes != null &&
              _currentMode == AnalysisMode.measurement)
            IconButton(
              icon: Icon(
                  _showBeforeAfter ? Icons.compare : Icons.compare_outlined),
              onPressed: () {
                setState(() {
                  _showBeforeAfter = !_showBeforeAfter;
                });
              },
              tooltip: 'Önce/Sonra',
            ),
          IconButton(
            icon: Icon(_showAdjustments ? Icons.tune : Icons.tune_outlined),
            onPressed: () {
              setState(() {
                _showAdjustments = !_showAdjustments;
              });
            },
            tooltip: 'Görsel Ayarları',
          ),
          IconButton(
            icon: Icon(
              _showButtonOverlay
                  ? Icons.visibility
                  : Icons.visibility_off,
            ),
            onPressed: () {
              setState(() {
                _showButtonOverlay = !_showButtonOverlay;
              });
            },
            tooltip: 'Button overlay göster/gizle',
          ),
        ],
        IconButton(
          icon: const Icon(Icons.help_outline),
          onPressed: _showTutorial,
        ),
        if (_currentMode == AnalysisMode.measurement &&
            _measurements.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: _completeAnalysis,
          ),
      ],
    );
  }

  String _getAppBarTitle() {
    switch (_currentMode) {
      case AnalysisMode.buttonLabeling:
        return 'Button Etiketleme';
      case AnalysisMode.measurement:
        return 'Diş Bölgesi Seçimi';
      case AnalysisMode.complete:
        return 'Analiz Tamamlandı';
    }
  }

  Widget _buildBody() {
    return Column(
      children: [
        if (_currentMode == AnalysisMode.measurement) ...[
          _buildMeasurementInstructions(),
          _buildAdjustmentPanel(),
          _buildHistogram(),
          _buildExifPanel(),
          _buildToolbar(),
          if (_detectedButtons.isNotEmpty) _buildDetectionInfo(),
        ],
        Expanded(
          child: _buildImageCanvas(),
        ),
        if (_currentMode == AnalysisMode.measurement) _buildMeasurementsList(),
      ],
    );
  }

  Widget _buildMeasurementInstructions() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blue[700]!, Colors.blue[500]!],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.touch_app, color: Colors.white, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Diş Bölgesini Seçin',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Buttonlar analiz edildi (${_detectedButtons.length} adet). Şimdi dişin dentin bölgesinden ölçüm yapın.',
            style: TextStyle(
              color: Colors.white.withOpacity(0.9),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildQuickInstructionChip('1. Araç seç', Icons.build),
              const SizedBox(width: 8),
              _buildQuickInstructionChip('2. Boyut ayarla', Icons.straighten),
              const SizedBox(width: 8),
              _buildQuickInstructionChip('3. Tıkla', Icons.ads_click),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickInstructionChip(String text, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdjustmentPanel() {
    if (!_showAdjustments) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Görsel Ayarları',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.auto_fix_high, size: 20),
                onPressed: _autoAdjust,
                tooltip: 'Otomatik Ayarla',
              ),
              IconButton(
                icon: const Icon(Icons.save, size: 18),
                onPressed: _saveCustomPreset,
                tooltip: 'Ön Ayarı Kaydet',
              ),
              if (_customPresets.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.folder_open, size: 18),
                  onPressed: _loadCustomPreset,
                  tooltip: 'Ön Ayarı Yükle',
                ),
              TextButton(
                onPressed: () {
                  setState(() {
                    _brightness = 0.0;
                    _contrast = 0.0;
                    _saturation = 0.0;
                    _hue = 0.0;
                    _temperature = 0.0;
                    _tint = 0.0;
                    _exposure = 0.0;
                    _shadows = 0.0;
                    _highlights = 0.0;
                    _sharpness = 0.0;
                    _noiseReduction = 0.0;
                    _vignette = 0.0;
                    _selectedFilter = 'None';
                  });
                },
                child: const Text('Tümünü Sıfırla'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _presets.keys.map((presetName) {
              return OutlinedButton(
                onPressed: () {
                  _applyPreset(presetName);
                },
                child: Text(
                  presetName,
                  style: const TextStyle(fontSize: 12),
                ),
              );
            }).toList(),
          ),
          const Divider(height: 24),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.brightness_6, size: 18),
              const SizedBox(width: 8),
              const Text('Parlaklık:', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _brightness,
                  min: -100,
                  max: 100,
                  divisions: 200,
                  label: _brightness.toStringAsFixed(0),
                  onChanged: (value) {
                    setState(() {
                      _brightness = value;
                    });
                  },
                  onChangeEnd: (value) {
                    if (_imageBytes != null) {
                      _saveToHistory(_applyImageAdjustments(_imageBytes!));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _brightness.toStringAsFixed(0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.contrast, size: 18),
              const SizedBox(width: 8),
              const Text('Kontrast:', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _contrast,
                  min: -100,
                  max: 100,
                  divisions: 200,
                  label: _contrast.toStringAsFixed(0),
                  onChanged: (value) {
                    setState(() {
                      _contrast = value;
                    });
                  },
                  onChangeEnd: (value) {
                    if (_imageBytes != null) {
                      _saveToHistory(_applyImageAdjustments(_imageBytes!));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _contrast.toStringAsFixed(0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.filter, size: 18),
              const SizedBox(width: 8),
              const Text('Filtre:', style: TextStyle(fontSize: 13)),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButton<String>(
                  value: _selectedFilter,
                  isExpanded: true,
                  items: _filters.map((filter) {
                    return DropdownMenuItem(
                      value: filter,
                      child: Text(filter),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedFilter = value ?? 'None';
                    });
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.water_drop, size: 18),
              const SizedBox(width: 8),
              const Text('Doygunluk:', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _saturation,
                  min: -100,
                  max: 100,
                  divisions: 200,
                  label: _saturation.toStringAsFixed(0),
                  onChanged: (value) {
                    setState(() {
                      _saturation = value;
                    });
                  },
                  onChangeEnd: (value) {
                    if (_imageBytes != null) {
                      _saveToHistory(_applyImageAdjustments(_imageBytes!));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _saturation.toStringAsFixed(0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.exposure, size: 18),
              const SizedBox(width: 8),
              const Text('Pozlama:', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _exposure,
                  min: -100,
                  max: 100,
                  divisions: 200,
                  label: _exposure.toStringAsFixed(0),
                  onChanged: (value) {
                    setState(() {
                      _exposure = value;
                    });
                  },
                  onChangeEnd: (value) {
                    if (_imageBytes != null) {
                      _saveToHistory(_applyImageAdjustments(_imageBytes!));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _exposure.toStringAsFixed(0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.wb_twilight, size: 18),
              const SizedBox(width: 8),
              const Text('Gölgeler:', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _shadows,
                  min: -100,
                  max: 100,
                  divisions: 200,
                  label: _shadows.toStringAsFixed(0),
                  onChanged: (value) {
                    setState(() {
                      _shadows = value;
                    });
                  },
                  onChangeEnd: (value) {
                    if (_imageBytes != null) {
                      _saveToHistory(_applyImageAdjustments(_imageBytes!));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _shadows.toStringAsFixed(0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.wb_sunny, size: 18),
              const SizedBox(width: 8),
              const Text('Aydınlık:', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _highlights,
                  min: -100,
                  max: 100,
                  divisions: 200,
                  label: _highlights.toStringAsFixed(0),
                  onChanged: (value) {
                    setState(() {
                      _highlights = value;
                    });
                  },
                  onChangeEnd: (value) {
                    if (_imageBytes != null) {
                      _saveToHistory(_applyImageAdjustments(_imageBytes!));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _highlights.toStringAsFixed(0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.palette, size: 18),
              const SizedBox(width: 8),
              const Text('Renk Tonu:', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _hue,
                  min: -180,
                  max: 180,
                  divisions: 360,
                  label: _hue.toStringAsFixed(0),
                  onChanged: (value) {
                    setState(() {
                      _hue = value;
                    });
                  },
                  onChangeEnd: (value) {
                    if (_imageBytes != null) {
                      _saveToHistory(_applyImageAdjustments(_imageBytes!));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _hue.toStringAsFixed(0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.thermostat, size: 18),
              const SizedBox(width: 8),
              const Text('Sıcaklık:', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _temperature,
                  min: -100,
                  max: 100,
                  divisions: 200,
                  label: _temperature.toStringAsFixed(0),
                  onChanged: (value) {
                    setState(() {
                      _temperature = value;
                    });
                  },
                  onChangeEnd: (value) {
                    if (_imageBytes != null) {
                      _saveToHistory(_applyImageAdjustments(_imageBytes!));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _temperature.toStringAsFixed(0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.gradient, size: 18),
              const SizedBox(width: 8),
              const Text('Ton:', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _tint,
                  min: -100,
                  max: 100,
                  divisions: 200,
                  label: _tint.toStringAsFixed(0),
                  onChanged: (value) {
                    setState(() {
                      _tint = value;
                    });
                  },
                  onChangeEnd: (value) {
                    if (_imageBytes != null) {
                      _saveToHistory(_applyImageAdjustments(_imageBytes!));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _tint.toStringAsFixed(0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.blur_off, size: 18),
              const SizedBox(width: 8),
              const Text('Keskinlik:', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _sharpness,
                  min: 0,
                  max: 100,
                  divisions: 100,
                  label: _sharpness.toStringAsFixed(0),
                  onChanged: (value) {
                    setState(() {
                      _sharpness = value;
                    });
                  },
                  onChangeEnd: (value) {
                    if (_imageBytes != null) {
                      _saveToHistory(_applyImageAdjustments(_imageBytes!));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _sharpness.toStringAsFixed(0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.blur_on, size: 18),
              const SizedBox(width: 8),
              const Text('Gürültü Azaltma:', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _noiseReduction,
                  min: 0,
                  max: 100,
                  divisions: 100,
                  label: _noiseReduction.toStringAsFixed(0),
                  onChanged: (value) {
                    setState(() {
                      _noiseReduction = value;
                    });
                  },
                  onChangeEnd: (value) {
                    if (_imageBytes != null) {
                      _saveToHistory(_applyImageAdjustments(_imageBytes!));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _noiseReduction.toStringAsFixed(0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.vignette, size: 18),
              const SizedBox(width: 8),
              const Text('Vignette:', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _vignette,
                  min: 0,
                  max: 100,
                  divisions: 100,
                  label: _vignette.toStringAsFixed(0),
                  onChanged: (value) {
                    setState(() {
                      _vignette = value;
                    });
                  },
                  onChangeEnd: (value) {
                    if (_imageBytes != null) {
                      _saveToHistory(_applyImageAdjustments(_imageBytes!));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  _vignette.toStringAsFixed(0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          Row(
            children: [
              const Icon(Icons.branding_watermark, size: 18),
              const SizedBox(width: 8),
              const Text('Watermark:', style: TextStyle(fontSize: 13)),
              const SizedBox(width: 8),
              Expanded(
                child: Switch(
                  value: _watermarkEnabled,
                  onChanged: (value) {
                    setState(() {
                      _watermarkEnabled = value;
                    });
                  },
                ),
              ),
              if (_watermarkEnabled)
                IconButton(
                  icon: const Icon(Icons.edit, size: 18),
                  onPressed: () async {
                    final text = await showDialog<String>(
                      context: context,
                      builder: (context) => _WatermarkTextDialog(
                        initialText: _watermarkText,
                      ),
                    );
                    if (text != null) {
                      setState(() {
                        _watermarkText = text;
                      });
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Uint8List _applyImageAdjustments(Uint8List imageBytes) {
    if (_brightness == 0 &&
        _contrast == 0 &&
        _saturation == 0 &&
        _hue == 0 &&
        _temperature == 0 &&
        _tint == 0 &&
        _exposure == 0 &&
        _shadows == 0 &&
        _highlights == 0 &&
        _sharpness == 0 &&
        _noiseReduction == 0 &&
        _vignette == 0 &&
        _selectedFilter == 'None' &&
        !_watermarkEnabled) {
      return imageBytes;
    }

    var image = img.decodeImage(imageBytes);
    if (image == null) return imageBytes;

    if (_brightness != 0 ||
        _contrast != 0 ||
        _saturation != 0 ||
        _hue != 0) {
      image = img.adjustColor(
        image,
        brightness: _brightness / 100,
        contrast: 1.0 + (_contrast / 100),
        saturation: 1.0 + (_saturation / 100),
        hue: _hue,
      );
    }

    if (_exposure != 0) {
      image = img.adjustColor(image, exposure: _exposure / 100);
    }

    if (_shadows != 0 || _highlights != 0) {
      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          final pixel = image.getPixel(x, y);

          final luminance =
              (0.299 * pixel.r + 0.587 * pixel.g + 0.114 * pixel.b) / 255;

          int r = pixel.r.toInt();
          int g = pixel.g.toInt();
          int b = pixel.b.toInt();

          if (luminance < 0.5 && _shadows != 0) {
            final factor = 1.0 + (_shadows / 100) * (1.0 - luminance * 2);
            r = (r * factor).clamp(0, 255).toInt();
            g = (g * factor).clamp(0, 255).toInt();
            b = (b * factor).clamp(0, 255).toInt();
          }

          if (luminance > 0.5 && _highlights != 0) {
            final factor = 1.0 + (_highlights / 100) * (luminance * 2 - 1.0);
            r = (r * factor).clamp(0, 255).toInt();
            g = (g * factor).clamp(0, 255).toInt();
            b = (b * factor).clamp(0, 255).toInt();
          }

          image.setPixel(x, y, img.ColorRgb8(r, g, b));
        }
      }
    }

    if (_temperature != 0 || _tint != 0) {
      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          final pixel = image.getPixel(x, y);

          int r = pixel.r.toInt();
          int g = pixel.g.toInt();
          int b = pixel.b.toInt();

          if (_temperature != 0) {
            r = (r + _temperature).clamp(0, 255).toInt();
            b = (b - _temperature).clamp(0, 255).toInt();
          }

          if (_tint != 0) {
            g = (g + _tint).clamp(0, 255).toInt();
          }

          image.setPixel(x, y, img.ColorRgb8(r, g, b));
        }
      }
    }

    switch (_selectedFilter) {
      case 'Grayscale':
        image = img.grayscale(image);
        break;
      case 'Sepia':
        image = img.sepia(image);
        break;
      case 'Invert':
        image = img.invert(image);
        break;
      case 'Sharpen':
        image = img.adjustColor(image, contrast: 1.2);
        break;
      case 'None':
        break;
    }

    if (_sharpness > 0) {
      final kernel = [
        0.0, -_sharpness / 100, 0.0,
        -_sharpness / 100, 1.0 + 4 * _sharpness / 100, -_sharpness / 100,
        0.0, -_sharpness / 100, 0.0,
      ];
      image = img.convolution(image, filter: kernel, div: 1.0);
    }

    if (_noiseReduction > 0) {
      final radius = (_noiseReduction / 100 * 5).toInt();
      if (radius > 0) {
        image = img.gaussianBlur(image, radius: radius);
      }
    }

    if (_vignette > 0) {
      final centerX = image.width / 2;
      final centerY = image.height / 2;
      final maxDist = sqrt(centerX * centerX + centerY * centerY);

      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          final dx = x - centerX;
          final dy = y - centerY;
          final dist = sqrt(dx * dx + dy * dy);
          final factor = 1.0 - (_vignette / 100) * (dist / maxDist);

          final pixel = image.getPixel(x, y);
          final r = (pixel.r * factor).clamp(0, 255).toInt();
          final g = (pixel.g * factor).clamp(0, 255).toInt();
          final b = (pixel.b * factor).clamp(0, 255).toInt();

          image.setPixel(x, y, img.ColorRgb8(r, g, b));
        }
      }
    }

    final needsCurves = _curvesPoints.asMap().entries.any(
      (entry) =>
          (entry.value - (entry.key / (_curvesPoints.length - 1))).abs() > 0.01,
    );
    if (needsCurves) {
      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          final pixel = image.getPixel(x, y);

          final r = _applyCurve(pixel.r.toInt(), _curvesPoints);
          final g = _applyCurve(pixel.g.toInt(), _curvesPoints);
          final b = _applyCurve(pixel.b.toInt(), _curvesPoints);

          image.setPixel(x, y, img.ColorRgb8(r, g, b));
        }
      }
    }

    if (_watermarkEnabled) {
      return _applyWatermark(Uint8List.fromList(img.encodePng(image)));
    }

    return Uint8List.fromList(img.encodePng(image));
  }

  Widget? _buildFAB() {
    if (_currentMode != AnalysisMode.measurement) return null;
    if (_detectedButtons.isEmpty) return null;

    return FloatingActionButton(
      onPressed: () {
        Scaffold.of(context).openDrawer();
      },
      child: Badge(
        label: Text('${_detectedButtons.length}'),
        child: const Icon(Icons.grid_view),
      ),
      tooltip: 'Button listesi',
    );
  }

  Widget _buildToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildToolButton(
                MeasurementType.point,
                Icons.my_location,
                'Nokta',
              ),
              _buildToolButton(
                MeasurementType.circle,
                Icons.circle_outlined,
                'Daire',
              ),
              _buildToolButton(
                MeasurementType.rectangle,
                Icons.crop_square,
                'Kare',
              ),
            ],
          ),
          if (_selectedTool != MeasurementType.point) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.straighten, size: 20, color: Colors.blue),
                const SizedBox(width: 8),
                const Text(
                  'Boyut:',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
                Expanded(
                  child: Slider(
                    value: _toolSize,
                    min: 20,
                    max: 150,
                    divisions: 13,
                    label: '${_toolSize.round()}px',
                    onChanged: (value) {
                      setState(() {
                        _toolSize = value;
                      });
                    },
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${_toolSize.round()}px',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  ),
                ),
                if (_imageBytes != null) ...[
                  const SizedBox(width: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.zoom_in,
                            size: 16, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(
                          '${(_zoomLevel * 100).toInt()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.zoom_out),
                    onPressed: () {
                      final newScale = (_zoomLevel - 0.5).clamp(0.5, 4.0);
                      _transformationController.value =
                          Matrix4.identity()..scale(newScale);
                      setState(() {
                        _zoomLevel = newScale;
                      });
                    },
                    tooltip: 'Uzaklaş',
                  ),
                  IconButton(
                    icon: const Icon(Icons.zoom_in),
                    onPressed: () {
                      final newScale = (_zoomLevel + 0.5).clamp(0.5, 4.0);
                      _transformationController.value =
                          Matrix4.identity()..scale(newScale);
                      setState(() {
                        _zoomLevel = newScale;
                      });
                    },
                    tooltip: 'Yakınlaş',
                  ),
                  IconButton(
                    icon: const Icon(Icons.fit_screen),
                    onPressed: () {
                      _transformationController.value = Matrix4.identity();
                      setState(() {
                        _zoomLevel = 1.0;
                      });
                    },
                    tooltip: 'Sıfırla',
                  ),
                ],
              ],
            ),
          ],
          if (_imageBytes != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                IconButton(
                  icon: Icon(
                    _colorPickerMode ? Icons.colorize : Icons.colorize_outlined,
                    color: _colorPickerMode ? Colors.purple : null,
                  ),
                  onPressed: () {
                    setState(() {
                      _colorPickerMode = !_colorPickerMode;
                    });
                  },
                  tooltip: 'Renk Seç',
                ),
                if (_pickedColor != null)
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: _pickedColor,
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildToolButton(MeasurementType type, IconData icon, String label) {
    final isSelected = _selectedTool == type;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedTool = type;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blue : Colors.grey[100],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? Colors.blue : Colors.grey[300]!,
            width: 2,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? Colors.white : Colors.grey[700],
              size: isSelected ? 32 : 28,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: isSelected ? Colors.white : Colors.grey[700],
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageCanvas() {
    Widget content = Container(
      color: Colors.grey[900],
      width: double.infinity,
      height: double.infinity,
      child: InteractiveViewer(
        transformationController: _transformationController,
        minScale: 0.5,
        maxScale: 4.0,
        onInteractionUpdate: (details) {
          setState(() {
            _zoomLevel = _transformationController.value.getMaxScaleOnAxis();
          });
        },
        child: GestureDetector(
          onTapUp: _handleTap,
          behavior: HitTestBehavior.opaque,
          child: Stack(
            children: [
              if (_imageBytes != null)
                Center(
                  child: _showBeforeAfter && _originalImageBytes != null
                      ? _buildBeforeAfterComparison()
                      : Image.memory(
                          _applyImageAdjustments(_imageBytes!),
                          fit: BoxFit.contain,
                        ),
                )
              else
                Container(
                  color: Colors.grey[300],
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.image, size: 80, color: Colors.grey[500]),
                        const SizedBox(height: 16),
                        Text(
                          'Fotoğraf Yükleniyor...',
                          style: TextStyle(
                            color: Colors.grey[700],
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_showButtonOverlay)
                ..._detectedButtons.map((button) => _buildButtonOverlay(button)),
              ..._measurements.map((m) => _buildMeasurementOverlay(m)),
              if (_isAnalyzing || _isDetecting)
                Container(
                  color: Colors.black54,
                  child: const Center(
                    child: Card(
                      child: Padding(
                        padding: EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 16),
                            Text('Analiz ediliyor...'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    return content;
  }

  Widget _buildHistogram() {
    if (!_showHistogram || _histogramR.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black87,
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                'Histogram:',
                style: TextStyle(color: Colors.white, fontSize: 12),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildHistogramModeChip('RGB'),
                      _buildHistogramModeChip('L'),
                      _buildHistogramModeChip('a'),
                      _buildHistogramModeChip('b'),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 100,
            child: CustomPaint(
              painter: _histogramMode == 'RGB'
                  ? _HistogramPainter(
                      histogramR: _histogramR,
                      histogramG: _histogramG,
                      histogramB: _histogramB,
                      maxValue: _getMaxHistogramValue(),
                    )
                  : _LabHistogramPainter(
                      histogram: _getSelectedHistogram(),
                      maxValue: _getMaxHistogramValue(),
                      color: _getHistogramColor(),
                    ),
              size: const Size(double.infinity, 100),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBeforeAfterComparison() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            Image.memory(
              _applyImageAdjustments(_imageBytes!),
              fit: BoxFit.contain,
            ),
            ClipRect(
              clipper: _BeforeAfterClipper(_compareSliderPosition),
              child: Image.memory(
                _originalImageBytes!,
                fit: BoxFit.contain,
              ),
            ),
            Positioned.fill(
              child: GestureDetector(
                onHorizontalDragUpdate: (details) {
                  setState(() {
                    _compareSliderPosition =
                        (details.localPosition.dx / constraints.maxWidth)
                            .clamp(0.0, 1.0);
                  });
                },
                child: CustomPaint(
                  painter: _CompareLinePainter(_compareSliderPosition),
                ),
              ),
            ),
            Positioned(
              left: 10,
              top: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'ÖNCE',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
            Positioned(
              right: 10,
              top: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'SONRA',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _applyPreset(String presetName) {
    final preset = _presets[presetName];
    if (preset == null) return;

    setState(() {
      _brightness = preset['brightness'] ?? 0.0;
      _contrast = preset['contrast'] ?? 0.0;
      _saturation = preset['saturation'] ?? 0.0;
      _hue = preset['hue'] ?? 0.0;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$presetName ön ayarı uygulandı'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  Future<void> _showCurvesAdjustment() async {
    _showCurvesDialog = true;
    final result = await showDialog<List<double>>(
      context: context,
      builder: (context) => _CurvesDialog(initialPoints: _curvesPoints),
    );

    if (result != null) {
      setState(() {
        _curvesPoints = result;
      });
    }
    _showCurvesDialog = false;
  }

  int _applyCurve(int value, List<double> points) {
    final normalized = value / 255.0;

    for (int i = 0; i < points.length - 1; i++) {
      final x1 = i / (points.length - 1);
      final x2 = (i + 1) / (points.length - 1);

      if (normalized >= x1 && normalized <= x2) {
        final t = (normalized - x1) / (x2 - x1);
        final y = points[i] + t * (points[i + 1] - points[i]);
        return (y * 255).clamp(0, 255).toInt();
      }
    }

    return value;
  }

  void _saveToHistory(Uint8List imageBytes) {
    if (_historyIndex < _imageHistory.length - 1) {
      _imageHistory.removeRange(_historyIndex + 1, _imageHistory.length);
    }

    _imageHistory.add(Uint8List.fromList(imageBytes));
    _historyIndex = _imageHistory.length - 1;

    if (_imageHistory.length > 10) {
      _imageHistory.removeAt(0);
      _historyIndex--;
    }
  }

  void _undo() {
    if (_historyIndex > 0) {
      setState(() {
        _historyIndex--;
        _imageBytes = Uint8List.fromList(_imageHistory[_historyIndex]);
      });
    }
  }

  void _redo() {
    if (_historyIndex < _imageHistory.length - 1) {
      setState(() {
        _historyIndex++;
        _imageBytes = Uint8List.fromList(_imageHistory[_historyIndex]);
      });
    }
  }

  Future<void> _saveCustomPreset() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _PresetNameDialog(),
    );

    if (name == null || name.isEmpty) return;

    setState(() {
      _customPresets[name] = {
        'brightness': _brightness,
        'contrast': _contrast,
        'saturation': _saturation,
        'hue': _hue,
        'temperature': _temperature,
        'tint': _tint,
        'exposure': _exposure,
        'shadows': _shadows,
        'highlights': _highlights,
        'sharpness': _sharpness,
        'noiseReduction': _noiseReduction,
        'vignette': _vignette,
      };
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$name ön ayarı kaydedildi'),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _loadCustomPreset() async {
    final presetName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ön Ayar Seç'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: _customPresets.keys.map((name) {
            return ListTile(
              title: Text(name),
              trailing: IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () {
                  setState(() {
                    _customPresets.remove(name);
                  });
                  Navigator.pop(context);
                },
              ),
              onTap: () => Navigator.pop(context, name),
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
        ],
      ),
    );

    if (presetName == null) return;

    final preset = _customPresets[presetName];
    if (preset == null) return;

    setState(() {
      _brightness = preset['brightness'] ?? 0.0;
      _contrast = preset['contrast'] ?? 0.0;
      _saturation = preset['saturation'] ?? 0.0;
      _hue = preset['hue'] ?? 0.0;
      _temperature = preset['temperature'] ?? 0.0;
      _tint = preset['tint'] ?? 0.0;
      _exposure = preset['exposure'] ?? 0.0;
      _shadows = preset['shadows'] ?? 0.0;
      _highlights = preset['highlights'] ?? 0.0;
      _sharpness = preset['sharpness'] ?? 0.0;
      _noiseReduction = preset['noiseReduction'] ?? 0.0;
      _vignette = preset['vignette'] ?? 0.0;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$presetName ön ayarı yüklendi'),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _calculateHistogram() async {
    if (_imageBytes == null) return;

    final image = img.decodeImage(_imageBytes!);
    if (image == null) return;

    final histR = List<int>.filled(256, 0);
    final histG = List<int>.filled(256, 0);
    final histB = List<int>.filled(256, 0);

    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);
        histR[pixel.r.toInt()]++;
        histG[pixel.g.toInt()]++;
        histB[pixel.b.toInt()]++;
      }
    }

    setState(() {
      _histogramR = histR;
      _histogramG = histG;
      _histogramB = histB;
    });

    await _calculateLabHistogram();
  }

  Future<void> _calculateLabHistogram() async {
    if (_imageBytes == null) return;

    final image = img.decodeImage(_imageBytes!);
    if (image == null) return;

    final histL = List<int>.filled(101, 0);
    final histA = List<int>.filled(256, 0);
    final histB = List<int>.filled(256, 0);

    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);

        final r = pixel.r / 255;
        final g = pixel.g / 255;
        final b = pixel.b / 255;

        final l = (0.2126 * r + 0.7152 * g + 0.0722 * b) * 100;
        final a = (r - g) * 128 + 128;
        final bVal = (g - b) * 128 + 128;

        histL[l.clamp(0, 100).toInt()]++;
        histA[a.clamp(0, 255).toInt()]++;
        histB[bVal.clamp(0, 255).toInt()]++;
      }
    }

    setState(() {
      _histogramL = histL;
      _histogramA = histA;
      _histogramLabB = histB;
    });
  }

  Future<void> _readExifData() async {
    if (_imageBytes == null) return;

    try {
      final exifData = await readExifFromBytes(_imageBytes!);

      setState(() {
        _exifData = {
          'Make': exifData['Image Make']?.toString(),
          'Model': exifData['Image Model']?.toString(),
          'DateTime': exifData['Image DateTime']?.toString(),
          'ISO': exifData['EXIF ISOSpeedRatings']?.toString(),
          'FNumber': exifData['EXIF FNumber']?.toString(),
          'ExposureTime': exifData['EXIF ExposureTime']?.toString(),
          'FocalLength': exifData['EXIF FocalLength']?.toString(),
          'Flash': exifData['EXIF Flash']?.toString(),
          'WhiteBalance': exifData['EXIF WhiteBalance']?.toString(),
          'ColorSpace': exifData['EXIF ColorSpace']?.toString(),
        };
      });
    } catch (e) {
      debugPrint('EXIF okuma hatası: $e');
      setState(() {
        _exifData = {};
      });
    }
  }

  Widget _buildExifPanel() {
    if (!_showExifPanel || _exifData == null) return const SizedBox.shrink();

    final hasData =
        _exifData!.values.any((v) => v != null && v.toString().isNotEmpty);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.camera_alt, size: 18, color: Colors.grey[700]),
              const SizedBox(width: 8),
              const Text(
                'EXIF Verileri',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!hasData)
            const Text(
              'Bu fotoğrafta EXIF verisi bulunamadı',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _exifData!.entries
                  .where((e) => e.value != null && e.value.toString().isNotEmpty)
                  .map(
                    (entry) => _buildExifChip(entry.key, entry.value.toString()),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildExifChip(String label, String value) {
    return Chip(
      label: Text(
        '$label: $value',
        style: const TextStyle(fontSize: 11),
      ),
      backgroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  Widget _buildHistogramModeChip(String mode) {
    final isSelected = _histogramMode == mode;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: ChoiceChip(
        label: Text(
          mode,
          style: TextStyle(
            fontSize: 11,
            color: isSelected ? Colors.white : Colors.grey[300],
          ),
        ),
        selected: isSelected,
        onSelected: (selected) {
          setState(() {
            _histogramMode = mode;
          });
        },
        selectedColor: Colors.blue,
        backgroundColor: Colors.grey[800],
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  List<int> _getSelectedHistogram() {
    switch (_histogramMode) {
      case 'L':
        return _histogramL;
      case 'a':
        return _histogramA;
      case 'b':
        return _histogramLabB;
      default:
        return _histogramR;
    }
  }

  Color _getHistogramColor() {
    switch (_histogramMode) {
      case 'L':
        return Colors.white;
      case 'a':
        return Colors.red;
      case 'b':
        return Colors.yellow;
      default:
        return Colors.blue;
    }
  }

  double _getMaxHistogramValue() {
    final allValues = [
      ..._histogramR,
      ..._histogramG,
      ..._histogramB,
      ..._histogramL,
      ..._histogramA,
      ..._histogramLabB,
    ];
    return allValues.isEmpty
        ? 1.0
        : allValues.reduce((a, b) => a > b ? a : b).toDouble();
  }

  Uint8List _applyWatermark(Uint8List imageBytes) {
    if (!_watermarkEnabled) return imageBytes;

    var image = img.decodeImage(imageBytes);
    if (image == null) return imageBytes;

    image = img.drawString(
      image,
      _watermarkText,
      font: img.arial24,
      x: image.width - 150,
      y: image.height - 30,
      color: img.ColorRgb8(255, 255, 255),
    );

    return Uint8List.fromList(img.encodePng(image));
  }

  Future<void> _pickColor(Offset position) async {
    if (_imageBytes == null) return;

    try {
      final image = img.decodeImage(_imageBytes!);
      if (image == null) return;

      final renderBox = context.findRenderObject() as RenderBox?;
      if (renderBox == null) return;

      final imageWidth = image.width.toDouble();
      final imageHeight = image.height.toDouble();

      final x = (position.dx / renderBox.size.width * imageWidth)
          .toInt()
          .clamp(0, image.width - 1);
      final y = (position.dy / renderBox.size.height * imageHeight)
          .toInt()
          .clamp(0, image.height - 1);

      final pixel = image.getPixel(x, y);
      final color = Color.fromARGB(
        255,
        pixel.r.toInt(),
        pixel.g.toInt(),
        pixel.b.toInt(),
      );

      setState(() {
        _pickedColor = color;
      });

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Seçilen Renk'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: color,
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'RGB: ${pixel.r.toInt()}, ${pixel.g.toInt()}, ${pixel.b.toInt()}',
              ),
              const SizedBox(height: 8),
              Text(
                'HEX: #${color.value.toRadixString(16).substring(2).toUpperCase()}',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Kapat'),
            ),
          ],
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Renk seçme hatası: $e')),
      );
    }
  }

  Future<void> _autoAdjust() async {
    if (_imageBytes == null) return;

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
                Text('Otomatik ayarlanıyor...'),
              ],
            ),
          ),
        ),
      ),
    );

    await Future.delayed(const Duration(milliseconds: 500));

    final image = img.decodeImage(_imageBytes!);
    if (image == null) {
      if (mounted) Navigator.pop(context);
      return;
    }

    int totalR = 0, totalG = 0, totalB = 0;
    int pixels = 0;

    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);
        totalR += pixel.r.toInt();
        totalG += pixel.g.toInt();
        totalB += pixel.b.toInt();
        pixels++;
      }
    }

    final avgR = totalR / pixels;
    final avgG = totalG / pixels;
    final avgB = totalB / pixels;
    final avgBrightness = (avgR + avgG + avgB) / 3;

    final targetBrightness = 128.0;
    final brightnessDiff = targetBrightness - avgBrightness;
    final newBrightness = (brightnessDiff / 1.28).clamp(-100.0, 100.0);

    final newContrast = avgBrightness < 100 ? 20.0 : 10.0;

    setState(() {
      _brightness = newBrightness;
      _contrast = newContrast;
      _saturation = 5.0;
    });

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Otomatik ayarlama tamamlandı'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _editImage() async {
    if (_imageBytes == null) return;

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.crop),
              title: const Text('Kırp'),
              onTap: () {
                Navigator.pop(context);
                _cropImage();
              },
            ),
            ListTile(
              leading: const Icon(Icons.rotate_right),
              title: const Text('Sağa Döndür'),
              onTap: () {
                Navigator.pop(context);
                _rotateImage(90);
              },
            ),
            ListTile(
              leading: const Icon(Icons.rotate_left),
              title: const Text('Sola Döndür'),
              onTap: () {
                Navigator.pop(context);
                _rotateImage(-90);
              },
            ),
            ListTile(
              leading: const Icon(Icons.flip),
              title: const Text('Yatay Çevir'),
              onTap: () {
                Navigator.pop(context);
                _flipImage(horizontal: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.flip),
              title: const Text('Dikey Çevir'),
              onTap: () {
                Navigator.pop(context);
                _flipImage(horizontal: false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cropImage() async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Kırpma özelliği mobil odaklı temizlikte kaldırıldı'),
      ),
    );
  }

  Future<void> _rotateImage(int degrees) async {
    try {
      final image = img.decodeImage(_imageBytes!);
      if (image == null) return;

      final rotated = img.copyRotate(image, angle: degrees.toDouble());
      final bytes = Uint8List.fromList(img.encodePng(rotated));

      setState(() {
        _imageBytes = bytes;
        _measurements.clear();
        _detectedButtons.clear();
        _zoomLevel = 1.0;
        _transformationController.value = Matrix4.identity();
      });

      await _detectButtons();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fotoğraf döndürüldü. Ölçümler temizlendi.'),
            backgroundColor: Colors.blue,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Döndürme hatası: $e')),
        );
      }
    }
  }

  Future<void> _flipImage({required bool horizontal}) async {
    try {
      final image = img.decodeImage(_imageBytes!);
      if (image == null) return;

      final flipped =
          horizontal ? img.flipHorizontal(image) : img.flipVertical(image);
      final bytes = Uint8List.fromList(img.encodePng(flipped));

      setState(() {
        _imageBytes = bytes;
        _measurements.clear();
        _detectedButtons.clear();
        _zoomLevel = 1.0;
        _transformationController.value = Matrix4.identity();
      });

      await _detectButtons();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Fotoğraf ${horizontal ? "yatay" : "dikey"} çevrildi. Ölçümler temizlendi.',
            ),
            backgroundColor: Colors.purple,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Çevirme hatası: $e')),
        );
      }
    }
  }

  Future<Uint8List> _compressImage(Uint8List bytes,
      {int quality = 85}) async {
    try {
      final image = img.decodeImage(bytes);
      if (image == null) return bytes;

      const maxWidth = 1920;
      const maxHeight = 1920;

      img.Image resized = image;
      if (image.width > maxWidth || image.height > maxHeight) {
        resized = img.copyResize(
          image,
          width: image.width > maxWidth ? maxWidth : null,
          height: image.height > maxHeight ? maxHeight : null,
        );
      }

      final compressed = img.encodeJpg(resized, quality: quality);
      return Uint8List.fromList(compressed);
    } catch (e) {
      debugPrint('Sıkıştırma hatası: $e');
      return bytes;
    }
  }

  Future<void> _detectButtons() async {
    if (_imageBytes == null) return;

    setState(() => _isDetecting = true);

    try {
      final buttons = await ButtonDetectionService.detectButtons(_imageBytes!);

      setState(() {
        _detectedButtons = buttons;
        _isDetecting = false;
      });

      if (buttons.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${buttons.length} button algılandı!'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );

        _showButtonLabelingDialog();
      } else {
        setState(() => _isDetecting = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Button algılanamadı. Manuel ölçüm yapabilirsiniz.'),
              duration: Duration(seconds: 3),
            ),
          );
          setState(() {
            _currentMode = AnalysisMode.measurement;
          });
        }
      }
    } catch (e) {
      setState(() => _isDetecting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Button algılama hatası: $e')),
        );
        setState(() {
          _currentMode = AnalysisMode.measurement;
        });
      }
    }
  }

  Future<void> _showButtonLabelingDialog() async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.label, color: Colors.blue),
              SizedBox(width: 8),
              Text('Button Etiketleme'),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${_detectedButtons.length} button algılandı. Her birine shade değeri girin:',
                  style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _detectedButtons.length,
                    itemBuilder: (context, index) {
                      final button = _detectedButtons[index];
                      return Card(
                        elevation: 2,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.blue,
                            child: Text(
                              '${button.buttonNumber}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (button.hasLabValues)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.lightbulb_outline,
                                        size: 16,
                                        color: Colors.orange,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Öneri: ${ShadePredictor.predictShade(button.lStar!, button.aStar!, button.bStar!)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.orange[700],
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              TextField(
                                decoration: const InputDecoration(
                                  labelText: 'Shade (ör: A2, B3)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                textCapitalization:
                                    TextCapitalization.characters,
                                onChanged: (value) {
                                  setState(() {
                                    _detectedButtons[index] = button.copyWith(
                                      shadeLabel:
                                          value.isNotEmpty ? value : null,
                                    );
                                  });
                                  setDialogState(() {});
                                },
                              ),
                            ],
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              setState(() {
                                _detectedButtons.removeAt(index);
                              });
                              setDialogState(() {});
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() {
                  _detectedButtons.clear();
                });
                Navigator.pop(context);
              },
              child: const Text('Button Kullanma'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _analyzeButtonsAndStartMeasurement();
              },
              child: const Text('Devam Et'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _analyzeButtons() async {
    setState(() => _isAnalyzing = true);

    final mockLabValues = [
      {'L': 75.0, 'a': 1.5, 'b': 16.0},
      {'L': 78.0, 'a': -0.5, 'b': 14.0},
      {'L': 70.0, 'a': 2.0, 'b': 18.0},
    ];

    for (int i = 0; i < _detectedButtons.length; i++) {
      await Future.delayed(const Duration(milliseconds: 300));

      final button = _detectedButtons[i];
      final labValue = mockLabValues[i % mockLabValues.length];

      final analyzedButton = button.copyWith(
        lStar: labValue['L'],
        aStar: labValue['a'],
        bStar: labValue['b'],
      );

      setState(() {
        _detectedButtons[i] = analyzedButton;
      });

      if (button.shadeLabel != null) {
        final measurement = MeasurementPoint(
          id: const Uuid().v4(),
          type: MeasurementType.rectangle,
          x: button.center.dx,
          y: button.center.dy,
          width: button.boundingBox.width,
          height: button.boundingBox.height,
          lStar: labValue['L']!,
          aStar: labValue['a']!,
          bStar: labValue['b']!,
          label: 'Button ${button.buttonNumber} (${button.shadeLabel})',
          measuredAt: DateTime.now(),
        );

        setState(() {
          _measurements.add(measurement);
        });
      }
    }

    setState(() => _isAnalyzing = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_detectedButtons.length} button analiz edildi! (Mock)',
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _analyzeButtonsAndStartMeasurement() async {
    setState(() => _isAnalyzing = true);

    // Yeniden etiketleme/analiz yapılırsa, sadece button ölçümlerini güncelle.
    setState(() {
      _measurements.removeWhere((m) => m.label.startsWith('Button'));
    });

    // MOCK LAB VALUES
    final mockLabValues = [
      {'L': 75.0, 'a': 1.5, 'b': 16.0}, // A2
      {'L': 78.0, 'a': -0.5, 'b': 14.0}, // A1
      {'L': 70.0, 'a': 2.0, 'b': 18.0}, // A3
    ];

    for (int i = 0; i < _detectedButtons.length; i++) {
      await Future.delayed(const Duration(milliseconds: 300));

      final button = _detectedButtons[i];
      final labValue = mockLabValues[i % mockLabValues.length];

      final analyzedButton = button.copyWith(
        lStar: labValue['L'],
        aStar: labValue['a'],
        bStar: labValue['b'],
      );

      setState(() {
        _detectedButtons[i] = analyzedButton;
      });

      // Button'dan ölçüm oluştur
      if (button.shadeLabel != null) {
        final measurement = MeasurementPoint(
          id: const Uuid().v4(),
          type: MeasurementType.rectangle,
          x: button.center.dx,
          y: button.center.dy,
          width: button.boundingBox.width,
          height: button.boundingBox.height,
          lStar: labValue['L']!,
          aStar: labValue['a']!,
          bStar: labValue['b']!,
          label: 'Button ${button.buttonNumber} (${button.shadeLabel})',
          measuredAt: DateTime.now(),
        );

        setState(() {
          _measurements.add(measurement);
        });
      }
    }

    setState(() {
      _isAnalyzing = false;
      _currentMode = AnalysisMode.measurement; // ÖLÇÜM MODUNA GEÇ
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Buttonlar analiz edildi! Şimdi diş bölgesini seçin.',
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Widget _buildButtonOverlay(DetectedButton button) {
    return Positioned(
      left: button.boundingBox.left,
      top: button.boundingBox.top,
      child: IgnorePointer(
        child: Container(
          width: button.boundingBox.width,
          height: button.boundingBox.height,
          decoration: BoxDecoration(
            border: Border.all(
              color: button.isLabeled ? Colors.green : Colors.orange,
              width: 3,
            ),
            color: (button.isLabeled ? Colors.green : Colors.orange)
                .withOpacity(0.2),
          ),
          child: Stack(
            children: [
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: button.isLabeled ? Colors.green : Colors.orange,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${button.buttonNumber}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              if (button.shadeLabel != null)
                Positioned(
                  bottom: 4,
                  left: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      button.shadeLabel!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${(button.confidence * 100).toInt()}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetectionInfo() {
    final labeledCount = _detectedButtons.where((b) => b.isLabeled).length;

    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Colors.blue),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_detectedButtons.length} Button Algılandı',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue[900],
                  ),
                ),
                Text(
                  '$labeledCount/${_detectedButtons.length} etiketlendi',
                  style: TextStyle(fontSize: 12, color: Colors.blue[700]),
                ),
              ],
            ),
          ),
          if (labeledCount < _detectedButtons.length)
            TextButton(
              onPressed: _showButtonLabelingDialog,
              child: const Text('Etiketle'),
            ),
        ],
      ),
    );
  }

  Widget _buildButtonDrawer() {
    return Drawer(
      child: Column(
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(
              color: Colors.blue,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Icon(Icons.palette, size: 48, color: Colors.white),
                const SizedBox(height: 8),
                const Text(
                  'Algılanan Buttonlar',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${_detectedButtons.length} button',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          if (_detectedButtons.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.search_off, size: 64, color: Colors.grey[400]),
                    const SizedBox(height: 16),
                    const Text(
                      'Button algılanmadı',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _detectedButtons.length,
                itemBuilder: (context, index) {
                  final button = _detectedButtons[index];
                  return ButtonInfoCard(
                    button: button,
                    onDelete: () {
                      setState(() {
                        _detectedButtons.removeAt(index);
                      });
                    },
                    onTap: () {
                      // Button'a scroll et/zoom yap
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _detectButtons,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Yeniden Algıla'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _detectedButtons.clear();
                      });
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.delete_sweep),
                    label: const Text('Tümünü Temizle'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMeasurementOverlay(MeasurementPoint measurement) {
    final size = (measurement.radius ?? measurement.width ?? 5);
    return Positioned(
      left: measurement.x - size / 2,
      top: measurement.y - (measurement.radius ?? measurement.height ?? 5) / 2,
      child: IgnorePointer(
        child: Container(
          width: measurement.type == MeasurementType.circle
              ? (measurement.radius! * 2)
              : (measurement.width ?? 10),
          height: measurement.type == MeasurementType.circle
              ? (measurement.radius! * 2)
              : (measurement.height ?? 10),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.blue, width: 2),
            color: Colors.blue.withOpacity(0.2),
            shape: measurement.type == MeasurementType.circle
                ? BoxShape.circle
                : BoxShape.rectangle,
          ),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.blue,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                measurement.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMeasurementsList() {
    // Sadece button olmayan ölçümleri göster
    final toothMeasurements = _measurements
        .where((m) => !m.label.startsWith('Button'))
        .toList();

    if (toothMeasurements.isEmpty) {
      return Container(
        height: 140,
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
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.touch_app, size: 32, color: Colors.grey[400]),
              const SizedBox(height: 8),
              const Text(
                'Diş üzerinde ölçüm yapmak için tıklayın',
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      height: 180,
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.colorize, size: 20, color: Colors.blue),
                    const SizedBox(width: 8),
                    Text(
                      'Diş Ölçümleri (${toothMeasurements.length})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (toothMeasurements.isNotEmpty)
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _measurements.removeWhere(
                          (m) => !m.label.startsWith('Button'),
                        );
                      });
                    },
                    icon: const Icon(Icons.delete_sweep, size: 18),
                    label: const Text('Temizle'),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: toothMeasurements.length,
              itemBuilder: (context, index) {
                final measurement = toothMeasurements[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  elevation: 2,
                  child: Container(
                    width: 180,
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: Colors.green,
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit, size: 18),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () => _editMeasurement(
                                    _measurements.indexOf(measurement),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete, size: 18),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  color: Colors.red,
                                  onPressed: () {
                                    setState(() {
                                      _measurements.remove(measurement);
                                    });
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          measurement.label,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          measurement.labString,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _editMeasurement(int index) async {
    final measurement = _measurements[index];
    final controller = TextEditingController(text: measurement.label);

    final newLabel = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Etiketi Düzenle'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Yeni Etiket',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
          onSubmitted: (value) {
            if (value.isNotEmpty) {
              Navigator.pop(context, value);
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () {
              if (controller.text.isNotEmpty) {
                Navigator.pop(context, controller.text);
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (newLabel != null && newLabel != measurement.label) {
      setState(() {
        _measurements[index] = MeasurementPoint(
          id: measurement.id,
          type: measurement.type,
          x: measurement.x,
          y: measurement.y,
          radius: measurement.radius,
          width: measurement.width,
          height: measurement.height,
          lStar: measurement.lStar,
          aStar: measurement.aStar,
          bStar: measurement.bStar,
          label: newLabel,
          measuredAt: measurement.measuredAt,
        );
      });
    }
  }

  void _showTutorial() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.school, color: Colors.blue),
            SizedBox(width: 8),
            Text('Nasıl Kullanılır?'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildTutorialStep(
                '1',
                'Ölçüm Aracı Seç',
                'Nokta, Daire veya Kare araçlarından birini seçin. Daire ve Kare için boyut ayarlayabilirsiniz.',
                Icons.touch_app,
                Colors.blue,
              ),
              const Divider(height: 24),
              _buildTutorialStep(
                '2',
                'Fotoğrafa Tıkla',
                'Ölçmek istediğiniz noktaya dokunun. Button veya diş üzerinde ölçüm yapabilirsiniz.',
                Icons.ads_click,
                Colors.green,
              ),
              const Divider(height: 24),
              _buildTutorialStep(
                '3',
                'Etiket Gir',
                'Ölçüme açıklayıcı bir isim verin (ör: "Diş-Dentin", "Button A2").',
                Icons.label,
                Colors.orange,
              ),
              const Divider(height: 24),
              _buildTutorialStep(
                '4',
                'Zoom Kullan',
                'İki parmakla yakınlaştırıp uzaklaştırabilirsiniz.',
                Icons.zoom_in,
                Colors.purple,
              ),
              const Divider(height: 24),
              _buildTutorialStep(
                '5',
                'Tamamla',
                'Tüm ölçümler bitince ✓ butonuna basın.',
                Icons.check_circle,
                Colors.teal,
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

  Widget _buildTutorialStep(
    String number,
    String title,
    String description,
    IconData icon,
    Color color,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 20, color: color),
                  const SizedBox(width: 6),
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[700],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _completeAnalysis() async {
    if (_measurements.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('En az bir ölçüm yapmalısınız')),
      );
      return;
    }

    final avgL = _measurements
            .map((m) => m.lStar)
            .reduce((a, b) => a + b) /
        _measurements.length;
    final avgA = _measurements
            .map((m) => m.aStar)
            .reduce((a, b) => a + b) /
        _measurements.length;
    final avgB = _measurements
            .map((m) => m.bStar)
            .reduce((a, b) => a + b) /
        _measurements.length;

    final shade = ImageAnalysisService.determineShade(avgL, avgA, avgB);

    final buttonCount = _measurements.where((m) => m.label.startsWith('Button')).length;
    final toothCount = _measurements.where((m) => !m.label.startsWith('Button')).length;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 8),
            Text('Analiz Özeti'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Toplam ${_measurements.length} ölçüm yapıldı',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.palette, size: 16, color: Colors.orange),
                const SizedBox(width: 4),
                Text('$buttonCount button'),
                const SizedBox(width: 16),
                const Icon(Icons.colorize, size: 16, color: Colors.blue),
                const SizedBox(width: 4),
                Text('$toothCount diş bölgesi'),
              ],
            ),
            const Divider(height: 24),
            _buildResultRow('Ortalama L*', avgL.toStringAsFixed(1)),
            _buildResultRow('Ortalama a*', avgA.toStringAsFixed(1)),
            _buildResultRow('Ortalama b*', avgB.toStringAsFixed(1)),
            const Divider(height: 24),
            _buildResultRow('Vita Shade', shade, isHighlight: true),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);

              final analysisData = {
                'lStar': avgL,
                'aStar': avgA,
                'bStar': avgB,
                'shade': shade,
                'analyzedAt': DateTime.now().toIso8601String(),
                'measurements': _measurements.map((m) => m.toMap()).toList(),
              };

              Navigator.pop(context, analysisData);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  Widget _buildResultRow(
    String label,
    String value, {
    bool isHighlight = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[700],
              fontWeight: isHighlight ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: isHighlight ? 18 : 14,
              color: isHighlight ? Colors.blue : Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  void _handleTap(TapUpDetails details) async {
    if (_colorPickerMode) {
      _pickColor(details.localPosition);
      return;
    }

    if (_currentMode != AnalysisMode.measurement) return;
    if (_isAnalyzing || _imageBytes == null) return;

    setState(() {
      _isAnalyzing = true;
    });

    try {
      final x = details.localPosition.dx;
      final y = details.localPosition.dy;

      Map<String, double> labValues;

      switch (_selectedTool) {
        case MeasurementType.point:
          labValues = await ImageAnalysisService.analyzePoint(
            _imageBytes!,
            x,
            y,
          );
          break;
        case MeasurementType.circle:
          labValues = await ImageAnalysisService.analyzeCircle(
            _imageBytes!,
            x,
            y,
            _toolSize / 2,
          );
          break;
        case MeasurementType.rectangle:
          labValues = await ImageAnalysisService.analyzeRectangle(
            _imageBytes!,
            x - _toolSize / 2,
            y - _toolSize / 2,
            _toolSize,
            _toolSize,
          );
          break;
        default:
          setState(() {
            _isAnalyzing = false;
          });
          return;
      }

      final activeCalibration = await DatabaseService().getActiveCalibration();
      if (activeCalibration != null) {
        labValues = await ImageAnalysisService.applyCalibration(
          labValues,
          activeCalibration,
        );
      }

      final label = await _getLabelFromUser();
      if (label == null) {
        setState(() {
          _isAnalyzing = false;
        });
        return;
      }

      final measurement = MeasurementPoint(
        id: const Uuid().v4(),
        type: _selectedTool,
        x: x,
        y: y,
        radius: _selectedTool == MeasurementType.circle ? _toolSize / 2 : null,
        width: _selectedTool == MeasurementType.rectangle ? _toolSize : null,
        height: _selectedTool == MeasurementType.rectangle ? _toolSize : null,
        lStar: labValues['L']!,
        aStar: labValues['a']!,
        bStar: labValues['b']!,
        label: label,
        measuredAt: DateTime.now(),
      );

      setState(() {
        _measurements.add(measurement);
        _isAnalyzing = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text('$label eklendi - L:${labValues['L']!.toStringAsFixed(1)}'),
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (e) {
      setState(() {
        _isAnalyzing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Analiz hatası: $e')),
      );
    }
  }

  Future<String?> _getLabelFromUser() async {
    final controller = TextEditingController();

    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ölçüm Etiketi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bu ölçüme bir isim verin:',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Etiket',
                hintText: 'ör: Diş-Dentin',
                border: OutlineInputBorder(),
              ),
              autofocus: true,
              onSubmitted: (value) {
                if (value.isNotEmpty) {
                  Navigator.pop(context, value);
                }
              },
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildQuickLabel('Diş-Dentin', controller),
                _buildQuickLabel('Diş-Enamel', controller),
                _buildQuickLabel('Diş-İncisal', controller),
                _buildQuickLabel('Diş-Servikal', controller),
                _buildQuickLabel('Diş-Orta', controller),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.isNotEmpty) {
                Navigator.pop(context, controller.text);
              }
            },
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickLabel(String label, TextEditingController controller) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      onPressed: () {
        controller.text = label;
      },
    );
  }
}

class _HistogramPainter extends CustomPainter {
  final List<int> histogramR;
  final List<int> histogramG;
  final List<int> histogramB;
  final double maxValue;

  _HistogramPainter({
    required this.histogramR,
    required this.histogramG,
    required this.histogramB,
    required this.maxValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final barWidth = width / 256;

    for (int i = 0; i < 256; i++) {
      final x = i * barWidth;

      final heightR = (histogramR[i] / maxValue) * height;
      final paintR = Paint()
        ..color = Colors.red.withOpacity(0.5)
        ..style = PaintingStyle.fill;
      canvas.drawRect(
        Rect.fromLTWH(x, height - heightR, barWidth, heightR),
        paintR,
      );

      final heightG = (histogramG[i] / maxValue) * height;
      final paintG = Paint()
        ..color = Colors.green.withOpacity(0.5)
        ..style = PaintingStyle.fill;
      canvas.drawRect(
        Rect.fromLTWH(x, height - heightG, barWidth, heightG),
        paintG,
      );

      final heightB = (histogramB[i] / maxValue) * height;
      final paintB = Paint()
        ..color = Colors.blue.withOpacity(0.5)
        ..style = PaintingStyle.fill;
      canvas.drawRect(
        Rect.fromLTWH(x, height - heightB, barWidth, heightB),
        paintB,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _LabHistogramPainter extends CustomPainter {
  final List<int> histogram;
  final double maxValue;
  final Color color;

  _LabHistogramPainter({
    required this.histogram,
    required this.maxValue,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (histogram.isEmpty) return;

    final width = size.width;
    final height = size.height;
    final barWidth = width / histogram.length;

    final paint = Paint()
      ..color = color.withOpacity(0.7)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < histogram.length; i++) {
      final x = i * barWidth;
      final barHeight = (histogram[i] / maxValue) * height;

      canvas.drawRect(
        Rect.fromLTWH(x, height - barHeight, barWidth, barHeight),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _BeforeAfterClipper extends CustomClipper<Rect> {
  final double position;

  _BeforeAfterClipper(this.position);

  @override
  Rect getClip(Size size) {
    return Rect.fromLTRB(0, 0, size.width * position, size.height);
  }

  @override
  bool shouldReclip(covariant CustomClipper<Rect> oldClipper) => true;
}

class _CompareLinePainter extends CustomPainter {
  final double position;

  _CompareLinePainter(this.position);

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width * position;

    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      paint,
    );

    final circlePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    canvas.drawCircle(
      Offset(x, size.height / 2),
      20,
      circlePaint,
    );

    final arrowPaint = Paint()
      ..color = Colors.black
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(x - 8, size.height / 2),
      Offset(x - 2, size.height / 2 - 6),
      arrowPaint,
    );
    canvas.drawLine(
      Offset(x - 8, size.height / 2),
      Offset(x - 2, size.height / 2 + 6),
      arrowPaint,
    );

    canvas.drawLine(
      Offset(x + 8, size.height / 2),
      Offset(x + 2, size.height / 2 - 6),
      arrowPaint,
    );
    canvas.drawLine(
      Offset(x + 8, size.height / 2),
      Offset(x + 2, size.height / 2 + 6),
      arrowPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _WatermarkTextDialog extends StatefulWidget {
  final String initialText;

  const _WatermarkTextDialog({required this.initialText});

  @override
  State<_WatermarkTextDialog> createState() => _WatermarkTextDialogState();
}

class _WatermarkTextDialogState extends State<_WatermarkTextDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Watermark Metni'),
      content: TextField(
        controller: _controller,
        decoration: const InputDecoration(
          labelText: 'Metin',
          border: OutlineInputBorder(),
        ),
        maxLength: 30,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Tamam'),
        ),
      ],
    );
  }
}

class _CurvesDialog extends StatefulWidget {
  final List<double> initialPoints;

  const _CurvesDialog({required this.initialPoints});

  @override
  State<_CurvesDialog> createState() => _CurvesDialogState();
}

class _CurvesDialogState extends State<_CurvesDialog> {
  late List<double> _points;

  @override
  void initState() {
    super.initState();
    _points = List.from(widget.initialPoints);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Curves Ayarı'),
      content: SizedBox(
        width: 300,
        height: 350,
        child: Column(
          children: [
            Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                color: Colors.grey[200],
              ),
              child: CustomPaint(
                painter: _CurvesPainter(_points),
                child: GestureDetector(
                  onPanUpdate: (details) {
                    final box = context.findRenderObject() as RenderBox;
                    final localPos = box.globalToLocal(details.globalPosition);
                    final x = (localPos.dx / 280).clamp(0.0, 1.0);

                    int nearestIndex = 0;
                    double minDist = double.infinity;

                    for (int i = 0; i < _points.length; i++) {
                      final pointX = i / (_points.length - 1);
                      final dist = (pointX - x).abs();
                      if (dist < minDist) {
                        minDist = dist;
                        nearestIndex = i;
                      }
                    }

                    setState(() {
                      _points[nearestIndex] =
                          (1.0 - localPos.dy / 280).clamp(0.0, 1.0);
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                TextButton(
                  onPressed: () {
                    setState(() {
                      _points = [0, 0.25, 0.5, 0.75, 1.0];
                    });
                  },
                  child: const Text('Sıfırla'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, _points),
                  child: const Text('Uygula'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CurvesPainter extends CustomPainter {
  final List<double> points;

  _CurvesPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey[400]!
      ..strokeWidth = 0.5;

    for (int i = 0; i <= 4; i++) {
      final pos = size.width * i / 4;
      canvas.drawLine(Offset(pos, 0), Offset(pos, size.height), gridPaint);
      canvas.drawLine(Offset(0, pos), Offset(size.width, pos), gridPaint);
    }

    final diagonalPaint = Paint()
      ..color = Colors.grey[600]!
      ..strokeWidth = 1;

    canvas.drawLine(
      const Offset(0, 280),
      const Offset(280, 0),
      diagonalPaint,
    );

    final curvePaint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final path = Path();
    for (int i = 0; i < points.length; i++) {
      final x = size.width * i / (points.length - 1);
      final y = size.height * (1 - points[i]);

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, curvePaint);

    final pointPaint = Paint()
      ..color = Colors.red
      ..style = PaintingStyle.fill;

    for (int i = 0; i < points.length; i++) {
      final x = size.width * i / (points.length - 1);
      final y = size.height * (1 - points[i]);
      canvas.drawCircle(Offset(x, y), 5, pointPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _PresetNameDialog extends StatefulWidget {
  @override
  State<_PresetNameDialog> createState() => _PresetNameDialogState();
}

class _PresetNameDialogState extends State<_PresetNameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ön Ayar Adı'),
      content: TextField(
        controller: _controller,
        decoration: const InputDecoration(
          labelText: 'İsim',
          border: OutlineInputBorder(),
        ),
        autofocus: true,
        maxLength: 20,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}

