import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/color_analysis.dart';
import '../models/patient.dart';
import '../models/session.dart';
import '../services/database_service.dart';
import '../services/pdf_service.dart';
import '../utils/formatters.dart';
import '../utils/snackbar_utils.dart';
import '../widgets/confirmation_dialog.dart';
import 'edit_patient_screen.dart';
import 'new_session_screen.dart';
import 'session_list_screen.dart';

class PatientDetailScreen extends StatefulWidget {
  final Patient patient;

  const PatientDetailScreen({Key? key, required this.patient}) : super(key: key);

  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen> {
  late Patient _currentPatient;

  @override
  void initState() {
    super.initState();
    _currentPatient = widget.patient;
  }

  Future<void> _updatePatient(Patient updatedPatient) async {
    await DatabaseService().updatePatient(updatedPatient);
    setState(() {
      _currentPatient = updatedPatient;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_currentPatient.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Düzenle',
            onPressed: () async {
              final updatedPatient = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => EditPatientScreen(
                    patient: _currentPatient,
                  ),
                ),
              );

              if (updatedPatient != null) {
                await _updatePatient(updatedPatient);
                if (context.mounted) {
                  SnackbarUtils.showSuccess(context, 'Hasta güncellendi');
                }
              }
            },
          ),
          PopupMenuButton(
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Hastayı Sil'),
                  ],
                ),
              ),
            ],
            onSelected: (value) async {
              if (value == 'delete') {
                final confirm = await ConfirmationDialog.show(
                  context,
                  title: 'Hastayı Sil',
                  message:
                      'Bu hastayı ve tüm seanslarını silmek istediğinizden emin misiniz?',
                  confirmText: 'Sil',
                );

                if (confirm) {
                  await DatabaseService().deletePatient(_currentPatient.id);
                  if (context.mounted) {
                    Navigator.pop(context);
                    SnackbarUtils.showSuccess(context, 'Hasta silindi');
                  }
                }
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPatientInfo(),
            if (_currentPatient.notes != null) ...[
              const SizedBox(height: 24),
              Card(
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
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(_currentPatient.notes!),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            _buildPhotoSection(),
            const SizedBox(height: 24),
            _buildSessionsList(),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: 'Yeni seans',
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => NewSessionScreen(patient: _currentPatient),
            ),
          );
        },
        icon: const Icon(Icons.add_a_photo),
        label: const Text('Yeni Seans'),
      ),
    );
  }

  Widget _buildPatientInfo() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person, size: 48, color: Colors.blue),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _currentPatient.name,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Kayıt Tarihi: ${Formatters.formatDate(_currentPatient.createdAt)}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                      if (_currentPatient.age != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.cake,
                                size: 16,
                                color: Colors.grey,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Yaş: ${_currentPatient.age}',
                                style: const TextStyle(color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      if (_currentPatient.phone != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.phone,
                                size: 16,
                                color: Colors.grey,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _currentPatient.phone!,
                                style: const TextStyle(color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      if (_currentPatient.email != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.email,
                                size: 16,
                                color: Colors.grey,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _currentPatient.email!,
                                style: const TextStyle(color: Colors.grey),
                              ),
                            ],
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

  Widget _buildPhotoSection() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Son Fotoğraflar',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SessionListScreen(
                      patient: _currentPatient,
                    ),
                  ),
                );
              },
              child: const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 16.0),
                  child: Column(
                    children: [
                      Icon(Icons.photo_library, size: 64, color: Colors.grey),
                      SizedBox(height: 8),
                      Text(
                        'Fotoğrafları görmek için seanslara gidin',
                        style: TextStyle(color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionsList() {
    return FutureBuilder(
      future: DatabaseService().getPatientSessions(_currentPatient.id),
      builder: (context, snapshot) {
        final sessions = snapshot.data ?? [];

        return Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Seanslar',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => SessionListScreen(
                              patient: _currentPatient,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.arrow_forward, size: 18),
                      label: const Text('Tümünü Gör'),
                    ),
                  ],
                ),
                const Divider(),
                if (sessions.length >= 2)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ElevatedButton.icon(
                      onPressed: () => _generateBatchPdf(sessions.cast<Session>()),
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text('Toplu PDF Oluştur'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurple,
                        minimumSize: const Size(double.infinity, 40),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => SessionListScreen(
                          patient: _currentPatient,
                        ),
                      ),
                    );
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16.0),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.event_note, size: 64, color: Colors.grey),
                          SizedBox(height: 8),
                          Text(
                            'Seansları görüntüle',
                            style: TextStyle(color: Colors.grey, fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _generateBatchPdf(List<Session> sessions) async {
    final selectedSessions = await showDialog<List<Session>>(
      context: context,
      builder: (context) => _SessionSelectionDialog(sessions: sessions),
    );

    if (selectedSessions == null || selectedSessions.isEmpty) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text('${selectedSessions.length} PDF oluşturuluyor...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final pdfList = <Uint8List>[];

      for (final session in selectedSessions) {
        if (session.analysis != null) {
          final analysis = ColorAnalysis.fromMap(session.analysis!);

          final pdfBytes = await PdfService.generateAnalysisReport(
            patient: widget.patient,
            session: session,
            analysis: analysis,
          );

          pdfList.add(pdfBytes);
        }
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${pdfList.length} PDF oluşturuldu'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Toplu PDF hatası: $e')),
        );
      }
    }
  }
}

class _SessionSelectionDialog extends StatefulWidget {
  final List<Session> sessions;

  const _SessionSelectionDialog({required this.sessions});

  @override
  State<_SessionSelectionDialog> createState() => _SessionSelectionDialogState();
}

class _SessionSelectionDialogState extends State<_SessionSelectionDialog> {
  final Set<String> _selectedIds = {};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Seans Seç'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: widget.sessions.length,
          itemBuilder: (context, index) {
            final session = widget.sessions[index];
            final isSelected = _selectedIds.contains(session.id);

            return CheckboxListTile(
              title: Text('${session.date.day}/${session.date.month}/${session.date.year}'),
              subtitle: session.analysis != null
                  ? const Text('Analiz mevcut')
                  : const Text('Analiz yok', style: TextStyle(color: Colors.grey)),
              value: isSelected,
              onChanged: session.analysis != null
                  ? (value) {
                      setState(() {
                        if (value == true) {
                          _selectedIds.add(session.id);
                        } else {
                          _selectedIds.remove(session.id);
                        }
                      });
                    }
                  : null,
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          onPressed: _selectedIds.isEmpty
              ? null
              : () {
                  final selected = widget.sessions
                      .where((s) => _selectedIds.contains(s.id))
                      .toList();
                  Navigator.pop(context, selected);
                },
          child: Text('${_selectedIds.length} Seans Seç'),
        ),
      ],
    );
  }
}

