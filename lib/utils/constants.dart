class AppConstants {
  static const String appName = 'TrueShade';
  static const String appVersion = '1.0.0';

  // LAB thresholds
  static const double excellentMatch = 2.0; // ΔE < 2
  static const double goodMatch = 5.0; // ΔE < 5

  // Measurement defaults
  static const double defaultToolSize = 50.0;
  static const double minToolSize = 20.0;
  static const double maxToolSize = 150.0;

  // Database keys
  static const String patientsKey = 'patients';
  static const String photosKey = 'photos';
  static const String sessionsKey = 'sessions';

  // Colors
  static const normalPhotoColor = 0xFF2196F3; // Blue
  static const polarizedPhotoColor = 0xFF9C27B0; // Purple
}

