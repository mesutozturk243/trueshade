import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/calibration_data.dart';
import '../models/clinic_info.dart';
import '../models/inventory_item.dart';
import '../models/patient.dart';
import '../models/photo.dart';
import '../models/session.dart';
import '../models/supplier.dart';

class DatabaseService {
  static const String _patientsKey = 'patients';
  static const String _photosKey = 'photos';
  static const String _sessionsKey = 'sessions';
  static const String _settingsKey = 'settings';
  static const String _inventoryKey = 'inventory';
  static const String _suppliersKey = 'suppliers';
  static const String _calibrationKey = 'calibration';
  static const String _clinicInfoKey = 'clinic_info';

  Future<SharedPreferences> get _prefs async =>
      await SharedPreferences.getInstance();

  Future<void> initDatabase() async {
    // shared_preferences için init gerekmez
  }

  Future<void> insertPatient(Patient patient) async {
    final prefs = await _prefs;
    final patients = await getPatients();
    patients.add(patient);

    final patientsJson = patients.map((p) => p.toMap()).toList();
    await prefs.setString(_patientsKey, jsonEncode(patientsJson));
  }

  Future<List<Patient>> getPatients() async {
    final prefs = await _prefs;
    final patientsString = prefs.getString(_patientsKey);

    if (patientsString == null || patientsString.isEmpty) {
      return [];
    }

    final List<dynamic> decoded = jsonDecode(patientsString);
    return decoded.map((json) => Patient.fromMap(json)).toList();
  }

  Future<void> updatePatient(Patient patient) async {
    final prefs = await _prefs;
    final patients = await getPatients();

    final index = patients.indexWhere((p) => p.id == patient.id);
    if (index != -1) {
      patients[index] = patient;
      final patientsJson = patients.map((p) => p.toMap()).toList();
      await prefs.setString(_patientsKey, jsonEncode(patientsJson));
    }
  }

  Future<Patient?> getPatient(String id) async {
    final patients = await getPatients();
    try {
      return patients.firstWhere((p) => p.id == id);
    } catch (e) {
      return null;
    }
  }

  Future<void> deletePatient(String id) async {
    final prefs = await _prefs;
    final patients = await getPatients();
    patients.removeWhere((p) => p.id == id);

    final patientsJson = patients.map((p) => p.toMap()).toList();
    await prefs.setString(_patientsKey, jsonEncode(patientsJson));
  }

  Future<void> insertPhoto(Photo photo) async {
    final prefs = await _prefs;
    final photos = await _getPhotos();
    photos.add(photo);

    final photosJson = photos.map((p) => p.toMap()).toList();
    await prefs.setString(_photosKey, jsonEncode(photosJson));
  }

  Future<List<Photo>> getPatientPhotos(String patientId) async {
    final photos = await _getPhotos();
    return photos.where((p) => p.patientId == patientId).toList();
  }

  Future<List<Photo>> _getPhotos() async {
    final prefs = await _prefs;
    final photosString = prefs.getString(_photosKey);

    if (photosString == null || photosString.isEmpty) {
      return [];
    }

    final List<dynamic> decoded = jsonDecode(photosString);
    return decoded.map((json) => Photo.fromMap(json)).toList();
  }

  Future<void> deletePhoto(String id) async {
    final prefs = await _prefs;
    final photos = await _getPhotos();
    photos.removeWhere((p) => p.id == id);

    final photosJson = photos.map((p) => p.toMap()).toList();
    await prefs.setString(_photosKey, jsonEncode(photosJson));
  }

  Future<void> insertSession(Session session) async {
    final prefs = await _prefs;
    final sessions = await _getSessions();
    sessions.add(session);

    final sessionsJson = sessions.map((s) => s.toMap()).toList();
    await prefs.setString(_sessionsKey, jsonEncode(sessionsJson));
  }

