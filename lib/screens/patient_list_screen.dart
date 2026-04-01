import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import 'add_patient_screen.dart';
import '../models/patient.dart';
import 'patient_detail_screen.dart';
import '../services/database_service.dart';
import '../utils/formatters.dart';

class PatientListScreen extends StatefulWidget {
  const PatientListScreen({Key? key}) : super(key: key);

  @override
  State<PatientListScreen> createState() => _PatientListScreenState();
}

class _PatientListScreenState extends State<PatientListScreen> {
  final DatabaseService _dbService = DatabaseService();
  List<Patient> patients = [];
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  Future<void> _loadPatients() async {
    final loadedPatients = await _dbService.getPatients();
    setState(() {
      patients = loadedPatients;
    });
  }

  Future<void> _addPatient(Map<String, dynamic> patientData) async {
    final patient = Patient(
      id: const Uuid().v4(),
      name: patientData['name'],
      age: patientData['age'],
      phone: patientData['phone'],
      email: patientData['email'],
      notes: patientData['notes'],
      createdAt: DateTime.now(),
    );
    await _dbService.insertPatient(patient);
    await _loadPatients();
  }

  @override
  Widget build(BuildContext context) {
    final filteredPatients = patients.where((p) {
      return p.name.toLowerCase().contains(_searchQuery);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hastalar'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Hasta ara...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.toLowerCase();
                });
              },
            ),
          ),
        ),
      ),
      body: filteredPatients.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.person_off, size: 80, color: Colors.grey),
                  SizedBox(height: 20),
                  Text(
                    'Henüz hasta kaydı yok',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                ],
              ),
            )
          : ListView.builder(
              itemCount: filteredPatients.length,
              itemBuilder: (context, index) {
                final patient = filteredPatients[index];
                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: ListTile(
                    leading: const Icon(Icons.person),
                    title: Text(patient.name),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kayıt: ${Formatters.formatDate(patient.createdAt)}',
                        ),
                        if (patient.phone != null)
                          const SizedBox(height: 4),
                        if (patient.phone != null)
                          Text(
                            'Tel: ${patient.phone}',
                            style: const TextStyle(fontSize: 12),
                          ),
                      ],
                    ),
                    isThreeLine: patient.phone != null,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => PatientDetailScreen(
                            patient: patient,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final patientData = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddPatientScreen()),
          );
          if (patientData != null && patientData is Map<String, dynamic>) {
            await _addPatient(patientData);
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

