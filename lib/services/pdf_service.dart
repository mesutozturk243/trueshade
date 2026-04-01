import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/clinic_info.dart';
import '../models/color_analysis.dart';
import '../models/measurement_point.dart';
import '../models/patient.dart';
import '../models/session.dart';
import '../services/composite_database.dart';

enum PdfLanguage { turkish, english }

enum PdfTemplate { standard, detailed, minimal }

class PdfService {
  static const Map<PdfLanguage, Map<String, String>> _translations = {
    PdfLanguage.turkish: {
      'title': 'Dental Renk Analiz Raporu',
      'patient_info': 'Hasta Bilgileri',
      'patient': 'Hasta',
      'date': 'Tarih',
      'age': 'Yaş',
      'analysis_results': 'Analiz Sonuçları',
      'vita_shade': 'Vita Shade',
      'analyzed_photo': 'Analiz Edilen Fotoğraf',
      'measurement_details': 'Ölçüm Detayları',
      'label': 'Etiket',
      'composite_recommendations': 'Kompozit Önerileri',
      'brand': 'Marka',
      'name': 'İsim',
      'shade': 'Shade',
      'footer': 'TrueShade - Dental Renk Analiz Sistemi',
      'created': 'Oluşturulma',
    },
    PdfLanguage.english: {
      'title': 'Dental Color Analysis Report',
      'patient_info': 'Patient Information',
      'patient': 'Patient',
      'date': 'Date',
      'age': 'Age',
      'analysis_results': 'Analysis Results',
      'vita_shade': 'Vita Shade',
      'analyzed_photo': 'Analyzed Photo',
      'measurement_details': 'Measurement Details',
      'label': 'Label',
      'composite_recommendations': 'Composite Recommendations',
      'brand': 'Brand',
      'name': 'Name',
      'shade': 'Shade',
      'footer': 'TrueShade - Dental Color Analysis System',
      'created': 'Created',
    },
  };