  Future<List<Session>> getPatientSessions(String patientId) async {
    final sessions = await _getSessions();
    return sessions.where((s) => s.patientId == patientId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  Future<List<Session>> getAllSessions() async {
    return await _getSessions();
  }

  Future<Session?> getSession(String id) async {
    final sessions = await _getSessions();
    try {
      return sessions.firstWhere((s) => s.id == id);
    } catch (e) {
      return null;
    }
  }

  Future<void> updateSession(Session session) async {
    final prefs = await _prefs;
    final sessions = await _getSessions();

    final index = sessions.indexWhere((s) => s.id == session.id);
    if (index != -1) {
      sessions[index] = session;
      final sessionsJson = sessions.map((s) => s.toMap()).toList();
      await prefs.setString(_sessionsKey, jsonEncode(sessionsJson));
    }
  }

  Future<void> deleteSession(String id) async {
    final prefs = await _prefs;
    final sessions = await _getSessions();
    sessions.removeWhere((s) => s.id == id);

    final sessionsJson = sessions.map((s) => s.toMap()).toList();
    await prefs.setString(_sessionsKey, jsonEncode(sessionsJson));
  }

  Future<List<Session>> _getSessions() async {
    final prefs = await _prefs;
    final sessionsString = prefs.getString(_sessionsKey);

    if (sessionsString == null || sessionsString.isEmpty) {
      return [];
    }

    final List<dynamic> decoded = jsonDecode(sessionsString);
    return decoded.map((json) => Session.fromMap(json)).toList();
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await _prefs;
    await prefs.setString(_settingsKey, jsonEncode(settings.toMap()));
  }

  Future<AppSettings> getSettings() async {
    final prefs = await _prefs;
    final settingsString = prefs.getString(_settingsKey);

    if (settingsString == null || settingsString.isEmpty) {
      return AppSettings();
    }

    return AppSettings.fromMap(jsonDecode(settingsString));
  }

  Future<void> insertInventoryItem(InventoryItem item) async {
    final prefs = await _prefs;
    final items = await getInventoryItems();
    items.add(item);
    await prefs.setString(
      _inventoryKey,
      jsonEncode(items.map((i) => i.toMap()).toList()),
    );
  }

  Future<List<InventoryItem>> getInventoryItems() async {
    final prefs = await _prefs;
    final itemsString = prefs.getString(_inventoryKey);

    if (itemsString == null || itemsString.isEmpty) {
      return [];
    }

    final List<dynamic> itemsList = jsonDecode(itemsString);
    return itemsList.map((item) => InventoryItem.fromMap(item)).toList();
  }

  Future<void> updateInventoryItem(InventoryItem item) async {
    final prefs = await _prefs;
    final items = await getInventoryItems();
    final index = items.indexWhere((i) => i.id == item.id);

    if (index != -1) {
      items[index] = item;
      await prefs.setString(
        _inventoryKey,
        jsonEncode(items.map((i) => i.toMap()).toList()),
      );
    }
  }

  Future<void> deleteInventoryItem(String id) async {
    final prefs = await _prefs;
    final items = await getInventoryItems();
    items.removeWhere((i) => i.id == id);
    await prefs.setString(
      _inventoryKey,
      jsonEncode(items.map((i) => i.toMap()).toList()),
    );
  }

  Future<List<String>> getInventoryCompositeIds() async {
    final items = await getInventoryItems();
    return items.map((i) => i.compositeId).toSet().toList();
  }

  Future<void> insertSupplier(Supplier supplier) async {
    final prefs = await _prefs;
    final suppliers = await getSuppliers();
    suppliers.add(supplier);

    final suppliersJson = suppliers.map((s) => jsonEncode(s.toMap())).toList();
    await prefs.setStringList(_suppliersKey, suppliersJson);
  }

  Future<List<Supplier>> getSuppliers() async {
    final prefs = await _prefs;
    final suppliersJson = prefs.getStringList(_suppliersKey) ?? [];

    return suppliersJson.map((s) => Supplier.fromMap(jsonDecode(s))).toList();
  }

  Future<void> updateSupplier(Supplier supplier) async {
    final prefs = await _prefs;
    final suppliers = await getSuppliers();

    final index = suppliers.indexWhere((s) => s.id == supplier.id);
    if (index != -1) {
      suppliers[index] = supplier;
      final suppliersJson = suppliers.map((s) => jsonEncode(s.toMap())).toList();
      await prefs.setStringList(_suppliersKey, suppliersJson);
    }
  }

  Future<void> deleteSupplier(String supplierId) async {
    final prefs = await _prefs;
    final suppliers = await getSuppliers();

    suppliers.removeWhere((s) => s.id == supplierId);
    final suppliersJson = suppliers.map((s) => jsonEncode(s.toMap())).toList();
    await prefs.setStringList(_suppliersKey, suppliersJson);
  }

  Future<void> saveCalibration(CalibrationData calibration) async {
    final prefs = await _prefs;
    final calibrations = await getCalibrations();

    for (var i = 0; i < calibrations.length; i++) {
      calibrations[i] = CalibrationData(
        id: calibrations[i].id,
        grayCardL: calibrations[i].grayCardL,
        grayCardA: calibrations[i].grayCardA,
        grayCardB: calibrations[i].grayCardB,
        calibratedAt: calibrations[i].calibratedAt,
        isActive: false,
      );
    }

    calibrations.add(calibration);

    await prefs.setString(
      _calibrationKey,
      jsonEncode(calibrations.map((c) => c.toMap()).toList()),
    );
  }

  Future<List<CalibrationData>> getCalibrations() async {
    final prefs = await _prefs;
    final calibrationsString = prefs.getString(_calibrationKey);

    if (calibrationsString == null || calibrationsString.isEmpty) {
      return [];
    }

    final List<dynamic> calibrationsList = jsonDecode(calibrationsString);
    return calibrationsList
        .map((c) => CalibrationData.fromMap(c))
        .toList();
  }

  Future<CalibrationData?> getActiveCalibration() async {
    final calibrations = await getCalibrations();
    try {
      return calibrations.firstWhere((c) => c.isActive);
    } catch (e) {
      return null;
    }
  }

  Future<void> deleteCalibration(String id) async {
    final prefs = await _prefs;
    final calibrations = await getCalibrations();
    calibrations.removeWhere((c) => c.id == id);
    await prefs.setString(
      _calibrationKey,
      jsonEncode(calibrations.map((c) => c.toMap()).toList()),
    );
  }

  Future<void> saveClinicInfo(ClinicInfo info) async {
    final prefs = await _prefs;
    await prefs.setString(_clinicInfoKey, jsonEncode(info.toMap()));
  }

  Future<ClinicInfo?> getClinicInfo() async {
    final prefs = await _prefs;
    final infoString = prefs.getString(_clinicInfoKey);

    if (infoString == null || infoString.isEmpty) {
      return null;
    }

    return ClinicInfo.fromMap(jsonDecode(infoString));
  }
}

