import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/object_provider.dart';
import '../models/models.dart';

/// Nesne Tanıma Ekranı
/// Kameradan görüntü alır ve kayıtlı nesnelerle eşleştirir
class RecognizeObjectScreen extends StatefulWidget {
  const RecognizeObjectScreen({super.key});

  @override
  State<RecognizeObjectScreen> createState() => _RecognizeObjectScreenState();
}

class _RecognizeObjectScreenState extends State<RecognizeObjectScreen> {
  final _imagePicker = ImagePicker();
  
  Uint8List? _selectedImageBytes;
  String? _selectedImageBase64;
  bool _isProcessing = false;
  RecognitionResult? _result;

  /// Kameradan fotoğraf çek
  Future<void> _takePhoto() async {
    try {
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 1024,
        maxHeight: 1024,
      );

      if (photo != null) {
        final bytes = await photo.readAsBytes();
        setState(() {
          _selectedImageBytes = bytes;
          _selectedImageBase64 = base64Encode(bytes);
          _result = null;
        });
        await _recognizeObject();
      }
    } catch (e) {
      _showError('Fotoğraf çekilemedi: $e');
    }
  }

  /// Galeriden fotoğraf seç
  Future<void> _pickFromGallery() async {
    try {
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1024,
        maxHeight: 1024,
      );

      if (photo != null) {
        final bytes = await photo.readAsBytes();
        setState(() {
          _selectedImageBytes = bytes;
          _selectedImageBase64 = base64Encode(bytes);
          _result = null;
        });
        await _recognizeObject();
      }
    } catch (e) {
      _showError('Fotoğraf seçilemedi: $e');
    }
  }

  /// Nesneyi tanı
  Future<void> _recognizeObject() async {
    if (_selectedImageBase64 == null) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      // Fotoğrafı base64'e çevir
      final base64Image = _selectedImageBase64!;

      // Provider üzerinden tanıma yap
      final result = await context.read<ObjectProvider>().recognizeObject(
        base64Image,
      );

      if (mounted) {
        setState(() {
          _result = result;
        });
      }
    } catch (e) {
      _showError('Nesne tanınamadı: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  /// Nesne detayına git
  void _goToObjectDetail(int objectId) {
    Navigator.pushNamed(
      context,
      '/object-detail',
      arguments: objectId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nesne Tanıma'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Bilgi kartı
            Card(
              color: Colors.green[50],
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.camera, color: Colors.green[700]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Tanımak istediğiniz nesnenin fotoğrafını çekin veya seçin.',
                        style: TextStyle(color: Colors.green[700]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Fotoğraf çekme/seçme butonları
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isProcessing ? null : _takePhoto,
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Fotoğraf Çek'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isProcessing ? null : _pickFromGallery,
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Galeriden Seç'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Seçilen fotoğraf önizleme
            if (_selectedImageBytes != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  _selectedImageBytes!,
                  height: 250,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 16),
            ],

            // İşlem durumu
            if (_isProcessing) ...[
              const Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Nesne tanınıyor...'),
                  ],
                ),
              ),
            ],

            // Sonuç
            if (_result != null && !_isProcessing) ...[
              _buildResultCard(),
            ],
          ],
        ),
      ),
    );
  }

  /// Sonuç kartını oluştur
  Widget _buildResultCard() {
    if (_result == null) return const SizedBox.shrink();

    final isMatch = _result!.found && _result!.isConfidentMatch;

    return Card(
      color: isMatch ? Colors.green[50] : Colors.orange[50],
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Başlık
            Row(
              children: [
                Icon(
                  isMatch ? Icons.check_circle : Icons.help_outline,
                  color: isMatch ? Colors.green[700] : Colors.orange[700],
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isMatch ? 'Nesne Tanındı!' : 'Tam eşleşme bulunamadı',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isMatch ? Colors.green[700] : Colors.orange[700],
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),

            // En iyi eşleşme
            if (_result!.objectName != null) ...[
              Text(
                'En Yakın Eşleşme:',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.inventory_2,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                title: Text(
                  _result!.objectName!,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                subtitle: Text(
                  'Benzerlik: %${(_result!.similarityScore * 100).toStringAsFixed(1)}',
                ),
                trailing: isMatch
                    ? ElevatedButton(
                        onPressed: () => _goToObjectDetail(_result!.objectId!),
                        child: const Text('Detay'),
                      )
                    : null,
              ),
            ],

            // Diğer eşleşmeler
            if (_result!.allMatches.length > 1) ...[
              const SizedBox(height: 16),
              Text(
                'Diğer Olası Eşleşmeler:',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 8),
              ...(_result!.allMatches.skip(1).take(3).map((match) {
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.circle,
                    size: 8,
                    color: Colors.grey[400],
                  ),
                  title: Text(match.objectName),
                  trailing: Text(
                    '%${(match.similarityScore * 100).toStringAsFixed(1)}',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  onTap: () => _goToObjectDetail(match.objectId),
                );
              })),
            ],

            // Eşleşme bulunamadı
            if (!_result!.found || _result!.allMatches.isEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Kayıtlı nesneler arasında eşleşme bulunamadı. '
                'Yeni bir nesne olarak kaydetmek ister misiniz?',
                style: TextStyle(color: Colors.grey[700]),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pushReplacementNamed(context, '/register');
                },
                icon: const Icon(Icons.add),
                label: const Text('Yeni Nesne Kaydet'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