  static Future<Uint8List> generateAnalysisReport({
    required Patient patient,
    required Session session,
    required ColorAnalysis analysis,
    Uint8List? photoBytes,
    PdfLanguage language = PdfLanguage.turkish,
    PdfTemplate template = PdfTemplate.standard,
    ClinicInfo? clinicInfo,
  }) async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          switch (template) {
            case PdfTemplate.minimal:
              return [
                _buildHeader(language, clinicInfo),
                pw.SizedBox(height: 20),
                _buildPatientInfo(patient, session, language),
                pw.SizedBox(height: 20),
                _buildAnalysisResults(analysis, language),
                pw.Spacer(),
                _buildFooter(language),
              ];
            case PdfTemplate.detailed:
              return [
                _buildHeader(language, clinicInfo),
                pw.SizedBox(height: 20),
                _buildPatientInfo(patient, session, language),
                pw.SizedBox(height: 20),
                _buildAnalysisResults(analysis, language),
                pw.SizedBox(height: 20),
                _buildLabChart(analysis),
                pw.SizedBox(height: 20),
                if (photoBytes != null) _buildPhotoSection(photoBytes, language),
                if (photoBytes != null) pw.SizedBox(height: 20),
                _buildMeasurements(analysis, language),
                pw.SizedBox(height: 20),
                _buildComparisonChart(analysis),
                pw.SizedBox(height: 20),
                _buildRecommendations(analysis, language),
                pw.Spacer(),
                _buildFooter(language),
              ];
            case PdfTemplate.standard:
              return [
                _buildHeader(language, clinicInfo),
                pw.SizedBox(height: 20),
                _buildPatientInfo(patient, session, language),
                pw.SizedBox(height: 20),
                _buildAnalysisResults(analysis, language),
                pw.SizedBox(height: 20),
                _buildLabChart(analysis),
                pw.SizedBox(height: 20),
                if (photoBytes != null) _buildPhotoSection(photoBytes, language),
                if (photoBytes != null) pw.SizedBox(height: 20),
                _buildMeasurements(analysis, language),
                pw.SizedBox(height: 20),
                _buildRecommendations(analysis, language),
                pw.Spacer(),
                _buildFooter(language),
              ];
          }
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildHeader(PdfLanguage language, ClinicInfo? clinicInfo) {
    final t = _translations[language]!;
    return pw.Header(
      level: 0,
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                clinicInfo?.name ?? 'TrueShade',
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue700,
                ),
              ),
              pw.Text(
                t['title']!,
                style: const pw.TextStyle(
                  fontSize: 12,
                  color: PdfColors.grey700,
                ),
              ),
              if (clinicInfo?.address != null) ...[
                pw.SizedBox(height: 4),
                pw.Text(
                  clinicInfo!.address!,
                  style: const pw.TextStyle(
                      fontSize: 10, color: PdfColors.grey600),
                ),
              ],
              if (clinicInfo?.phone != null)
                pw.Text(
                  clinicInfo!.phone!,
                  style: const pw.TextStyle(
                      fontSize: 10, color: PdfColors.grey600),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPatientInfo(
      Patient patient, Session session, PdfLanguage language) {
    final t = _translations[language]!;
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.blue200),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            t['patient_info']!,
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('${t["patient"]}: ${patient.name}'),
              pw.Text(
                '${t["date"]}: ${session.date.day}/${session.date.month}/${session.date.year}',
              ),
            ],
          ),
          if (patient.age != null) pw.Text('${t["age"]}: ${patient.age}'),
        ],
      ),
    );
  }

  static pw.Widget _buildAnalysisResults(
      ColorAnalysis analysis, PdfLanguage language) {
    final t = _translations[language]!;
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.blue50,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            t['analysis_results']!,
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blue900,
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              _buildLabValue('L*', analysis.lStar, PdfColors.grey),
              _buildLabValue('a*', analysis.aStar, PdfColors.red),
              _buildLabValue('b*', analysis.bStar, PdfColors.yellow),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColors.green100,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                pw.Text('${t["vita_shade"]}: '),
                pw.Text(
                  analysis.shade,
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.green900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildLabValue(String label, double value, PdfColor color) {
    return pw.Column(
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(
            fontSize: 12,
            color: PdfColors.grey600,
          ),
        ),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: pw.BoxDecoration(
            color: color.shade(0.8),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
          ),
          child: pw.Text(
            value.toStringAsFixed(1),
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildPhotoSection(
      Uint8List photoBytes, PdfLanguage language) {
    final t = _translations[language]!;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          t['analyzed_photo']!,
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Center(
          child: pw.SizedBox(
            width: 300,
            height: 200,
            child: pw.Image(
              pw.MemoryImage(photoBytes),
              fit: pw.BoxFit.contain,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildMeasurements(
      ColorAnalysis analysis, PdfLanguage language) {
    if (analysis.measurements == null || analysis.measurements!.isEmpty) {
      return pw.SizedBox.shrink();
    }
    final t = _translations[language]!;

    final measurements =
        analysis.measurements!.map((m) => MeasurementPoint.fromMap(m)).toList();

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          t['measurement_details']!,
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Table.fromTextArray(
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          cellAlignment: pw.Alignment.centerLeft,
          data: <List<String>>[
            [t['label']!, 'L*', 'a*', 'b*'],
            ...measurements.map((m) => [
                  m.label,
                  m.lStar.toStringAsFixed(1),
                  m.aStar.toStringAsFixed(1),
                  m.bStar.toStringAsFixed(1),
                ]),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildRecommendations(
      ColorAnalysis analysis, PdfLanguage language) {
    final t = _translations[language]!;
    final recommendations = CompositeDatabase.findMatches(
      analysis.lStar,
      analysis.aStar,
      analysis.bStar,
      maxResults: 5,
    );

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          t['composite_recommendations']!,
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Table.fromTextArray(
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          cellAlignment: pw.Alignment.centerLeft,
          data: <List<String>>[
            [t['brand']!, t['name']!, t['shade']!, 'ΔE'],
            ...recommendations.map((m) {
              final deltaE =
                  m.deltaE(analysis.lStar, analysis.aStar, analysis.bStar);
              return [
                m.brand,
                m.name,
                m.shade,
                deltaE.toStringAsFixed(2),
              ];
            }),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildLabChart(ColorAnalysis analysis) {
    final maxValue = [analysis.lStar, analysis.aStar.abs(), analysis.bStar.abs()]
        .reduce((a, b) => a > b ? a : b);

    return pw.Container(
      height: 150,
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'LAB Değerleri Grafiği',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Expanded(
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                _buildBar('L*', analysis.lStar, maxValue, PdfColors.grey),
                _buildBar('a*', analysis.aStar.abs(), maxValue, PdfColors.red),
                _buildBar('b*', analysis.bStar.abs(), maxValue, PdfColors.yellow),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildBar(
      String label, double value, double maxValue, PdfColor color) {
    final heightPercent = (value / maxValue).clamp(0.0, 1.0);

    return pw.Column(
      mainAxisAlignment: pw.MainAxisAlignment.end,
      children: [
        pw.Text(
          value.toStringAsFixed(1),
          style: const pw.TextStyle(fontSize: 10),
        ),
        pw.SizedBox(height: 4),
        pw.Container(
          width: 40,
          height: 80 * heightPercent,
          color: color,
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildComparisonChart(ColorAnalysis analysis) {
    final measurements =
        analysis.measurements?.map((m) => MeasurementPoint.fromMap(m)).toList() ??
            [];

    if (measurements.length < 2) return pw.SizedBox.shrink();

    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Ölçümler Arası Karşılaştırma',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.SizedBox(
            height: 100,
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: measurements.take(5).map((m) {
                return pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Container(
                      width: 30,
                      height: (m.lStar / 100 * 80).clamp(5.0, 80.0),
                      color: PdfColors.blue200,
                    ),
                    pw.SizedBox(height: 4),
                    pw.SizedBox(
                      width: 30,
                      child: pw.Text(
                        m.label.length > 6
                            ? '${m.label.substring(0, 6)}...'
                            : m.label,
                        style: const pw.TextStyle(fontSize: 8),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFooter(PdfLanguage language) {
    final t = _translations[language]!;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Divider(),
        pw.SizedBox(height: 8),
        pw.Text(
          t['footer']!,
          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          textAlign: pw.TextAlign.center,
        ),
        pw.Text(
          '${t["created"]}: ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          textAlign: pw.TextAlign.center,
        ),
      ],
    );
  }
}
