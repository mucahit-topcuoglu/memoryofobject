import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'dart:ui';
import '../services/api_service.dart';
import '../providers/object_provider.dart';
import '../models/models.dart';

/// Fotoğraf Yükleme ve Tanıma Ekranı
class UploadPhotoScreen extends StatefulWidget {
  const UploadPhotoScreen({super.key});

  @override
  State<UploadPhotoScreen> createState() => _UploadPhotoScreenState();
}

class _UploadPhotoScreenState extends State<UploadPhotoScreen> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _imageBytes;
  bool _isProcessing = false;
  String? _resultMessage;
  bool? _isSuccess;
  List<Prediction>? _cocoDetections;
  String? _recognizedObjectName;

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _imageBytes = bytes;
          _resultMessage = null;
          _isSuccess = null;
          _cocoDetections = null;
          _recognizedObjectName = null;
        });
      }
    } catch (e) {
      _showError('Fotoğraf seçilemedi: $e');
    }
  }

  Future<void> _recognizeObject() async {
    if (_imageBytes == null) return;

    setState(() {
      _isProcessing = true;
      _resultMessage = null;
      _cocoDetections = null;
      _recognizedObjectName = null;
    });

    try {
      final apiService = context.read<ApiService>();
      final base64Image = base64Encode(_imageBytes!);
      
      // 1. COCO Dataset ile sınıflandır (YOLOv8)
      ClassificationResult? classResult;
      try {
        classResult = await apiService.classifyObject(base64Image);
      } catch (e) {
        // Classification hatası önemli değil, devam et
        debugPrint('COCO classification hatası: $e');
      }
      
      // 2. Kullanıcının kaydettiği nesnelerle instance matching
      final result = await apiService.recognizeObject(base64Image);

      if (mounted) {
        setState(() {
          _cocoDetections = classResult?.predictions ?? [];
        });

        if (result.found && result.objectId != null) {
          if (!mounted) return;
          
          setState(() {
            _isSuccess = true;
            _recognizedObjectName = result.objectName;
            
            // COCO + Instance bilgisini birleştir
            String message = '✓ ${result.objectName} tanındı!';
            if (_cocoDetections != null && _cocoDetections!.isNotEmpty) {
              final topClass = _cocoDetections!.first;
              message += '\n\n🔍 COCO: ${topClass.className} (${(topClass.confidence * 100).toStringAsFixed(0)}%)';
            }
            _resultMessage = message;
          });

          // Kısa bir gecikme sonra dialog göster (UI güncellensin diye)
          await Future.delayed(const Duration(milliseconds: 300));
          
          if (!mounted) return;
          
          // Not dialogunu göster (dialog içinde navigation yapılacak)
          await _showAddNoteDialog(result.objectId!, result.objectName!);
        } else {
          setState(() {
            _isSuccess = false;
            
            // COCO detection varsa göster
            if (_cocoDetections != null && _cocoDetections!.isNotEmpty) {
              final topClass = _cocoDetections!.first;
              _resultMessage = '🔍 COCO Dataset: ${topClass.className} algılandı (${(topClass.confidence * 100).toStringAsFixed(0)}%)\n\nAncak kayıtlı nesnelerinizde eşleşme bulunamadı.\nYeni nesne olarak kaydedin.';
            } else {
              _resultMessage = 'Nesne tanınamadı. Yeni nesne olarak kaydedin.';
            }
          });
        }
      }
    } catch (e) {
      _showError('Tanıma başarısız: $e');
      setState(() {
        _isSuccess = false;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _registerNewObject() async {
    if (_imageBytes == null) return;

    final nameController = TextEditingController();
    final descController = TextEditingController();
    final noteController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFF00E5FF), width: 1),
          ),
          title: const Text(
            'YENİ NESNE KAYDI',
            style: TextStyle(
              color: Color(0xFF00E5FF),
              fontSize: 16,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Nesne Adı',
                  labelStyle: TextStyle(color: Colors.white.withOpacity(0.7)),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: const Color(0xFF00E5FF).withOpacity(0.3)),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF00E5FF)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descController,
                style: const TextStyle(color: Colors.white),
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Açıklama (Opsiyonel)',
                  labelStyle: TextStyle(color: Colors.white.withOpacity(0.7)),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: const Color(0xFF00E5FF).withOpacity(0.3)),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF00E5FF)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: noteController,
                style: const TextStyle(color: Colors.white),
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'Not (Opsiyonel)',
                  hintText: 'Nesne hakkında not ekle...',
                  hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
                  labelStyle: TextStyle(color: Colors.white.withOpacity(0.7)),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: const Color(0xFFD500F9).withOpacity(0.3)),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFD500F9)),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text(
                'İPTAL',
                style: TextStyle(color: Colors.white70, letterSpacing: 1.2),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.5)),
              ),
              child: TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'KAYDET',
                  style: TextStyle(color: Color(0xFF00E5FF), letterSpacing: 1.2),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && nameController.text.trim().isNotEmpty) {
      if (!mounted) return;
      
      setState(() {
        _isProcessing = true;
      });

      try {
        final base64Image = base64Encode(_imageBytes!);
        final object = await context.read<ObjectProvider>().registerObject(
          name: nameController.text.trim(),
          description: descController.text.trim().isEmpty ? null : descController.text.trim(),
          base64Images: [base64Image],
        );

        if (object != null) {
          // Not varsa ekle
          if (noteController.text.trim().isNotEmpty && mounted) {
            try {
              await context.read<ApiService>().createNote(
                objectId: object.id,
                text: noteController.text.trim(),
              );
            } catch (e) {
              debugPrint('Not eklenemedi: $e');
            }
          }
          
          // Direkt navigate et (setState içinde değil)
          if (mounted) {
            setState(() {
              _isProcessing = false;
            });
            
            // Navigation'ı microtask içinde yap
            Future.microtask(() {
              if (mounted) {
                Navigator.pushReplacementNamed(
                  context,
                  '/detail',
                  arguments: object.id,
                );
              }
            });
          }
        } else if (mounted) {
          setState(() {
            _isProcessing = false;
          });
          _showError('Nesne kaydedilemedi');
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _isProcessing = false;
          });
          _showError('Kayıt başarısız: $e');
        }
      }
    }
  }

  Future<bool> _showAddNoteDialog(int objectId, String objectName) async {
    if (!mounted) return false;
    
    final noteController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFD500F9), width: 1),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                objectName.toUpperCase(),
                style: const TextStyle(
                  color: Color(0xFF00E5FF),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Not eklemek ister misiniz?',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 13,
                  fontWeight: FontWeight.normal,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
          content: TextField(
            controller: noteController,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            maxLines: 5,
            decoration: InputDecoration(
              hintText: 'Nesne hakkında notlar, hatırlatıcılar...',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(color: const Color(0xFFD500F9).withOpacity(0.3)),
              ),
              focusedBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: Color(0xFFD500F9)),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'ATLA',
                style: TextStyle(color: Colors.white70, letterSpacing: 1.2),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFFD500F9).withOpacity(0.5)),
              ),
              child: TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text(
                  'EKLE',
                  style: TextStyle(color: Color(0xFFD500F9), letterSpacing: 1.2),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (!mounted) return false;

    // Not eklenecekse
    if (confirmed == true && noteController.text.trim().isNotEmpty) {
      try {
        // Not ekle
        await context.read<ApiService>().createNote(
          objectId: objectId,
          text: noteController.text.trim(),
        );

        if (!mounted) return true;
        
        // Başarı mesajı göster ve direkt detay sayfasına git
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ Not eklendi'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            duration: Duration(milliseconds: 500),
          ),
        );
        
        // Direkt navigate et (setState kullanma)
        Future.microtask(() {
          if (mounted) {
            Navigator.pushReplacementNamed(
              context,
              '/detail',
              arguments: objectId,
            );
          }
        });
        
        return true;
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Not eklenemedi: $e'),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return false;
      }
    }

    // ATLA'ya basıldıysa veya boş not - direkt detay sayfasına git
    if (confirmed == false && mounted) {
      Future.microtask(() {
        if (mounted) {
          Navigator.pushReplacementNamed(
            context,
            '/detail',
            arguments: objectId,
          );
        }
      });
    }

    return confirmed ?? false;
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const cyberBlue = Color(0xFF00E5FF);
    
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text(
          'PHOTO UPLOAD',
          style: TextStyle(
            color: cyberBlue,
            fontSize: 16,
            letterSpacing: 2.0,
            fontWeight: FontWeight.bold,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: cyberBlue),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          // Circuit pattern background
          Positioned.fill(
            child: CustomPaint(
              painter: _CircuitPatternPainter(),
            ),
          ),
          
          // Content
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Image preview or placeholder
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      height: 400,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1A1A).withOpacity(0.6),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: cyberBlue.withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      child: _imageBytes == null
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.add_photo_alternate,
                                  size: 80,
                                  color: cyberBlue.withOpacity(0.3),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'NO IMAGE SELECTED',
                                  style: TextStyle(
                                    color: cyberBlue.withOpacity(0.5),
                                    fontSize: 14,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                              ],
                            )
                          : Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.memory(
                                  _imageBytes!,
                                  fit: BoxFit.contain,
                                ),
                                // Corner markers
                                Positioned(
                                  top: 12,
                                  left: 12,
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        top: BorderSide(color: cyberBlue, width: 2),
                                        left: BorderSide(color: cyberBlue, width: 2),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 12,
                                  right: 12,
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        top: BorderSide(color: cyberBlue, width: 2),
                                        right: BorderSide(color: cyberBlue, width: 2),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
                
                const SizedBox(height: 24),
                
                // COCO Detection Results (if available)
                if (_cocoDetections != null && _cocoDetections!.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1A1A).withOpacity(0.7),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFD500F9).withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.dataset,
                                  color: const Color(0xFFD500F9),
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'COCO DATASET DETECTIONS',
                                  style: TextStyle(
                                    color: Color(0xFFD500F9),
                                    fontSize: 12,
                                    letterSpacing: 1.2,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ..._cocoDetections!.take(3).map((prediction) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        prediction.className.toUpperCase(),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFD500F9).withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: const Color(0xFFD500F9).withOpacity(0.5),
                                        ),
                                      ),
                                      child: Text(
                                        '${(prediction.confidence * 100).toStringAsFixed(0)}%',
                                        style: const TextStyle(
                                          color: Color(0xFFD500F9),
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ],
                        ),
                      ),
                    ),
                  ),
                
                if (_cocoDetections != null && _cocoDetections!.isNotEmpty) 
                  const SizedBox(height: 16),
                
                // Result message
                if (_resultMessage != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: (_isSuccess == true ? Colors.green : Colors.orange).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _isSuccess == true ? Colors.green : Colors.orange,
                      ),
                    ),
                    child: Text(
                      _resultMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _isSuccess == true ? Colors.green : Colors.orange,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                
                if (_resultMessage != null) const SizedBox(height: 16),
                
                // Action buttons
                Row(
                  children: [
                    Expanded(
                      child: _ActionButton(
                        icon: Icons.camera_alt,
                        label: 'KAMERA',
                        onPressed: _isProcessing ? null : () => _pickImage(ImageSource.camera),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ActionButton(
                        icon: Icons.photo_library,
                        label: 'GALERİ',
                        onPressed: _isProcessing ? null : () => _pickImage(ImageSource.gallery),
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                // Recognize button
                if (_imageBytes != null) ...[
                  _ActionButton(
                    icon: Icons.search,
                    label: _isProcessing ? 'SCANNING...' : 'NESNE TANI',
                    isPrimary: true,
                    onPressed: _isProcessing ? null : _recognizeObject,
                  ),
                  
                  const SizedBox(height: 12),
                  
                  // Register new button
                  _ActionButton(
                    icon: Icons.add_circle_outline,
                    label: 'YENİ NESNE KAYDET',
                    isPrimary: false,
                    onPressed: _isProcessing ? null : _registerNewObject,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool isPrimary;

  const _ActionButton({
    required this.icon,
    required this.label,
    this.onPressed,
    this.isPrimary = false,
  });

  @override
  Widget build(BuildContext context) {
    const cyberBlue = Color(0xFF00E5FF);
    
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: isPrimary
                ? cyberBlue.withOpacity(0.2)
                : const Color(0xFF1A1A1A).withOpacity(0.6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: cyberBlue.withOpacity(isPrimary ? 0.6 : 0.3),
              width: isPrimary ? 2 : 1,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onPressed,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: cyberBlue, size: 24),
                    const SizedBox(width: 12),
                    Text(
                      label,
                      style: const TextStyle(
                        color: cyberBlue,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CircuitPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF00E5FF).withOpacity(0.03)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    const spacing = 50.0;

    for (double i = 0; i < size.height; i += spacing) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i), paint);
    }

    for (double i = 0; i < size.width; i += spacing) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), paint);
    }

    final nodePaint = Paint()
      ..color = const Color(0xFF00E5FF).withOpacity(0.1)
      ..style = PaintingStyle.fill;

    for (double x = spacing; x < size.width; x += spacing * 2) {
      for (double y = spacing; y < size.height; y += spacing * 2) {
        canvas.drawCircle(Offset(x, y), 2, nodePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
