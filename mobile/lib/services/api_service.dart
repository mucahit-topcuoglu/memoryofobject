import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import '../models/models.dart';

/// API Servisi
/// Backend ile tüm iletişimi sağlar
class ApiService {
  // Platform bazlı URL seçimi
  static String get baseUrl {
    if (kIsWeb) {
      // Web için localhost
      return 'http://localhost:8000/api/v1';
    } else {
      // ⚠️ GERÇEK CİHAZ İÇİN: Bilgisayarınızın IP adresini buraya yazın
      // ipconfig komutu ile öğrenebilirsiniz (örn: 192.168.1.105)
      return 'http://192.168.1.105:8000/api/v1';  // ← IP adresinizi buraya yazın
      
      // Android emulator için: 'http://10.0.2.2:8000/api/v1'
      // iOS simulator için: 'http://localhost:8000/api/v1'
    }
  }

  final http.Client _client = http.Client();

  /// API sağlık kontrolü
  Future<bool> healthCheck() async {
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl/health'),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  // ==================== CV Endpoint'leri ====================

  /// Nesne kaydet
  Future<ObjectModel> registerObject({
    required String name,
    required List<String> base64Images,
    String? description,
    String? category,
  }) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/register-object'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'images': base64Images,
        'description': description,
        'category': category,
      }),
    );

    if (response.statusCode == 200) {
      return ObjectModel.fromJson(jsonDecode(response.body));
    } else {
      throw ApiException(
        'Nesne kaydedilemedi',
        response.statusCode,
        response.body,
      );
    }
  }

  /// Nesne tanı
  Future<RecognitionResult> recognizeObject(String base64Image) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/recognize-object'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'image': base64Image,
      }),
    );

    if (response.statusCode == 200) {
      return RecognitionResult.fromJson(jsonDecode(response.body));
    } else {
      throw ApiException(
        'Nesne tanınamadı',
        response.statusCode,
        response.body,
      );
    }
  }

  /// Gerçek zamanlı nesne sınıflandırma (ImageNet)
  Future<ClassificationResult> classifyObject(String base64Image) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/classify-object'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'image': base64Image,
      }),
    );

    if (response.statusCode == 200) {
      return ClassificationResult.fromJson(jsonDecode(response.body));
    } else {
      throw ApiException(
        'Nesne sınıflandırılamadı',
        response.statusCode,
        response.body,
      );
    }
  }

  // ==================== NLP Endpoint'leri ====================

  /// Not analiz et
  Future<AnalysisResult> analyzeNote(String text) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/analyze-note'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'text': text,
      }),
    );

    if (response.statusCode == 200) {
      return AnalysisResult.fromJson(jsonDecode(response.body));
    } else {
      throw ApiException(
        'Not analiz edilemedi',
        response.statusCode,
        response.body,
      );
    }
  }

  // ==================== Nesne CRUD ====================

  /// Tüm nesneleri getir
  Future<List<ObjectModel>> getObjects({int skip = 0, int limit = 100}) async {
    final response = await _client.get(
      Uri.parse('$baseUrl/objects?skip=$skip&limit=$limit'),
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((json) => ObjectModel.fromJson(json)).toList();
    } else {
      throw ApiException(
        'Nesneler getirilemedi',
        response.statusCode,
        response.body,
      );
    }
  }

  /// Belirli nesneyi getir
  Future<ObjectModel> getObject(int objectId) async {
    final response = await _client.get(
      Uri.parse('$baseUrl/objects/$objectId'),
    );

    if (response.statusCode == 200) {
      return ObjectModel.fromJson(jsonDecode(response.body));
    } else if (response.statusCode == 404) {
      throw ApiException('Nesne bulunamadı', 404, response.body);
    } else {
      throw ApiException(
        'Nesne getirilemedi',
        response.statusCode,
        response.body,
      );
    }
  }

  /// Nesne sil
  Future<void> deleteObject(int objectId) async {
    final response = await _client.delete(
      Uri.parse('$baseUrl/objects/$objectId'),
    );

    if (response.statusCode != 200) {
      throw ApiException(
        'Nesne silinemedi',
        response.statusCode,
        response.body,
      );
    }
  }

  /// Favori durumunu değiştir
  Future<bool> toggleFavorite(int objectId) async {
    final response = await _client.patch(
      Uri.parse('$baseUrl/objects/$objectId/favorite'),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['is_favorite'] as bool;
    } else {
      throw ApiException(
        'Favori durumu değiştirilemedi',
        response.statusCode,
        response.body,
      );
    }
  }

  // ==================== Not CRUD ====================

  /// Not oluştur
  Future<NoteModel> createNote({
    required int objectId,
    required String text,
    double? latitude,
    double? longitude,
    String? locationName,
    String? image,
  }) async {
    final body = <String, dynamic>{
      'object_id': objectId,
      'text': text,
    };
    
    if (latitude != null) body['latitude'] = latitude;
    if (longitude != null) body['longitude'] = longitude;
    if (locationName != null) body['location_name'] = locationName;
    if (image != null) body['image'] = image;
    
    final response = await _client.post(
      Uri.parse('$baseUrl/notes'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );

    if (response.statusCode == 200) {
      return NoteModel.fromJson(jsonDecode(response.body));
    } else {
      throw ApiException(
        'Not oluşturulamadı',
        response.statusCode,
        response.body,
      );
    }
  }

  /// Nesneye ait notları getir
  Future<List<NoteModel>> getNotes({int? objectId, String? tag}) async {
    String url = '$baseUrl/notes';
    List<String> params = [];
    
    if (objectId != null) params.add('object_id=$objectId');
    if (tag != null) params.add('tag=$tag');
    
    if (params.isNotEmpty) {
      url += '?${params.join('&')}';
    }

    final response = await _client.get(Uri.parse(url));

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((json) => NoteModel.fromJson(json)).toList();
    } else {
      throw ApiException(
        'Notlar getirilemedi',
        response.statusCode,
        response.body,
      );
    }
  }

  /// Not sil
  Future<void> deleteNote(int noteId) async {
    final response = await _client.delete(
      Uri.parse('$baseUrl/notes/$noteId'),
    );

    if (response.statusCode != 200) {
      throw ApiException(
        'Not silinemedi',
        response.statusCode,
        response.body,
      );
    }
  }

  // ==================== Yardımcı Metodlar ====================

  /// Dispose
  void dispose() {
    _client.close();
  }
}

/// API İstisnası
class ApiException implements Exception {
  final String message;
  final int statusCode;
  final String? body;

  ApiException(this.message, this.statusCode, [this.body]);

  @override
  String toString() {
    return 'ApiException: $message (Status: $statusCode)';
  }
}
