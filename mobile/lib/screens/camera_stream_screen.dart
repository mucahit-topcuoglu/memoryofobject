import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/object_provider.dart';
import '../services/api_service.dart';
import '../services/settings_service.dart';
import '../models/models.dart';

/// Gerçek Zamanlı Kamera Stream Ekranı
class CameraStreamScreen extends StatefulWidget {
  const CameraStreamScreen({Key? key}) : super(key: key);

  @override
  State<CameraStreamScreen> createState() => _CameraStreamScreenState();
}

class _CameraStreamScreenState extends State<CameraStreamScreen> {
  CameraController? _cameraController;
  final _apiService = ApiService();
  final _settingsService = SettingsService();
  
  List<DetectedObject> _detectedObjects = [];
  bool _isProcessing = false;
  String? _error;
  Timer? _recognitionTimer;
  
  // Ayarlardan alınacak değerler
  double _recognitionThreshold = 0.7;
  bool _autoSaveLocation = true;
  
  // Temporal smoothing için son tahminleri sakla
  final List<Map<String, dynamic>> _recentPredictions = [];
  static const int _maxRecentPredictions = 2; // 2 frame yeterli
  
  @override
  void initState() {
    super.initState();
    _loadSettings();
    _initializeCamera();
  }
  
  /// Ayarları yükle
  Future<void> _loadSettings() async {
    await _settingsService.init();
    if (mounted) {
      setState(() {
        _recognitionThreshold = _settingsService.recognitionThreshold;
        _autoSaveLocation = _settingsService.autoSaveLocation;
      });
    }
  }

  @override
  void dispose() {
    _recognitionTimer?.cancel();
    _cameraController?.dispose();
    super.dispose();
  }

