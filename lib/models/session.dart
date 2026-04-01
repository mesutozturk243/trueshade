class Session {
  final String id;
  final String patientId;
  final DateTime date;
  final String? notes;
  final List<String> photoIds;
  final Map<String, dynamic>? analysis;

  Session({
    required this.id,
    required this.patientId,
    required this.date,
    this.notes,
    required this.photoIds,
    this.analysis,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'patientId': patientId,
      'date': date.toIso8601String(),
      'notes': notes,
      'photoIds': photoIds,
      'analysis': analysis,
    };
  }

  factory Session.fromMap(Map<String, dynamic> map) {
    return Session(
      id: map['id'],
      patientId: map['patientId'],
      date: DateTime.parse(map['date']),
      notes: map['notes'],
      photoIds: List<String>.from(map['photoIds']),
      analysis: map['analysis'],
    );
  }

  Session copyWith({
    String? id,
    String? patientId,
    DateTime? date,
    String? notes,
    List<String>? photoIds,
    Map<String, dynamic>? analysis,
  }) {
    return Session(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      date: date ?? this.date,
      notes: notes ?? this.notes,
      photoIds: photoIds ?? this.photoIds,
      analysis: analysis ?? this.analysis,
    );
  }
}

