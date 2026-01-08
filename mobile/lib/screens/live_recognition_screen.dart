import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/object_provider.dart';
import '../services/api_service.dart';
import '../models/models.dart';

/// Gerçek Zamanlı Nesne Tanıma Ekranı
/// Kamerayı açar ve nesneleri tanıyıp not ekleme imkanı sunar
class LiveRecognitionScreen extends StatefulWidget {
  const LiveRecognitionScreen({Key? key}) : super(key: key);

  @override
  State<LiveRecognitionScreen> createState() => _LiveRecognitionScreenState();
}

class _LiveRecognitionScreenState extends State<LiveRecognitionScreen> {
  final _imagePicker = ImagePicker();
  final _apiService = ApiService();
  
  Uint8List? _currentImageBytes;
  String? _currentImageBase64;
  ClassificationResult? _classificationResult;
  ObjectModel? _registeredObject;
  bool _isProcessing = false;
  bool _isCameraActive = false;
  String? _error;
  Timer? _autoRecognizeTimer;

  @override
  void dispose() {
    _autoRecognizeTimer?.cancel();
    super.dispose();
  }

  /// Fotoğraf çek ve hem classify hem recognize yap
  Future<void> _captureAndAnalyze() async {
    setState(() {
      _error = null;
      _isProcessing = true;
    });

    try {
      // Fotoğraf çek
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );

      if (photo == null) {
        setState(() => _isProcessing = false);
        return;
      }

      final bytes = await photo.readAsBytes();
      final base64Image = base64Encode(bytes);

      // 1) ImageNet Classification (nesne nedir?)
      final classResult = await _apiService.classifyObject(base64Image);
      
      // 2) Kayıtlı nesnelerde ara (daha önce kaydedilmiş mi?)
      final recogResult = await _apiService.recognizeObject(base64Image);
      
      ObjectModel? foundObject;
      if (recogResult.found && recogResult.objectId != null) {
        // Nesne kayıtlı, detaylarını getir
        final provider = context.read<ObjectProvider>();
        await provider.loadObjects();
        foundObject = provider.objects.firstWhere(
          (obj) => obj.id == recogResult.objectId,
          orElse: () => ObjectModel(
            id: recogResult.objectId!,
            name: recogResult.objectName ?? 'Bilinmeyen',
          ),
        );
      }

      setState(() {
        _currentImageBytes = bytes;
        _currentImageBase64 = base64Image;
        _classificationResult = classResult;
        _registeredObject = foundObject;
        _isProcessing = false;
        _isCameraActive = true;
      });
    } catch (e) {
      setState(() {
        _error = 'Tanıma hatası: $e';
        _isProcessing = false;
      });
    }
  }

  /// Nesneyi kaydet
  Future<void> _registerAsNewObject() async {
    if (_currentImageBase64 == null) return;
    if (_classificationResult == null || _classificationResult!.predictions.isEmpty) return;

    final topPrediction = _classificationResult!.predictions.first;
    
    try {
      setState(() => _isProcessing = true);
      
      final provider = context.read<ObjectProvider>();
      await provider.registerObject(
        name: topPrediction.className,
        base64Images: [_currentImageBase64!],
        description: 'Güven: ${(topPrediction.confidence * 100).toStringAsFixed(1)}%',
        category: 'Otomatik',
      );

      // Kayıt sonrası tekrar tanı
      await _captureAndAnalyze();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${topPrediction.className} kaydedildi!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _error = 'Kayıt hatası: $e';
        _isProcessing = false;
      });
    }
  }

  /// Not ekle
  void _addNote() {
    if (_registeredObject == null) {
      // Önce kaydet
      _showRegisterDialog();
      return;
    }
    
    Navigator.pushNamed(
      context,
      '/add-note',
      arguments: _registeredObject!.id,
    ).then((_) {
      // Not eklendikten sonra ekranı güncelle
      if (mounted) {
        context.read<ObjectProvider>().loadObjects();
        _captureAndAnalyze();
      }
    });
  }

  /// Notları göster
  void _viewNotes() {
    if (_registeredObject == null) return;
    
    Navigator.pushNamed(
      context,
      '/object-detail',
      arguments: _registeredObject!.id,
    );
  }

  /// Kayıt dialog'u
  void _showRegisterDialog() {
    if (_classificationResult == null || _classificationResult!.predictions.isEmpty) return;
    
    final topPrediction = _classificationResult!.predictions.first;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nesneyi Kaydet'),
        content: Text(
          'Bu nesneyi "${topPrediction.className}" olarak kaydedip not eklemek ister misiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _registerAsNewObject();
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  /// Tahminleri göster
  Widget _buildPredictions() {
    if (_classificationResult == null || _classificationResult!.predictions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Nesne Tanıma:',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        ...List.generate(
          _classificationResult!.predictions.take(3).length,
          (index) {
            final prediction = _classificationResult!.predictions[index];
            final percentage = (prediction.confidence * 100).toStringAsFixed(1);
            
            return Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: _getConfidenceColor(prediction.confidence),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
                title: Text(
                  prediction.className,
                  style: const TextStyle(fontSize: 14),
                ),
                trailing: Text(
                  '$percentage%',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: _getConfidenceColor(prediction.confidence),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  /// İnteraktif nesne kutusu
  Widget _buildObjectBox() {
    if (_currentImageBytes == null) return const SizedBox.shrink();
    if (_classificationResult == null) return const SizedBox.shrink();

    final topPrediction = _classificationResult!.predictions.first;
    final hasNotes = _registeredObject != null && _registeredObject!.noteCount > 0;
    final isRegistered = _registeredObject != null;

    return Stack(
      children: [
        // Görüntü
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            _currentImageBytes!,
            width: double.infinity,
            fit: BoxFit.contain,
          ),
        ),
        
        // Overlay kutu
        Positioned(
          bottom: 16,
          left: 16,
          right: 16,
          child: GestureDetector(
            onTap: hasNotes ? _viewNotes : _addNote,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: hasNotes 
                    ? Colors.blue.withOpacity(0.9)
                    : Colors.purple.withOpacity(0.9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white,
                  width: 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        hasNotes ? Icons.notes : Icons.add_circle_outline,
                        color: Colors.white,
                        size: 28,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          topPrediction.className.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    hasNotes
                        ? '📝 ${_registeredObject!.noteCount} not bulundu - Görüntülemek için tıklayın'
                        : '📝 Bu nesneye notlar ekleyebilirsin - Tıkla',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                  ),
                  if (!isRegistered) ...[
                    const SizedBox(height: 4),
                    Text(
                      'İlk kez görüldü • Güven: ${(topPrediction.confidence * 100).toStringAsFixed(1)}%',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Güven skoruna göre renk
  Color _getConfidenceColor(double confidence) {
    if (confidence > 0.7) return Colors.green;
    if (confidence > 0.4) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Akıllı Kamera'),
        backgroundColor: Colors.purple,
        actions: [
          if (_isCameraActive)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _captureAndAnalyze,
              tooltip: 'Yeniden Tanı',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Bilgi
            if (!_isCameraActive)
              Card(
                color: Colors.purple[50],
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: const [
                      Icon(Icons.auto_awesome, color: Colors.purple, size: 32),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Nesneyi kameraya gösterin. Otomatik olarak tanınıp not ekleme seçeneği sunulacak.',
                          style: TextStyle(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 16),

            // Kamera butonu
            if (!_isCameraActive)
              ElevatedButton.icon(
                onPressed: _isProcessing ? null : _captureAndAnalyze,
                icon: const Icon(Icons.camera_alt, size: 32),
                label: const Text(
                  'Kamerayı Aç',
                  style: TextStyle(fontSize: 18),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                ),
              ),

            // Yükleniyor
            if (_isProcessing)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Column(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text('Tanınıyor...'),
                    ],
                  ),
                ),
              ),

            // Hata
            if (_error != null)
              Card(
                color: Colors.red[50],
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              ),

            // Nesne kutusu (görüntü + interaktif overlay)
            if (_isCameraActive && !_isProcessing) ...[
              _buildObjectBox(),
              const SizedBox(height: 16),
              _buildPredictions(),
            ],
          ],
        ),
      ),
    );
  }
}