  /// Kamerayı başlat
  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _error = 'Kamera bulunamadı');
        return;
      }

      _cameraController = CameraController(
        cameras.first,
        ResolutionPreset.high,
        enableAudio: false,
      );

      await _cameraController!.initialize();
      
      if (mounted) {
        setState(() {});
        // Her 2 saniyede bir tanıma yap
        _recognitionTimer = Timer.periodic(
          const Duration(seconds: 2),
          (_) => _recognizeObjects(),
        );
      }
    } catch (e) {
      setState(() => _error = 'Kamera başlatılamadı: $e');
    }
  }

  /// Nesneleri tanı
  Future<void> _recognizeObjects() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }
    if (_isProcessing) return;

    setState(() => _isProcessing = true);

    try {
      // Frame yakala
      final image = await _cameraController!.takePicture();
      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);

      // 1) ImageNet Classification
      final classResult = await _apiService.classifyObject(base64Image);
      
      // 2) Kayıtlı nesnelerde ara
      final recogResult = await _apiService.recognizeObject(base64Image);
      
      // Tespit edilen nesneleri güncelle
      List<DetectedObject> detected = [];
      
      // Son tahminleri kaydet (temporal smoothing)
      if (classResult.predictions.isNotEmpty) {
        final topPred = classResult.predictions.first;
        
        _recentPredictions.add({
          'name': topPred.className,
          'confidence': topPred.confidence,
          'timestamp': DateTime.now(),
        });
        
        // Sadece son 3 tahmini tut
        if (_recentPredictions.length > _maxRecentPredictions) {
          _recentPredictions.removeAt(0);
        }
      }
      
      // Temporal smoothing: Aynı nesne görüldüyse göster
      if (_recentPredictions.isNotEmpty) {
        // Son tahminlerdeki nesne isimlerini say
        Map<String, double> objectCounts = {};
        for (var pred in _recentPredictions) {
          final name = pred['name'] as String;
          final conf = pred['confidence'] as double;
          objectCounts[name] = (objectCounts[name] ?? 0.0) + conf;
        }
        
        // En çok görülen nesneyi bul
        String? mostFrequentObject;
        double maxAvgConfidence = 0.0;
        
        for (var entry in objectCounts.entries) {
          final occurrences = _recentPredictions
              .where((p) => p['name'] == entry.key)
              .length;
          final avgConfidence = entry.value / occurrences;
          
          // Ayarlardan gelen threshold değerini kullan
          if (avgConfidence >= _recognitionThreshold && avgConfidence > maxAvgConfidence) {
            mostFrequentObject = entry.key;
            maxAvgConfidence = avgConfidence;
          }
        }
        
        // Stabil nesne bulundu mu?
        if (mostFrequentObject != null) {
          // Bu nesne kayıtlı mı kontrol et
          ObjectModel? registeredObject;
          int noteCount = 0;
          
          if (recogResult.found && recogResult.objectId != null) {
            final provider = context.read<ObjectProvider>();
            await provider.loadObjects();
            
            if (provider.objects.isNotEmpty) {
              try {
                registeredObject = provider.objects.firstWhere(
                  (obj) => obj.id == recogResult.objectId,
                );
                noteCount = registeredObject.noteCount;
              } catch (e) {
                // Nesne bulunamadı
              }
            }
          }
          
          // Ekran merkezine yerleştir
          final screenWidth = MediaQuery.of(context).size.width;
          final screenHeight = MediaQuery.of(context).size.height;
          
          detected.add(DetectedObject(
            name: mostFrequentObject,
            confidence: maxAvgConfidence,
            registeredObjectId: registeredObject?.id,
            noteCount: noteCount,
            position: Offset(
              (screenWidth - 200) / 2, // Merkeze hizala
              screenHeight * 0.6, // Alt kısımda
            ),
          ));
        }
      }

      if (mounted) {
        setState(() {
          _detectedObjects = detected;
          _isProcessing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Tanıma hatası: $e';
          _isProcessing = false;
        });
      }
    }
  }

  /// Nesneye tıklandığında
  void _onObjectTap(DetectedObject obj) {
    if (obj.registeredObjectId != null) {
      // Kayıtlı nesne - not ekle veya detay göster seçeneği sun
      _showRegisteredObjectOptions(obj);
    } else {
      // Yeni nesne - kaydet ve not ekle
      _registerAndAddNote(obj);
    }
  }
  
  /// Kayıtlı nesne için seçenekler göster
  void _showRegisteredObjectOptions(DetectedObject obj) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.3)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              obj.name.toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 24),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF00E5FF).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.visibility, color: Color(0xFF00E5FF)),
              ),
              title: const Text('Detayları Gör', style: TextStyle(color: Colors.white)),
              subtitle: Text('${obj.noteCount} not kayıtlı', style: TextStyle(color: Colors.white54)),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, '/detail', arguments: obj.registeredObjectId).then((_) {
                  context.read<ObjectProvider>().loadObjects();
                });
              },
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFD500F9).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.add_a_photo, color: Color(0xFFD500F9)),
              ),
              title: const Text('Fotoğraf + Not Ekle', style: TextStyle(color: Colors.white)),
              subtitle: const Text('Konum ile birlikte kaydet', style: TextStyle(color: Colors.white54)),
              onTap: () {
                Navigator.pop(context);
                _captureAndAddNote(obj.registeredObjectId!);
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
  
  /// Fotoğraf çek ve not ekle (konum ile)
  Future<void> _captureAndAddNote(int objectId) async {
    try {
      // Fotoğraf çek
      final image = await _cameraController!.takePicture();
      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);
      
      // Konum al (ayarlardan kontrol et)
      Position? position;
      String? locationName;
      
      if (_autoSaveLocation) {
        try {
          final permission = await Geolocator.checkPermission();
          if (permission == LocationPermission.denied) {
            await Geolocator.requestPermission();
          }
          position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
          );
          
          // Konum adını al
          try {
            final placemarks = await placemarkFromCoordinates(
              position.latitude,
              position.longitude,
            );
            if (placemarks.isNotEmpty) {
              final place = placemarks.first;
              locationName = [
                place.street,
                place.subLocality,
                place.locality,
              ].where((e) => e != null && e.isNotEmpty).join(', ');
            }
          } catch (_) {}
        } catch (_) {}
      }
      
      // Not ekleme dialog'u göster
      if (mounted) {
        _showAddNoteDialog(
          objectId: objectId,
          base64Image: base64Image,
          latitude: position?.latitude,
          longitude: position?.longitude,
          locationName: locationName,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
  
  /// Not ekleme dialog'u
  void _showAddNoteDialog({
    required int objectId,
    required String base64Image,
    double? latitude,
    double? longitude,
    String? locationName,
  }) {
    final controller = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: const Color(0xFF00E5FF).withOpacity(0.3)),
        ),
        title: Row(
          children: [
            const Icon(Icons.note_add, color: Color(0xFF00E5FF)),
            const SizedBox(width: 12),
            const Text('Not Ekle', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (locationName != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF00E5FF).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on, color: Color(0xFF00E5FF), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        locationName,
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: controller,
              maxLines: 4,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Notunuzu yazın...',
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                filled: true,
                fillColor: Colors.white.withOpacity(0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('İptal', style: TextStyle(color: Colors.white.withOpacity(0.7))),
          ),
          ElevatedButton(
            onPressed: () async {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              
              Navigator.pop(context);
              
              final provider = this.context.read<ObjectProvider>();
              final note = await provider.addNote(
                objectId: objectId,
                text: text,
                latitude: latitude,
                longitude: longitude,
                locationName: locationName,
                image: base64Image,
              );
              
              if (note != null && mounted) {
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(Icons.check_circle, color: Colors.white),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            locationName != null 
                              ? 'Not + Konum kaydedildi!'
                              : 'Not kaydedildi!',
                          ),
                        ),
                      ],
                    ),
                    backgroundColor: const Color(0xFF00E5FF),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00E5FF),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  /// Nesneyi kaydet ve not ekle
  Future<void> _registerAndAddNote(DetectedObject obj) async {
    try {
      // Frame yakala
      final image = await _cameraController!.takePicture();
      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);
      
      // Konum al (ayarlardan kontrol et)
      Position? position;
      String? locationName;
      
      if (_autoSaveLocation) {
        try {
          final permission = await Geolocator.checkPermission();
          if (permission == LocationPermission.denied) {
            await Geolocator.requestPermission();
          }
          position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
          );
          
          // Konum adını al
          try {
            final placemarks = await placemarkFromCoordinates(
              position.latitude,
              position.longitude,
            );
            if (placemarks.isNotEmpty) {
              final place = placemarks.first;
              locationName = [
                place.street,
                place.subLocality,
                place.locality,
              ].where((e) => e != null && e.isNotEmpty).join(', ');
            }
          } catch (_) {}
        } catch (_) {}
      }

      // Kaydet
      final provider = context.read<ObjectProvider>();
      await provider.registerObject(
        name: obj.name,
        base64Images: [base64Image],
        description: locationName != null 
          ? 'Konum: $locationName' 
          : 'Auto-detected: ${(obj.confidence * 100).toStringAsFixed(1)}%',
        category: 'Auto',
      );

      // Yeni kaydedilen nesneyi bul
      await provider.loadObjects();
      final registered = provider.objects.firstWhere(
        (o) => o.name == obj.name,
        orElse: () => provider.objects.last,
      );

      // Not ekle dialog'u göster
      if (mounted) {
        _showAddNoteDialog(
          objectId: registered.id,
          base64Image: base64Image,
          latitude: position?.latitude,
          longitude: position?.longitude,
          locationName: locationName,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hata: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Akıllı Kamera'),
          backgroundColor: Colors.purple,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(_error!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  setState(() => _error = null);
                  _initializeCamera();
                },
                child: const Text('Tekrar Dene'),
              ),
            ],
          ),
        ),
      );
    }

    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Akıllı Kamera'),
          backgroundColor: Colors.purple,
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF00E5FF),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0xFF00E5FF),
                    blurRadius: 12,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'AI VISION ACTIVE',
              style: TextStyle(
                color: Color(0xFF00E5FF),
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
                shadows: [
                  Shadow(
                    color: Color(0xFF00E5FF),
                    blurRadius: 12,
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF00E5FF)),
        actions: [
          // Tanıma hassasiyeti göstergesi
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Chip(
              backgroundColor: const Color(0xFF00E5FF).withOpacity(0.2),
              side: BorderSide(color: const Color(0xFF00E5FF).withOpacity(0.5)),
              avatar: Icon(
                _autoSaveLocation ? Icons.location_on : Icons.location_off,
                color: _autoSaveLocation ? const Color(0xFF00E5FF) : Colors.grey,
                size: 16,
              ),
              label: Text(
                '${(_recognitionThreshold * 100).toInt()}%',
                style: const TextStyle(
                  color: Color(0xFF00E5FF),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          if (_isProcessing)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(Color(0xFF00E5FF)),
                ),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          // Camera preview
          SizedBox.expand(
            child: CameraPreview(_cameraController!),
          ),
          
          // AI HUD Overlays
          _AIHUDOverlay(
            detectedObjects: _detectedObjects,
            isProcessing: _isProcessing,
            onObjectTap: _onObjectTap,
          ),
        ],
      ),
    );
  }
}

