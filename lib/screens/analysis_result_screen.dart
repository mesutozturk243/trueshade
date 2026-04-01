import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../models/color_analysis.dart';
import '../models/composite_material.dart';
import '../models/measurement_point.dart';
import '../models/patient.dart';
import '../models/session.dart';
import '../services/composite_database.dart';
import '../services/database_service.dart';
import '../services/image_analysis_service.dart';
import '../services/pdf_service.dart';
import '../utils/color_matcher.dart';
import 'inventory_screen.dart';

class AnalysisResultScreen extends StatefulWidget {
  final ColorAnalysis analysis;
  final Session session;
  final Patient patient;

  const AnalysisResultScreen({
    Key? key,
    required this.analysis,
    required this.session,
    required this.patient,
  }) : super(key: key);

  @override
  State<AnalysisResultScreen> createState() => _AnalysisResultScreenState();
}

class _AnalysisResultScreenState extends State<AnalysisResultScreen> {
  ColorAnalysis get analysis => widget.analysis;
  Session get session => widget.session;

  @override
  Widget build(BuildContext context) {
    final buttonMeasurements = analysis.measurements
            ?.where((m) {
              final label = m['label'] as String?;
              return label != null && label.startsWith('Button');
            })
            .map((m) => MeasurementPoint.fromMap(m))
            .toList() ??
        [];

    final toothMeasurements = analysis.measurements
            ?.where((m) {
              final label = m['label'] as String?;
              return label != null && !label.startsWith('Button');
            })
            .map((m) => MeasurementPoint.fromMap(m))
            .toList() ??
        [];

    double toothAvgL = 0;
    double toothAvgA = 0;
    double toothAvgB = 0;

    if (toothMeasurements.isNotEmpty) {
      toothAvgL = toothMeasurements.map((m) => m.lStar).reduce((a, b) => a + b) /
          toothMeasurements.length;
      toothAvgA = toothMeasurements.map((m) => m.aStar).reduce((a, b) => a + b) /
          toothMeasurements.length;
      toothAvgB = toothMeasurements.map((m) => m.bStar).reduce((a, b) => a + b) /
          toothMeasurements.length;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analiz Sonuçları'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _generatePdf,
            tooltip: 'PDF Rapor',
          ),
          IconButton(
            icon: const Icon(Icons.preview),
            onPressed: _previewPdf,
            tooltip: 'PDF Önizle',
          ),
        ],
      ),
      body: FutureBuilder<List<String>>(
        future: DatabaseService().getInventoryCompositeIds(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final inventoryIds = snapshot.data!;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (buttonMeasurements.isNotEmpty)
                  _buildButtonsSection(buttonMeasurements),
                if (buttonMeasurements.isNotEmpty) const SizedBox(height: 16),
                if (toothMeasurements.isNotEmpty)
                  _buildToothSection(
                      toothMeasurements, toothAvgL, toothAvgA, toothAvgB),
                if (toothMeasurements.isNotEmpty &&
                    buttonMeasurements.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _buildComparisonSection(buttonMeasurements, toothMeasurements),
                ],
                const SizedBox(height: 24),
                if (toothMeasurements.isNotEmpty)
                  _buildRecommendationsSection(
                    toothAvgL,
                    toothAvgA,
                    toothAvgB,
                    inventoryIds,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildButtonsSection(List<MeasurementPoint> buttonMeasurements) {
    return Card(
      color: Colors.orange[50],
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.palette, color: Colors.orange[700]),
                const SizedBox(width: 8),
                Text(
                  'Algılanan Buttonlar',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange[900],
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.orange,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${buttonMeasurements.length} button',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            ...buttonMeasurements.map((m) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange[200]!),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            color: Colors.orange,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              m.label.split(' ')[1], // Button numarası
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.label,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                m.labString,
                                style: TextStyle(
                                    fontSize: 12, color: Colors.grey[600]),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildToothSection(
    List<MeasurementPoint> toothMeasurements,
    double avgL,
    double avgA,
    double avgB,
  ) {
    final shade = ImageAnalysisService.determineShade(avgL, avgA, avgB);

    return Card(
      color: Colors.blue[50],
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.colorize, color: Colors.blue[700]),
                const SizedBox(width: 8),
                Text(
                  'Diş Ölçümleri',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue[900],
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${toothMeasurements.length} ölçüm',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            ...toothMeasurements.map((m) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue[200]!),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.circle, color: Colors.blue, size: 12),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.label,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                m.labString,
                                style: TextStyle(
                                    fontSize: 12, color: Colors.grey[600]),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
            const Divider(height: 24),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ortalama Diş Rengi',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue[900],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('L*: ${avgL.toStringAsFixed(1)}'),
                      Text('a*: ${avgA.toStringAsFixed(1)}'),
                      Text('b*: ${avgB.toStringAsFixed(1)}'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('Vita Shade: ', style: TextStyle(fontSize: 12)),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.green,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          shade,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComparisonSection(
    List<MeasurementPoint> buttonMeasurements,
    List<MeasurementPoint> toothMeasurements,
  ) {
    // Her diş ölçümü için en yakın button'u bul
    final comparisons = <Map<String, dynamic>>[];

    for (final tooth in toothMeasurements) {
      double minDelta = double.infinity;
      MeasurementPoint? closestButton;

      for (final button in buttonMeasurements) {
        final delta = tooth.deltaE(button.lStar, button.aStar, button.bStar);
        if (delta < minDelta) {
          minDelta = delta;
          closestButton = button;
        }
      }

      if (closestButton != null) {
        comparisons.add({
          'tooth': tooth,
          'button': closestButton,
          'deltaE': minDelta,
        });
      }
    }

    return Card(
      color: Colors.purple[50],
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.compare_arrows, color: Colors.purple[700]),
                const SizedBox(width: 8),
                Text(
                  'Karşılaştırma Analizi',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.purple[900],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Diş ölçümleri ile buttonların karşılaştırılması',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            const Divider(height: 24),
            ...comparisons.map((comp) {
              final tooth = comp['tooth'] as MeasurementPoint;
              final button = comp['button'] as MeasurementPoint;
              final deltaE = comp['deltaE'] as double;
              final quality = ColorMatcher.getMatchQuality(deltaE);
              final color = ColorMatcher.getMatchQualityColor(deltaE);

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: color.withOpacity(0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              tooth.label,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.blue[900],
                              ),
                            ),
                          ),
                          const Icon(Icons.arrow_forward,
                              size: 16, color: Colors.grey),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              button.label,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.orange[900],
                              ),
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'ΔE: ${deltaE.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: color,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: color),
                            ),
                            child: Text(
                              quality,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: color,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildRecommendationsSection(
    double targetL,
    double targetA,
    double targetB,
    List<String> inventoryCompositeIds,
  ) {
    final allRecommendations = CompositeDatabase.findMatches(
      targetL,
      targetA,
      targetB,
      maxResults: 20,
    );

    final availableRecommendations = allRecommendations
        .where((m) => inventoryCompositeIds.contains(m.id))
        .toList();

    final otherRecommendations = allRecommendations
        .where((m) => !inventoryCompositeIds.contains(m.id))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Kompozit Önerileri',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Diş ölçümlerine göre en uygun kompozitler',
          style: TextStyle(color: Colors.grey[600], fontSize: 14),
        ),
        const SizedBox(height: 16),
        if (availableRecommendations.isNotEmpty)
          _buildAvailableComposites(
              availableRecommendations, targetL, targetA, targetB)
        else
          _buildNoInventoryWarning(),
        const SizedBox(height: 24),
        if (otherRecommendations.isNotEmpty)
          _buildOtherComposites(otherRecommendations, targetL, targetA, targetB),
      ],
    );
  }

  Widget _buildNoInventoryWarning() {
    return Card(
      color: Colors.orange[50],
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(Icons.warning_amber, size: 48, color: Colors.orange[700]),
            const SizedBox(height: 12),
            Text(
              'Envanter Boş',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Colors.orange[900],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Kliniğinizdeki kompozitleri envantere ekleyerek kişisel öneriler alın.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[700]),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const InventoryScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.add),
              label: const Text('Envanter Ekle'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvailableComposites(
    List<CompositeMaterial> materials,
    double targetL,
    double targetA,
    double targetB,
  ) {
    return Card(
      elevation: 4,
      color: Colors.green[50],
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_circle,
                      color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kliniğimde Mevcut',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.green[900],
                        ),
                      ),
                      Text(
                        'En yakın ${materials.length} kompozit',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            ...materials.map((material) => _buildCompositeCard(
                  material,
                  targetL,
                  targetA,
                  targetB,
                  isAvailable: true,
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildOtherComposites(
    List<CompositeMaterial> materials,
    double targetL,
    double targetA,
    double targetB,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline, color: Colors.blue[700]),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Diğer Uygun Kompozitler',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Bilgi amaçlıdır - Tedarikçinizle görüşebilirsiniz',
                        style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            ...materials.map((material) => _buildCompositeCard(
                  material,
                  targetL,
                  targetA,
                  targetB,
                  isAvailable: false,
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildCompositeCard(
    CompositeMaterial material,
    double targetL,
    double targetA,
    double targetB, {
    required bool isAvailable,
  }) {
    final deltaE = material.deltaE(targetL, targetA, targetB);
    final quality = ColorMatcher.getMatchQuality(deltaE);
    final color = ColorMatcher.getMatchQualityColor(deltaE);
    final matchPercent = ((10 - deltaE) / 10 * 100).clamp(0, 100).toInt();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isAvailable ? Colors.green[200]! : Colors.grey[300]!,
          width: isAvailable ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
            ),
            child: Center(
              child: Text(
                '$matchPercent%',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: color,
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
                    Expanded(
                      child: Text(
                        '${material.brand} ${material.name}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    if (isAvailable)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'MEVCUT',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      'Shade: ${material.shade}',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey[700]),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'ΔE: ${deltaE.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    quality,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: color,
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

  Future<void> _generatePdf() async {
    final options = await _selectPdfOptions();
    if (options == null || !mounted) return;

    final language = options['language'] as PdfLanguage;
    final template = options['template'] as PdfTemplate;
    final clinicInfo = await DatabaseService().getClinicInfo();
    if (!mounted) return;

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

      final photoBytes = await _loadNormalPhotoBytes();

      final pdfBytes = await PdfService.generateAnalysisReport(
        patient: widget.patient,
        session: session,
        analysis: analysis,
        photoBytes: photoBytes,
        language: language,
        template: template,
        clinicInfo: clinicInfo,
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

  Future<Map<String, dynamic>?> _selectPdfOptions() async {
    PdfLanguage? selectedLanguage = PdfLanguage.turkish;
    PdfTemplate? selectedTemplate = PdfTemplate.standard;

    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('PDF Ayarları'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Dil:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('TR Türkçe'),
                    selected: selectedLanguage == PdfLanguage.turkish,
                    onSelected: (selected) {
                      setState(() {
                        selectedLanguage = PdfLanguage.turkish;
                      });
                    },
                  ),
                  ChoiceChip(
                    label: const Text('EN English'),
                    selected: selectedLanguage == PdfLanguage.english,
                    onSelected: (selected) {
                      setState(() {
                        selectedLanguage = PdfLanguage.english;
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Şablon:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Minimal'),
                    selected: selectedTemplate == PdfTemplate.minimal,
                    onSelected: (selected) {
                      setState(() {
                        selectedTemplate = PdfTemplate.minimal;
                      });
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Standart'),
                    selected: selectedTemplate == PdfTemplate.standard,
                    onSelected: (selected) {
                      setState(() {
                        selectedTemplate = PdfTemplate.standard;
                      });
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Detaylı'),
                    selected: selectedTemplate == PdfTemplate.detailed,
                    onSelected: (selected) {
                      setState(() {
                        selectedTemplate = PdfTemplate.detailed;
                      });
                    },
                  ),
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
              onPressed: () => Navigator.pop(context, {
                'language': selectedLanguage,
                'template': selectedTemplate,
              }),
              child: const Text('Oluştur'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _previewPdf() async {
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
                Text('PDF hazırlanıyor...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final photoBytes = await _loadNormalPhotoBytes();
      final clinicInfo = await DatabaseService().getClinicInfo();

      final pdfBytes = await PdfService.generateAnalysisReport(
        patient: widget.patient,
        session: session,
        analysis: analysis,
        photoBytes: photoBytes,
        clinicInfo: clinicInfo,
      );

      if (mounted) {
        Navigator.pop(context);

        await Printing.layoutPdf(
          onLayout: (format) => pdfBytes,
          name: 'analiz_${widget.patient.name}',
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF önizleme hatası: $e')),
        );
      }
    }
  }

  Future<Uint8List?> _loadNormalPhotoBytes() async {
    try {
      final allPhotos = await DatabaseService().getPatientPhotos(widget.patient.id);
      final sessionPhotos =
          allPhotos.where((p) => session.photoIds.contains(p.id)).toList();
      dynamic normalPhoto;
      for (final photo in sessionPhotos) {
        if (photo.type.name == 'normal') {
          normalPhoto = photo;
          break;
        }
      }

      if (normalPhoto == null) {
        return null;
      }

      if (kIsWeb) {
        if (normalPhoto.filePath.startsWith('data:')) {
          final base64String = normalPhoto.filePath.split(',')[1];
          return base64Decode(base64String);
        }
        return null;
      }

      final file = File(normalPhoto.filePath);
      return await file.readAsBytes();
    } catch (e) {
      debugPrint('Fotoğraf yüklenemedi: $e');
      return null;
    }
  }
}
