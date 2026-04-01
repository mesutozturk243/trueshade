enum PhotoType { normal, polarized }

class Photo {
  final String id;
  final String patientId;
  final String filePath;
  final PhotoType type;
  final DateTime takenAt;

  Photo({
    required this.id,
    required this.patientId,
    required this.filePath,
    required this.type,
    required this.takenAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'patientId': patientId,
      'filePath': filePath,
      'type': type.toString(),
      'takenAt': takenAt.toIso8601String(),
    };
  }

  factory Photo.fromMap(Map<String, dynamic> map) {
    return Photo(
      id: map['id'],
      patientId: map['patientId'],
      filePath: map['filePath'],
      type: map['type'] == 'PhotoType.normal'
          ? PhotoType.normal
          : PhotoType.polarized,
      takenAt: DateTime.parse(map['takenAt']),
    );
  }
}