/// AI HUD Overlay - Iron Man Style
class _AIHUDOverlay extends StatefulWidget {
  final List<DetectedObject> detectedObjects;
  final bool isProcessing;
  final Function(DetectedObject) onObjectTap;

  const _AIHUDOverlay({
    required this.detectedObjects,
    required this.isProcessing,
    required this.onObjectTap,
  });

  @override
  State<_AIHUDOverlay> createState() => _AIHUDOverlayState();
}

class _AIHUDOverlayState extends State<_AIHUDOverlay>
    with TickerProviderStateMixin {
  late AnimationController _scanController;
  late AnimationController _reticleController;
  late Animation<double> _scanAnimation;
  late Animation<double> _reticleAnimation;

  @override
  void initState() {
    super.initState();
    
    // Scan line animation
    _scanController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat();
    _scanAnimation = Tween<double>(begin: 0, end: 1).animate(_scanController);
    
    // Reticle pulse animation
    _reticleController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _reticleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _reticleController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _scanController.dispose();
    _reticleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const cyberBlue = Color(0xFF00E5FF);
    final screenSize = MediaQuery.of(context).size;

    return Stack(
      children: [
        // Targeting reticle in center
        Center(
          child: AnimatedBuilder(
            animation: _reticleAnimation,
            builder: (context, child) {
              return _TargetingReticle(
                size: 280,
                opacity: _reticleAnimation.value,
                hasTarget: widget.detectedObjects.isNotEmpty,
              );
            },
          ),
        ),

        // Scan line animation
        if (widget.detectedObjects.isEmpty && widget.isProcessing)
          AnimatedBuilder(
            animation: _scanAnimation,
            builder: (context, child) {
              return Positioned(
                left: 0,
                right: 0,
                top: screenSize.height * _scanAnimation.value - 2,
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        cyberBlue.withOpacity(0.8),
                        Colors.transparent,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: cyberBlue,
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

        // Glassmorphism control panel (bottom)
        Positioned(
          left: 16,
          right: 16,
          bottom: 40,
          child: _GlassmorphismPanel(
            detectedObjects: widget.detectedObjects,
            onObjectTap: widget.onObjectTap,
          ),
        ),

        // Corner HUD elements
        _CornerHUDElements(),
      ],
    );
  }
}

/// Targeting Reticle Widget
class _TargetingReticle extends StatelessWidget {
  final double size;
  final double opacity;
  final bool hasTarget;

  const _TargetingReticle({
    required this.size,
    required this.opacity,
    required this.hasTarget,
  });

  @override
  Widget build(BuildContext context) {
    final color = hasTarget ? const Color(0xFF00E5FF) : Colors.white;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        border: Border.all(
          color: color.withOpacity(0.3 * opacity),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(size / 2),
      ),
      child: Stack(
        children: [
          // Outer circle
          Center(
            child: Container(
              width: size * 0.9,
              height: size * 0.9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: color.withOpacity(0.2 * opacity),
                  width: 1,
                ),
              ),
            ),
          ),
          // Inner crosshair
          Center(
            child: Container(
              width: size * 0.5,
              height: size * 0.5,
              child: CustomPaint(
                painter: _CrosshairPainter(
                  color: color.withOpacity(opacity),
                ),
              ),
            ),
          ),
          // Corner markers
          ..._buildCornerMarkers(color, opacity),
        ],
      ),
    );
  }

  List<Widget> _buildCornerMarkers(Color color, double opacity) {
    const cornerSize = 24.0;
    return [
      Positioned(
        top: 0,
        left: 0,
        child: Container(
          width: cornerSize,
          height: cornerSize,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: color.withOpacity(opacity), width: 3),
              left: BorderSide(color: color.withOpacity(opacity), width: 3),
            ),
          ),
        ),
      ),
      Positioned(
        top: 0,
        right: 0,
        child: Container(
          width: cornerSize,
          height: cornerSize,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: color.withOpacity(opacity), width: 3),
              right: BorderSide(color: color.withOpacity(opacity), width: 3),
            ),
          ),
        ),
      ),
      Positioned(
        bottom: 0,
        left: 0,
        child: Container(
          width: cornerSize,
          height: cornerSize,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: color.withOpacity(opacity), width: 3),
              left: BorderSide(color: color.withOpacity(opacity), width: 3),
            ),
          ),
        ),
      ),
      Positioned(
        bottom: 0,
        right: 0,
        child: Container(
          width: cornerSize,
          height: cornerSize,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: color.withOpacity(opacity), width: 3),
              right: BorderSide(color: color.withOpacity(opacity), width: 3),
            ),
          ),
        ),
      ),
    ];
  }
}

