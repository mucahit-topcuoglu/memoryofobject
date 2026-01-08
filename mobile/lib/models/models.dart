import 'dart:ui';

/// Nesne modeli
class ObjectModel {
  final int id;
  final String name;
  final String? description;
  final String? category;
  final int imageCount;
  final int noteCount;
  final bool isFavorite;
  final DateTime? createdAt;
  final List<NoteModel>? notes;
  final List<String> imagePaths;

  ObjectModel({
    required this.id,
    required this.name,
    this.description,
    this.category,
    this.imageCount = 1,
    this.noteCount = 0,
    this.isFavorite = false,
    this.createdAt,
    this.notes,
    this.imagePaths = const [],
  });

  factory ObjectModel.fromJson(Map<String, dynamic> json) {
    return ObjectModel(
      id: json['id'] as int,
      name: json['name'] as String,
      description: json['description'] as String?,
      category: json['category'] as String?,
      imageCount: json['image_count'] as int? ?? 1,
      noteCount: json['note_count'] as int? ?? 0,
      isFavorite: json['is_favorite'] as bool? ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
      notes: json['notes'] != null
          ? (json['notes'] as List)
              .map((n) => NoteModel.fromJson(n as Map<String, dynamic>))
              .toList()
          : null,
      imagePaths: json['image_paths'] != null
          ? (json['image_paths'] as List).map((e) => e.toString()).toList()
          : [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'category': category,
      'image_count': imageCount,
      'note_count': noteCount,
      'is_favorite': isFavorite,
      'created_at': createdAt?.toIso8601String(),
      'image_paths': imagePaths,
    };
  }
  
  /// İlk fotoğrafın URL'sini döndürür
  String? get firstImageUrl {
    if (imagePaths.isEmpty) return null;
    return 'http://localhost:8000/api/v1/images/${imagePaths.first}';
  }
}

/// Not modeli
class NoteModel {
  final int id;
  final int objectId;
  final String text;
  final List<String> tags;
  final List<EntityModel> entities;
  final List<String> keywords;
  final String sentiment;
  final double confidence;
  final double? latitude;
  final double? longitude;
  final String? locationName;
  final String? imagePath;
  final DateTime? createdAt;

  NoteModel({
    required this.id,
    required this.objectId,
    required this.text,
    this.tags = const [],
    this.entities = const [],
    this.keywords = const [],
    this.sentiment = 'neutral',
    this.confidence = 0.0,
    this.latitude,
    this.longitude,
    this.locationName,
    this.imagePath,
    this.createdAt,
  });

