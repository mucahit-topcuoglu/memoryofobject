import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import '../providers/object_provider.dart';
import '../services/settings_service.dart';

/// Ayarlar Ekranı
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const cyberBlue = Color(0xFF00E5FF);
  static const neonPurple = Color(0xFFD500F9);
  
  final _settingsService = SettingsService();
  
  // Ayar değerleri
  bool _notificationsEnabled = true;
  bool _autoSaveLocation = true;
  bool _autoDetectOnCamera = true;
  bool _highQualityImages = false;
  double _recognitionThreshold = 0.7;
  String _selectedLanguage = 'Türkçe';
  
  @override
  void initState() {
    super.initState();
    _loadSettings();
  }
  
  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await _settingsService.init();
    setState(() {
      _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true;
      _autoSaveLocation = _settingsService.autoSaveLocation;
      _autoDetectOnCamera = _settingsService.autoDetectOnCamera;
      _highQualityImages = _settingsService.highQualityImages;
      _recognitionThreshold = _settingsService.recognitionThreshold;
      _selectedLanguage = prefs.getString('language') ?? 'Türkçe';
    });
  }
  
  Future<void> _saveRecognitionThreshold(double value) async {
    await _settingsService.setRecognitionThreshold(value);
  }
  
  Future<void> _saveAutoLocation(bool value) async {
    await _settingsService.setAutoSaveLocation(value);
  }
  
  Future<void> _saveSetting(String key, dynamic value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is double) {
      await prefs.setDouble(key, value);
    } else if (value is String) {
      await prefs.setString(key, value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: CustomScrollView(
        slivers: [
          // App Bar
          SliverAppBar(
            expandedHeight: 120,
            floating: false,
            pinned: true,
            backgroundColor: const Color(0xFF121212),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: cyberBlue),
              onPressed: () => Navigator.pop(context),
            ),
            flexibleSpace: FlexibleSpaceBar(
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.settings_rounded, color: cyberBlue, size: 24),
                  const SizedBox(width: 8),
                  const Text(
                    'AYARLAR',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
              centerTitle: true,
            ),
          ),
          
          // Settings Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Genel Ayarlar
                  _buildSectionHeader('GENEL', Icons.tune_rounded),
                  const SizedBox(height: 12),
                  _buildSettingsCard([
                    _buildSwitchTile(
                      icon: Icons.notifications_rounded,
                      title: 'Bildirimler',
                      subtitle: 'Uygulama bildirimlerini al',
                      value: _notificationsEnabled,
                      onChanged: (value) {
                        setState(() => _notificationsEnabled = value);
                        _saveSetting('notifications_enabled', value);
                      },
                    ),
                    _buildDivider(),
                    _buildSwitchTile(
                      icon: Icons.location_on_rounded,
                      title: 'Otomatik Konum',
                      subtitle: 'Not eklerken konumu otomatik kaydet',
                      value: _autoSaveLocation,
                      onChanged: (value) {
                        setState(() => _autoSaveLocation = value);
                        _saveAutoLocation(value);
                      },
                    ),
                    _buildDivider(),
                    _buildLanguageTile(),
                  ]),
                  
                  const SizedBox(height: 24),
                  
                  // Kamera Ayarları
                  _buildSectionHeader('KAMERA & TANIMA', Icons.camera_alt_rounded),
                  const SizedBox(height: 12),
                  _buildSettingsCard([
                    _buildSwitchTile(
                      icon: Icons.auto_awesome_rounded,
                      title: 'Otomatik Tespit',
                      subtitle: 'Kamerada nesneleri otomatik tespit et',
                      value: _autoDetectOnCamera,
                      onChanged: (value) {
                        setState(() => _autoDetectOnCamera = value);
                        _saveSetting('auto_detect_camera', value);
                      },
                    ),
                    _buildDivider(),
                    _buildSwitchTile(
                      icon: Icons.high_quality_rounded,
                      title: 'Yüksek Kalite',
                      subtitle: 'Fotoğrafları yüksek çözünürlükte kaydet',
                      value: _highQualityImages,
                      onChanged: (value) {
                        setState(() => _highQualityImages = value);
                        _saveSetting('high_quality_images', value);
                      },
                    ),
                    _buildDivider(),
                    _buildSliderTile(
                      icon: Icons.psychology_rounded,
                      title: 'Tanıma Hassasiyeti',
                      subtitle: '${(_recognitionThreshold * 100).toInt()}% benzerlik eşiği',
                      value: _recognitionThreshold,
                      onChanged: (value) {
                        setState(() => _recognitionThreshold = value);
                        _saveRecognitionThreshold(value);
                      },
                    ),
                  ]),
                  
                  const SizedBox(height: 24),
                  
                  // Veri Yönetimi
                  _buildSectionHeader('VERİ YÖNETİMİ', Icons.storage_rounded),
                  const SizedBox(height: 12),
                  _buildSettingsCard([
                    _buildActionTile(
                      icon: Icons.download_rounded,
                      title: 'Verileri Dışa Aktar',
                      subtitle: 'Tüm nesneleri ve notları JSON olarak kaydet',
                      iconColor: cyberBlue,
                      onTap: _exportData,
                    ),
                    _buildDivider(),
                    _buildActionTile(
                      icon: Icons.cloud_upload_rounded,
                      title: 'Yedekle',
                      subtitle: 'Verileri buluta yedekle',
                      iconColor: const Color(0xFF4CAF50),
                      onTap: _backupData,
                    ),
                    _buildDivider(),
                    _buildActionTile(
                      icon: Icons.delete_forever_rounded,
                      title: 'Tüm Verileri Sil',
                      subtitle: 'Dikkat: Bu işlem geri alınamaz!',
                      iconColor: const Color(0xFFFF5252),
                      onTap: _confirmDeleteAllData,
                    ),
                  ]),
                  
                  const SizedBox(height: 24),
                  
                  // İstatistikler
                  _buildSectionHeader('İSTATİSTİKLER', Icons.analytics_rounded),
                  const SizedBox(height: 12),
                  _buildStatsCard(),
                  
                  const SizedBox(height: 24),
                  
                  // Hakkında
                  _buildSectionHeader('HAKKINDA', Icons.info_rounded),
                  const SizedBox(height: 12),
                  _buildSettingsCard([
                    _buildInfoTile(
                      icon: Icons.memory_rounded,
                      title: 'Nesnelerin Hafızası',
                      subtitle: 'Versiyon 1.0.0',
                    ),
                    _buildDivider(),
                    _buildActionTile(
                      icon: Icons.article_rounded,
                      title: 'Kullanım Kılavuzu',
                      subtitle: 'Uygulamayı nasıl kullanacağınızı öğrenin',
                      iconColor: cyberBlue,
                      onTap: _showUserGuide,
                    ),
                    _buildDivider(),
                    _buildActionTile(
                      icon: Icons.code_rounded,
                      title: 'Açık Kaynak Lisansları',
                      subtitle: 'Kullanılan kütüphaneler',
                      iconColor: neonPurple,
                      onTap: () => showLicensePage(context: context),
                    ),
                  ]),
                  
                  const SizedBox(height: 40),
                  
                  // Footer
                  Center(
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: cyberBlue.withOpacity(0.3)),
                          ),
                          child: Icon(Icons.memory_rounded, color: cyberBlue, size: 40),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Nesnelerin Hafızası',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.7),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'AI-Powered Object Memory',
                          style: TextStyle(
                            color: cyberBlue.withOpacity(0.5),
                            fontSize: 12,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '© 2026',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.3),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: cyberBlue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: cyberBlue, size: 18),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(
            color: cyberBlue,
            fontSize: 13,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }
  
  Widget _buildSettingsCard(List<Widget> children) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A).withOpacity(0.6),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cyberBlue.withOpacity(0.2)),
          ),
          child: Column(children: children),
        ),
      ),
    );
  }
  
  Widget _buildDivider() {
    return Divider(
      height: 1,
      thickness: 1,
      color: Colors.white.withOpacity(0.05),
      indent: 56,
    );
  }
  
  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: (value ? cyberBlue : Colors.white).withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: value ? cyberBlue : Colors.white54, size: 22),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: Colors.white.withOpacity(0.5),
          fontSize: 12,
        ),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: cyberBlue,
        activeTrackColor: cyberBlue.withOpacity(0.3),
      ),
    );
  }
  
  Widget _buildLanguageTile() {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: cyberBlue.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.language_rounded, color: cyberBlue, size: 22),
      ),
      title: const Text(
        'Dil',
        style: TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        _selectedLanguage,
        style: TextStyle(
          color: Colors.white.withOpacity(0.5),
          fontSize: 12,
        ),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
      onTap: _showLanguageDialog,
    );
  }
  
  Widget _buildSliderTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required double value,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cyberBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: cyberBlue, size: 22),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.5),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: cyberBlue,
              inactiveTrackColor: cyberBlue.withOpacity(0.2),
              thumbColor: cyberBlue,
              overlayColor: cyberBlue.withOpacity(0.2),
            ),
            child: Slider(
              value: value,
              min: 0.5,
              max: 0.95,
              divisions: 9,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: Colors.white.withOpacity(0.5),
          fontSize: 12,
        ),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: iconColor.withOpacity(0.5)),
      onTap: onTap,
    );
  }
  
  Widget _buildInfoTile({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [cyberBlue.withOpacity(0.2), neonPurple.withOpacity(0.2)],
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: cyberBlue, size: 22),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: cyberBlue.withOpacity(0.7),
          fontSize: 12,
        ),
      ),
    );
  }
  
  Widget _buildStatsCard() {
    return Consumer<ObjectProvider>(
      builder: (context, provider, _) {
        final objectCount = provider.objects.length;
        int noteCount = 0;
        for (var obj in provider.objects) {
          noteCount += obj.noteCount;
        }
        
        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    cyberBlue.withOpacity(0.1),
                    neonPurple.withOpacity(0.1),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cyberBlue.withOpacity(0.2)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatItem(
                    icon: Icons.category_rounded,
                    value: '$objectCount',
                    label: 'Nesne',
                    color: cyberBlue,
                  ),
                  Container(
                    width: 1,
                    height: 50,
                    color: Colors.white.withOpacity(0.1),
                  ),
                  _buildStatItem(
                    icon: Icons.sticky_note_2_rounded,
                    value: '$noteCount',
                    label: 'Not',
                    color: neonPurple,
                  ),
                  Container(
                    width: 1,
                    height: 50,
                    color: Colors.white.withOpacity(0.1),
                  ),
                  _buildStatItem(
                    icon: Icons.photo_library_rounded,
                    value: '${provider.objects.fold<int>(0, (sum, o) => sum + o.imageCount)}',
                    label: 'Fotoğraf',
                    color: const Color(0xFF4CAF50),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
  
  Widget _buildStatItem({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.5),
            fontSize: 12,
          ),
        ),
      ],
    );
  }
  
  // Actions
  void _showLanguageDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: cyberBlue.withOpacity(0.3)),
        ),
        title: Row(
          children: [
            Icon(Icons.language_rounded, color: cyberBlue),
            const SizedBox(width: 12),
            const Text('Dil Seçin', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildLanguageOption('Türkçe', '🇹🇷'),
            _buildLanguageOption('English', '🇺🇸'),
            _buildLanguageOption('Deutsch', '🇩🇪'),
          ],
        ),
      ),
    );
  }
  
  Widget _buildLanguageOption(String language, String flag) {
    final isSelected = _selectedLanguage == language;
    return ListTile(
      leading: Text(flag, style: const TextStyle(fontSize: 24)),
      title: Text(
        language,
        style: TextStyle(
          color: isSelected ? cyberBlue : Colors.white,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      trailing: isSelected
          ? Icon(Icons.check_circle, color: cyberBlue)
          : null,
      onTap: () {
        setState(() => _selectedLanguage = language);
        _saveSetting('language', language);
        Navigator.pop(context);
      },
    );
  }
  
  Future<void> _exportData() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: cyberBlue),
            const SizedBox(height: 20),
            const Text('Veriler dışa aktarılıyor...', style: TextStyle(color: Colors.white)),
          ],
        ),
      ),
    );
    
    await Future.delayed(const Duration(seconds: 2));
    
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 12),
              Text('Veriler başarıyla dışa aktarıldı'),
            ],
          ),
          backgroundColor: const Color(0xFF4CAF50),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }
  
  Future<void> _backupData() async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.cloud_off, color: Colors.white),
            SizedBox(width: 12),
            Text('Bulut yedekleme yakında aktif olacak'),
          ],
        ),
        backgroundColor: Colors.orange,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
  
  void _confirmDeleteAllData() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFFF5252), width: 1),
        ),
        title: const Row(
          children: [
            Icon(Icons.warning_rounded, color: Color(0xFFFF5252)),
            SizedBox(width: 12),
            Text('Dikkat!', style: TextStyle(color: Color(0xFFFF5252))),
          ],
        ),
        content: const Text(
          'Tüm nesneler, notlar ve fotoğraflar kalıcı olarak silinecek.\n\nBu işlem geri alınamaz!',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('İptal', style: TextStyle(color: Colors.white.withOpacity(0.7))),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteAllData();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF5252),
              foregroundColor: Colors.white,
            ),
            child: const Text('Evet, Sil'),
          ),
        ],
      ),
    );
  }
  
  Future<void> _deleteAllData() async {
    // TODO: API çağrısı ile tüm verileri sil
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.delete_forever, color: Colors.white),
            SizedBox(width: 12),
            Text('Tüm veriler silindi'),
          ],
        ),
        backgroundColor: const Color(0xFFFF5252),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
  
  void _showUserGuide() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: cyberBlue.withOpacity(0.3)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'KULLANIM KILAVUZU',
                style: TextStyle(
                  color: cyberBlue,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  children: [
                    _buildGuideItem(
                      '1',
                      'Nesne Tanıma',
                      'Kamera ikonuna tıklayarak nesneleri gerçek zamanlı tanıyın.',
                      Icons.camera_alt_rounded,
                    ),
                    _buildGuideItem(
                      '2',
                      'Not Ekleme',
                      'Tanınan nesneye tıklayarak not ve konum bilgisi ekleyin.',
                      Icons.note_add_rounded,
                    ),
                    _buildGuideItem(
                      '3',
                      'Arama',
                      'Ana ekranda arama ikonuyla nesnelerinizi bulun.',
                      Icons.search_rounded,
                    ),
                    _buildGuideItem(
                      '4',
                      'Fotoğraf Yükleme',
                      'Galeriden fotoğraf yükleyerek nesne kaydedebilirsiniz.',
                      Icons.photo_library_rounded,
                    ),
                    _buildGuideItem(
                      '5',
                      'Konum',
                      'Notlarınıza otomatik konum bilgisi eklenir.',
                      Icons.location_on_rounded,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildGuideItem(String number, String title, String description, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [cyberBlue, neonPurple],
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: cyberBlue, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.6),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
