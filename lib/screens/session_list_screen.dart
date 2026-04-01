import 'package:flutter/material.dart';

import '../models/patient.dart';
import '../models/session.dart';
import '../services/database_service.dart';
import '../utils/formatters.dart';
import 'new_session_screen.dart';
import 'session_detail_screen.dart';

class SessionListScreen extends StatefulWidget {
  final Patient patient;

  const SessionListScreen({Key? key, required this.patient}) : super(key: key);

  @override
  State<SessionListScreen> createState() => _SessionListScreenState();
}

class _SessionListScreenState extends State<SessionListScreen> {
  final DatabaseService _dbService = DatabaseService();
  List<Session> _sessions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    setState(() => _isLoading = true);
    final sessions = await _dbService.getPatientSessions(widget.patient.id);
    setState(() {
      _sessions = sessions;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.patient.name} - Seanslar'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sort),
            onPressed: () {
              setState(() {
                _sessions = _sessions.reversed.toList();
              });
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _sessions.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.event_note, size: 80, color: Colors.grey),
                      SizedBox(height: 20),
                      Text(
                        'Henüz seans kaydı yok',
                        style: TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _sessions.length + 1,
                  padding: const EdgeInsets.all(16),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Text(
                          'Toplam ${_sessions.length} seans',
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),
                      );
                    }

                    final session = _sessions[index - 1];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 2,
                      child: ListTile(
                        leading: const Icon(
                          Icons.calendar_today,
                          color: Colors.blue,
                        ),
                        title: Text(
                          'Seans ${_sessions.length - (index - 1)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          Formatters.formatDateTime(session.date),
                        ),
                        trailing:
                            const Icon(Icons.arrow_forward_ios, size: 16),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => SessionDetailScreen(
                                session: session,
                                patient: widget.patient,
                              ),
                            ),
                          );
                          _loadSessions();
                        },
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => NewSessionScreen(patient: widget.patient),
            ),
          );
          _loadSessions();
        },
        icon: const Icon(Icons.add),
        label: const Text('Yeni Seans'),
      ),
    );
  }
}