  factory NoteModel.fromJson(Map<String, dynamic> json) {
    return NoteModel(
      id: json['id'] as int,
      objectId: json['object_id'] as int,
      text: json['text'] as String,
      tags: (json['tags'] as List?)?.map((t) => t as String).toList() ?? [],
      entities: (json['entities'] as List?)
              ?.map((e) => EntityModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      keywords:
          (json['keywords'] as List?)?.map((k) => k as String).toList() ?? [],
      sentiment: json['sentiment'] as String? ?? 'neutral',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      locationName: json['location_name'] as String?,
      imagePath: json['image_path'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'object_id': objectId,
      'text': text,
      'tags': tags,
      'entities': entities.map((e) => e.toJson()).toList(),
      'keywords': keywords,
      'sentiment': sentiment,
      'confidence': confidence,
      'latitude': latitude,
      'longitude': longitude,
      'location_name': locationName,
      'image_path': imagePath,
      'created_at': createdAt?.toIso8601String(),
    };
  }
  
  /// Konum bilgisi var mı?
  bool get hasLocation => latitude != null && longitude != null;
  
  /// Fotoğraf URL'i
  String? get imageUrl {
    if (imagePath == null) return null;
    return 'http://localhost:8000/api/v1/images/$imagePath';
  }

  /// Etiket rengini döndürür
  Color getTagColor(String tag) {
    switch (tag.toLowerCase()) {
      case 'görev':
        return const Color(0xFF4CAF50); // Yeşil
      case 'şifre':
        return const Color(0xFFF44336); // Kırmızı
      case 'anı':
        return const Color(0xFF2196F3); // Mavi
      default:
        return const Color(0xFF9E9E9E); // Gri
    }
  }
}

/// Entity modeli
class EntityModel {
  final String text;
  final String type;
  final int start;
  final int end;

  EntityModel({
    required this.text,
    required this.type,
    required this.start,
    required this.end,
  });

  factory EntityModel.fromJson(Map<String, dynamic> json) {
    return EntityModel(
      text: json['text'] as String,
      type: json['type'] as String,
      start: json['start'] as int,
      end: json['end'] as int,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'text': text,
      'type': type,
      'start': start,
      'end': end,
    };
  }

  /// Entity tipi ikonunu döndürür
  String get icon {
    switch (type.toUpperCase()) {
      case 'DATE':
        return '📅';
      case 'TIME':
        return '⏰';
      case 'URL':
        return '🔗';
      case 'EMAIL':
        return '📧';
      case 'PHONE':
        return '📞';
      case 'PERSON':
        return '👤';
      case 'LOCATION':
        return '📍';
      case 'ORGANIZATION':
        return '🏢';
      default:
        return '📌';
    }
  }
}

/// Tanıma sonucu modeli
class RecognitionResult {
  final bool found;
  final int? objectId;
  final String? objectName;
  final double similarityScore;
  final bool isConfidentMatch;
  final List<MatchResult> allMatches;

  RecognitionResult({
    required this.found,
    this.objectId,
    this.objectName,
    required this.similarityScore,
    required this.isConfidentMatch,
    this.allMatches = const [],
  });

  factory RecognitionResult.fromJson(Map<String, dynamic> json) {
    return RecognitionResult(
      found: json['found'] as bool,
      objectId: json['object_id'] as int?,
      objectName: json['object_name'] as String?,
      similarityScore: (json['similarity_score'] as num).toDouble(),
      isConfidentMatch: json['is_confident_match'] as bool,
      allMatches: (json['all_matches'] as List?)
              ?.map((m) => MatchResult.fromJson(m as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

/// Eşleşme sonucu
class MatchResult {
  final int objectId;
  final String objectName;
  final double similarityScore;
  final bool isMatch;

  MatchResult({
    required this.objectId,
    required this.objectName,
    required this.similarityScore,
    required this.isMatch,
  });

  factory MatchResult.fromJson(Map<String, dynamic> json) {
    return MatchResult(
      objectId: json['object_id'] as int,
      objectName: json['object_name'] as String,
      similarityScore: (json['similarity_score'] as num).toDouble(),
      isMatch: json['is_match'] as bool,
    );
  }
}

/// NLP analiz sonucu
class AnalysisResult {
  final String originalText;
  final List<String> tags;
  final List<EntityModel> entities;
  final List<String> keywords;
  final String sentiment;
  final double confidence;

  AnalysisResult({
    required this.originalText,
    this.tags = const [],
    this.entities = const [],
    this.keywords = const [],
    this.sentiment = 'neutral',
    this.confidence = 0.0,
  });

  factory AnalysisResult.fromJson(Map<String, dynamic> json) {
    return AnalysisResult(
      originalText: json['original_text'] as String,
      tags: (json['tags'] as List?)?.map((t) => t as String).toList() ?? [],
      entities: (json['entities'] as List?)
              ?.map((e) => EntityModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      keywords:
          (json['keywords'] as List?)?.map((k) => k as String).toList() ?? [],
      sentiment: json['sentiment'] as String? ?? 'neutral',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

/// ImageNet sınıflandırma tahmin modeli
class Prediction {
  final String className;
  final double confidence;

  Prediction({
    required this.className,
    required this.confidence,
  });

  factory Prediction.fromJson(Map<String, dynamic> json) {
    return Prediction(
      className: json['class_name'] as String,
      confidence: (json['confidence'] as num).toDouble(),
    );
  }
}

/// Sınıflandırma sonucu
class ClassificationResult {
  final List<Prediction> predictions;

  ClassificationResult({
    required this.predictions,
  });

  factory ClassificationResult.fromJson(Map<String, dynamic> json) {
    return ClassificationResult(
      predictions: (json['predictions'] as List)
          .map((p) => Prediction.fromJson(p as Map<String, dynamic>))
          .toList(),
    );
  }
}
