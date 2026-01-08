import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/object_provider.dart';
import '../services/api_service.dart';
import '../models/models.dart';

/// Not Ekleme Ekranı
/// Metin girer ve NLP analiz sonuçlarını gösterir
class AddNoteScreen extends StatefulWidget {
  final int objectId;

  const AddNoteScreen({super.key, required this.objectId});

  @override
  State<AddNoteScreen> createState() => _AddNoteScreenState();
}

class _AddNoteScreenState extends State<AddNoteScreen> {
  final _textController = TextEditingController();
  
  bool _isAnalyzing = false;
  bool _isSubmitting = false;
  AnalysisResult? _analysisResult;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  /// Metni analiz et
  Future<void> _analyzeText() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _isAnalyzing = true;
    });

    try {
      final apiService = context.read<ApiService>();
      final result = await apiService.analyzeNote(text);
      
      if (mounted) {
        setState(() {
          _analysisResult = result;
        });
      }
    } catch (e) {
      _showError('Analiz başarısız: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
        });
      }
    }
  }

  /// Notu kaydet
  Future<void> _saveNote() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      _showError('Not metni boş olamaz');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final result = await context.read<ObjectProvider>().addNote(
        objectId: widget.objectId,
        text: text,
      );

      if (result != null && mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Not eklendi'),
            backgroundColor: Colors.green,
          ),
        );
      } else if (mounted) {
        _showError(context.read<ObjectProvider>().error ?? 'Not eklenemedi');
      }
    } catch (e) {
      _showError('Not eklenemedi: $e');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Not Ekle'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Bilgi kartı
            Card(
              color: Colors.purple[50],
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.psychology, color: Colors.purple[700]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Notunuz otomatik olarak analiz edilecek ve etiketler çıkarılacaktır.',
                        style: TextStyle(color: Colors.purple[700]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Metin alanı
            TextField(
              controller: _textController,
              decoration: InputDecoration(
                labelText: 'Not Metni',
                hintText: 'Örn: Yarın saat 14:00\'te ilacımı al',
                border: const OutlineInputBorder(),
                alignLabelWithHint: true,
                suffixIcon: _textController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _textController.clear();
                          setState(() {
                            _analysisResult = null;
                          });
                        },
                      )
                    : null,
              ),
              maxLines: 4,
              onChanged: (value) {
                setState(() {});
              },
            ),
            const SizedBox(height: 16),

            // Önizleme butonu
            OutlinedButton.icon(
              onPressed: _isAnalyzing || _textController.text.trim().isEmpty
                  ? null
                  : _analyzeText,
              icon: _isAnalyzing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.preview),
              label: Text(_isAnalyzing ? 'Analiz ediliyor...' : 'Önizle'),
            ),
            const SizedBox(height: 24),

            // Analiz sonuçları
            if (_analysisResult != null) _buildAnalysisCard(),

            const SizedBox(height: 24),

            // Kaydet butonu
            ElevatedButton(
              onPressed: _isSubmitting || _textController.text.trim().isEmpty
                  ? null
                  : _saveNote,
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
                      'Notu Kaydet',
                      style: TextStyle(fontSize: 16),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// Analiz sonuç kartı
  Widget _buildAnalysisCard() {
    if (_analysisResult == null) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.analytics, color: Colors.indigo),
                SizedBox(width: 8),
                Text(
                  'NLP Analiz Sonuçları',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Divider(height: 24),

            // Etiketler
            _buildSection(
              'Otomatik Etiketler',
              Icons.label,
              _analysisResult!.tags.isEmpty
                  ? const Text('Etiket bulunamadı',
                      style: TextStyle(color: Colors.grey))
                  : Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: _analysisResult!.tags.map((tag) {
                        return Chip(
                          label: Text(tag),
                          backgroundColor: _getTagColor(tag).withOpacity(0.2),
                          labelStyle: TextStyle(
                            color: _getTagColor(tag),
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 16),

            // Varlıklar (Entities)
            _buildSection(
              'Tanınan Varlıklar',
              Icons.category,
              _analysisResult!.entities.isEmpty
                  ? const Text('Varlık bulunamadı',
                      style: TextStyle(color: Colors.grey))
                  : Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: _analysisResult!.entities.map((entity) {
                        return Chip(
                          avatar: Text(entity.icon),
                          label: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entity.text,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                entity.type,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                          backgroundColor: Colors.blue[50],
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 16),

            // Anahtar kelimeler
            _buildSection(
              'Anahtar Kelimeler',
              Icons.key,
              _analysisResult!.keywords.isEmpty
                  ? const Text('Anahtar kelime bulunamadı',
                      style: TextStyle(color: Colors.grey))
                  : Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: _analysisResult!.keywords.map((keyword) {
                        return Chip(
                          label: Text(keyword),
                          backgroundColor: Colors.grey[200],
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 16),

            // Duygu analizi
            _buildSection(
              'Duygu Analizi',
              Icons.mood,
              Row(
                children: [
                  Icon(
                    _getSentimentIcon(_analysisResult!.sentiment),
                    color: _getSentimentColor(_analysisResult!.sentiment),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _getSentimentText(_analysisResult!.sentiment),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _getSentimentColor(_analysisResult!.sentiment),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Güven: %${(_analysisResult!.confidence * 100).toInt()}',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Bölüm widget'ı
  Widget _buildSection(String title, IconData icon, Widget content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: Colors.grey[700]),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.grey[700],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        content,
      ],
    );
  }

  /// Etiket rengini döndür
  Color _getTagColor(String tag) {
    switch (tag.toLowerCase()) {
      case 'görev':
        return Colors.green;
      case 'şifre':
        return Colors.red;
      case 'anı':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  /// Duygu ikonunu döndür
  IconData _getSentimentIcon(String sentiment) {
    switch (sentiment) {
      case 'positive':
        return Icons.sentiment_satisfied;
      case 'negative':
        return Icons.sentiment_dissatisfied;
      default:
        return Icons.sentiment_neutral;
    }
  }

  /// Duygu rengini döndür
  Color _getSentimentColor(String sentiment) {
    switch (sentiment) {
      case 'positive':
        return Colors.green;
      case 'negative':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  /// Duygu metnini döndür
  String _getSentimentText(String sentiment) {
    switch (sentiment) {
      case 'positive':
        return 'Pozitif';
      case 'negative':
        return 'Negatif';
      default:
        return 'Nötr';
    }
  }
}
