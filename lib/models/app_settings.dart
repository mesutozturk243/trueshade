class AppSettings {
  final String language;
  final bool darkMode;
  final bool notifications;
  final String dateFormat;

  AppSettings({
    this.language = 'tr',
    this.darkMode = false,
    this.notifications = true,
    this.dateFormat = 'dd/MM/yyyy',
  });

  Map<String, dynamic> toMap() {
    return {
      'language': language,
      'darkMode': darkMode,
      'notifications': notifications,
      'dateFormat': dateFormat,
    };
  }

  factory AppSettings.fromMap(Map<String, dynamic> map) {
    return AppSettings(
      language: map['language'] ?? 'tr',
      darkMode: map['darkMode'] ?? false,
      notifications: map['notifications'] ?? true,
      dateFormat: map['dateFormat'] ?? 'dd/MM/yyyy',
    );
  }
}