/// Crosshair Painter
class _CrosshairPainter extends CustomPainter {
  final Color color;

  _CrosshairPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final center = Offset(size.width / 2, size.height / 2);
    const gap = 10.0;
    const lineLength = 30.0;

    // Horizontal lines
    canvas.drawLine(
      Offset(center.dx - lineLength - gap, center.dy),
      Offset(center.dx - gap, center.dy),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx + gap, center.dy),
      Offset(center.dx + lineLength + gap, center.dy),
      paint,
    );

    // Vertical lines
    canvas.drawLine(
      Offset(center.dx, center.dy - lineLength - gap),
      Offset(center.dx, center.dy - gap),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy + gap),
      Offset(center.dx, center.dy + lineLength + gap),
      paint,
    );

    // Center dot
    canvas.drawCircle(center, 3, Paint()..color = color..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Glassmorphism Control Panel
class _GlassmorphismPanel extends StatelessWidget {
  final List<DetectedObject> detectedObjects;
  final Function(DetectedObject) onObjectTap;

  const _GlassmorphismPanel({
    required this.detectedObjects,
    required this.onObjectTap,
  });

  @override
  Widget build(BuildContext context) {
    const cyberBlue = Color(0xFF00E5FF);

    if (detectedObjects.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.4),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withOpacity(0.2),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.search_rounded,
                color: cyberBlue,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SCANNING...',
                    style: TextStyle(
                      color: cyberBlue,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Point camera at object',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Birden fazla nesne varsa yatay scroll yapılabilir liste göster
    if (detectedObjects.length > 1) {
      return SizedBox(
        height: 120,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: detectedObjects.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, index) {
            final obj = detectedObjects[index];
            return GestureDetector(
              onTap: () => onObjectTap(obj),
              child: Container(
                width: 180,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E).withOpacity(0.8),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: obj.isRegistered ? cyberBlue : const Color(0xFFD500F9),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (obj.isRegistered ? cyberBlue : const Color(0xFFD500F9)).withOpacity(0.3),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Icon(
                          obj.isRegistered ? Icons.check_circle : Icons.add_circle_outline,
                          color: obj.isRegistered ? cyberBlue : const Color(0xFFD500F9),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            obj.name.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${(obj.confidence * 100).toStringAsFixed(0)}% confidence',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.6),
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      obj.isRegistered ? 'TAP TO VIEW' : 'TAP TO SAVE',
                      style: TextStyle(
                        color: obj.isRegistered ? cyberBlue : const Color(0xFFD500F9),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }

    // Tek nesne varsa büyük kart göster
    final obj = detectedObjects.first;
    return GestureDetector(
      onTap: () => onObjectTap(obj),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E).withOpacity(0.7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: cyberBlue.withOpacity(0.5),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: cyberBlue.withOpacity(0.3),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cyberBlue.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cyberBlue, width: 1),
                  ),
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: cyberBlue,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        obj.name.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 100,
                            height: 4,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                              gradient: LinearGradient(
                                colors: [
                                  cyberBlue,
                                  cyberBlue.withOpacity(0.3),
                                ],
                                stops: [obj.confidence, obj.confidence],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${(obj.confidence * 100).toStringAsFixed(0)}%',
                            style: TextStyle(
                              color: cyberBlue,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  obj.isRegistered
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: obj.isRegistered ? cyberBlue : Colors.white54,
                  size: 28,
                ),
              ],
            ),
            if (obj.isRegistered && obj.noteCount > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: cyberBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: cyberBlue.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.notes_rounded, color: cyberBlue, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      '${obj.noteCount} DATA ENTRIES',
                      style: TextStyle(
                        color: cyberBlue,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              obj.isRegistered ? 'TAP TO VIEW DETAILS' : 'TAP TO REGISTER',
              style: TextStyle(
                color: Colors.white.withOpacity(0.6),
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Corner HUD Elements
class _CornerHUDElements extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const cyberBlue = Color(0xFF00E5FF);
    final time = DateTime.now();
    final timeStr = '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

    return Stack(
      children: [
        // Top right - Time
        Positioned(
          top: 100,
          right: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.5),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: cyberBlue.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Text(
              timeStr,
              style: TextStyle(
                color: cyberBlue,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: 2,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Tespit edilen nesne modeli
class DetectedObject {
  final String name;
  final double confidence;
  final int? registeredObjectId;
  final int noteCount;
  final Offset position;

  DetectedObject({
    required this.name,
    required this.confidence,
    this.registeredObjectId,
    this.noteCount = 0,
    required this.position,
  });
  
  bool get isRegistered => registeredObjectId != null;
}

/// Nesne kutusu widget'ı
class _ObjectBox extends StatelessWidget {
  final DetectedObject object;
  final VoidCallback onTap;

  const _ObjectBox({
    required this.object,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasNotes = object.noteCount > 0;
    final isRegistered = object.registeredObjectId != null;
    
    return Positioned(
      left: object.position.dx,
      top: object.position.dy,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 200,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: hasNotes
                  ? [const Color(0xFF3B82F6), const Color(0xFF2563EB)]
                  : isRegistered
                      ? [const Color(0xFF10B981), const Color(0xFF059669)]
                      : [const Color(0xFF6366F1), const Color(0xFF8B5CF6)],
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: (hasNotes
                        ? const Color(0xFF3B82F6)
                        : isRegistered
                            ? const Color(0xFF10B981)
                            : const Color(0xFF6366F1))
                    .withOpacity(0.5),
                blurRadius: 20,
                spreadRadius: 2,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hasNotes
                      ? Icons.sticky_note_2_rounded
                      : isRegistered
                          ? Icons.check_circle_rounded
                          : Icons.add_circle_outline_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                object.name.toUpperCase(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  hasNotes
                      ? '${object.noteCount} NOTES'
                      : isRegistered
                          ? 'ADD NOTE'
                          : 'TAP TO SAVE',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: hasNotes
                        ? const Color(0xFF3B82F6)
                        : isRegistered
                            ? const Color(0xFF10B981)
                            : const Color(0xFF6366F1),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${(object.confidence * 100).toStringAsFixed(0)}% confident',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.8),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
