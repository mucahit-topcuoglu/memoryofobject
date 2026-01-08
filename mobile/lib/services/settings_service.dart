import 'package:shared_preferences/shared_preferences.dart';

/// Uygulama ayarlarını yöneten singleton servis
class SettingsService {
  static final SettingsService _instance = SettingsService._internal();
  factory SettingsService() => _instance;
  SettingsService._internal();

  SharedPreferences? _prefs;
  
  // Varsayılan değerler
  static const double defaultRecognitionThreshold = 0.7;
  static const bool defaultAutoSaveLocation = true;
  static const bool defaultAutoDetectOnCamera = true;
  static const bool defaultHighQualityImages = false;
  static const bool defaultNotificationsEnabled = true;
  static const String defaultLanguage = 'Türkçe';

  /// SharedPreferences'ı başlat
  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  /// Ayarları yükle (init çağrılmamışsa çağırır)
  Future<SharedPreferences> _getPrefs() async {
    if (_prefs == null) {
      await init();
    }
    return _prefs!;
  }

  // ==================== GETTERS ====================

  /// Tanıma hassasiyeti (0.5 - 0.95 arası)
  Future<double> getRecognitionThreshold() async {
    final prefs = await _getPrefs();
    return prefs.getDouble('recognition_threshold') ?? defaultRecognitionThreshold;
  }

  /// Senkron tanıma hassasiyeti (init çağrıldıktan sonra kullanılabilir)
  double get recognitionThreshold {
    return _prefs?.getDouble('recognition_threshold') ?? defaultRecognitionThreshold;
  }

  /// Otomatik konum kaydetme
  Future<bool> getAutoSaveLocation() async {
    final prefs = await _getPrefs();
    return prefs.getBool('auto_save_location') ?? defaultAutoSaveLocation;
  }

  /// Senkron otomatik konum
  bool get autoSaveLocation {
    return _prefs?.getBool('auto_save_location') ?? defaultAutoSaveLocation;
  }

  /// Kamerada otomatik algılama
  Future<bool> getAutoDetectOnCamera() async {
    final prefs = await _getPrefs();
    return prefs.getBool('auto_detect_camera') ?? defaultAutoDetectOnCamera;
  }

  /// Senkron kamerada otomatik algılama
  bool get autoDetectOnCamera {
    return _prefs?.getBool('auto_detect_camera') ?? defaultAutoDetectOnCamera;
  }

  /// Yüksek kaliteli görsel
  Future<bool> getHighQualityImages() async {
    final prefs = await _getPrefs();
    return prefs.getBool('high_quality_images') ?? defaultHighQualityImages;
  }

  /// Senkron yüksek kaliteli görsel
  bool get highQualityImages {
    return _prefs?.getBool('high_quality_images') ?? defaultHighQualityImages;
  }

  /// Bildirimler aktif mi
  Future<bool> getNotificationsEnabled() async {
    final prefs = await _getPrefs();
    return prefs.getBool('notifications_enabled') ?? defaultNotificationsEnabled;
  }

  /// Dil seçimi
  Future<String> getLanguage() async {
    final prefs = await _getPrefs();
    return prefs.getString('language') ?? defaultLanguage;
  }

  // ==================== SETTERS ====================

  /// Tanıma hassasiyetini kaydet
  Future<void> setRecognitionThreshold(double value) async {
    final prefs = await _getPrefs();
    await prefs.setDouble('recognition_threshold', value);
  }

  /// Otomatik konum kaydetmeyi ayarla
  Future<void> setAutoSaveLocation(bool value) async {
    final prefs = await _getPrefs();
    await prefs.setBool('auto_save_location', value);
  }

  /// Kamerada otomatik algılamayı ayarla
  Future<void> setAutoDetectOnCamera(bool value) async {
    final prefs = await _getPrefs();
    await prefs.setBool('auto_detect_camera', value);
  }

  /// Yüksek kaliteli görseli ayarla
  Future<void> setHighQualityImages(bool value) async {
    final prefs = await _getPrefs();
    await prefs.setBool('high_quality_images', value);
  }

  /// Bildirimleri ayarla
  Future<void> setNotificationsEnabled(bool value) async {
    final prefs = await _getPrefs();
    await prefs.setBool('notifications_enabled', value);
  }

  /// Dil seçimini kaydet
  Future<void> setLanguage(String value) async {
    final prefs = await _getPrefs();
    await prefs.setString('language', value);
  }

  // ==================== UTILITY ====================

  /// Tüm ayarları varsayılana sıfırla
  Future<void> resetToDefaults() async {
    final prefs = await _getPrefs();
    await prefs.setDouble('recognition_threshold', defaultRecognitionThreshold);
    await prefs.setBool('auto_save_location', defaultAutoSaveLocation);
    await prefs.setBool('auto_detect_camera', defaultAutoDetectOnCamera);
    await prefs.setBool('high_quality_images', defaultHighQualityImages);
    await prefs.setBool('notifications_enabled', defaultNotificationsEnabled);
    await prefs.setString('language', defaultLanguage);
  }
}
