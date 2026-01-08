import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/object_provider.dart';

/// Nesne Kaydetme Ekranı
/// Kamera ile çoklu fotoğraf çeker ve backend'e gönderir
class RegisterObjectScreen extends StatefulWidget {
  const RegisterObjectScreen({super.key});

  @override
  State<RegisterObjectScreen> createState() => _RegisterObjectScreenState();
}

class _RegisterObjectScreenState extends State<RegisterObjectScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _categoryController = TextEditingController();
  final _imagePicker = ImagePicker();

  List<Uint8List> _selectedImageBytes = [];
  List<String> _selectedImageBase64 = [];
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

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
          _selectedImageBytes.add(bytes);
          _selectedImageBase64.add(base64Encode(bytes));
        });
      }
    } catch (e) {
      _showError('Fotoğraf çekilemedi: $e');
    }
  }

  /// Galeriden fotoğraf seç
  Future<void> _pickFromGallery() async {
    try {
      final List<XFile> photos = await _imagePicker.pickMultiImage(
        imageQuality: 80,
        maxWidth: 1024,
        maxHeight: 1024,
      );

      if (photos.isNotEmpty) {
        for (var photo in photos) {
          final bytes = await photo.readAsBytes();
          _selectedImageBytes.add(bytes);
          _selectedImageBase64.add(base64Encode(bytes));
        }
        setState(() {});
      }
    } catch (e) {
      _showError('Fotoğraf seçilemedi: $e');
    }
  }

  /// Fotoğrafı kaldır
  void _removeImage(int index) {
    setState(() {
      _selectedImageBytes.removeAt(index);
      _selectedImageBase64.removeAt(index);
    });
  }

  /// Nesneyi kaydet
  Future<void> _submitObject() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedImageBytes.isEmpty) {
      _showError('En az bir fotoğraf eklemelisiniz');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      // Base64 listesini kullan
      List<String> base64Images = _selectedImageBase64;

      // Provider üzerinden kaydet
      final result = await context.read<ObjectProvider>().registerObject(
        name: _nameController.text.trim(),
        base64Images: base64Images,
        description: _descriptionController.text.trim().isNotEmpty
            ? _descriptionController.text.trim()
            : null,
        category: _categoryController.text.trim().isNotEmpty
            ? _categoryController.text.trim()
            : null,
      );

      if (result != null && mounted) {
        _showSuccess('Nesne başarıyla kaydedildi!');
        Navigator.pop(context);
      } else if (mounted) {
        _showError(context.read<ObjectProvider>().error ?? 'Bilinmeyen hata');
      }
    } catch (e) {
      _showError('Nesne kaydedilemedi: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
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

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nesne Kaydet'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Bilgi kartı
              Card(
                color: Colors.blue[50],
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.blue[700]),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Nesnenizi farklı açılardan fotoğraflayarak daha iyi tanıma sağlayabilirsiniz.',
                          style: TextStyle(color: Colors.blue[700]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Nesne adı
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nesne Adı *',
                  hintText: 'Örn: Anahtarlık, Cüzdan, Kalem',
                  prefixIcon: Icon(Icons.label),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nesne adı gereklidir';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Açıklama
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Açıklama',
                  hintText: 'Nesne hakkında kısa bir açıklama',
                  prefixIcon: Icon(Icons.description),
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),

              // Kategori
              TextFormField(
                controller: _categoryController,
                decoration: const InputDecoration(
                  labelText: 'Kategori',
                  hintText: 'Örn: Elektronik, Kişisel, Ofis',
                  prefixIcon: Icon(Icons.category),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),

              // Fotoğraf ekleme butonları
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _takePhoto,
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Fotoğraf Çek'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickFromGallery,
                      icon: const Icon(Icons.photo_library),
                      label: const Text('Galeriden Seç'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Fotoğraf önizleme
              if (_selectedImageBytes.isNotEmpty) ...[
                Text(
                  'Seçilen Fotoğraflar (${_selectedImageBytes.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 120,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _selectedImageBytes.length,
                    itemBuilder: (context, index) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                _selectedImageBytes[index],
                                width: 100,
                                height: 100,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: GestureDetector(
                                onTap: () => _removeImage(index),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Colors.red,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.close,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ] else ...[
                Container(
                  height: 120,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey[300]!),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_photo_alternate,
                            size: 48, color: Colors.grey[400]),
                        const SizedBox(height: 8),
                        Text(
                          'Fotoğraf ekleyin',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 32),

              // Kaydet butonu
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submitObject,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Nesneyi Kaydet',
                        style: TextStyle(fontSize: 16),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
