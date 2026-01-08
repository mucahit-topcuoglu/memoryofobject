import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/api_service.dart';

/// Nesne State Provider
/// Uygulama genelinde nesne state'ini yönetir
class ObjectProvider extends ChangeNotifier {
  final ApiService _apiService;
  
  List<ObjectModel> _objects = [];
  ObjectModel? _selectedObject;
  bool _isLoading = false;
  String? _error;

  ObjectProvider(this._apiService);

  // Getters
  List<ObjectModel> get objects => _objects;
  ObjectModel? get selectedObject => _selectedObject;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasError => _error != null;

  /// Tüm nesneleri yükle
  Future<void> loadObjects() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _objects = await _apiService.getObjects();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Belirli nesneyi yükle
  Future<void> loadObject(int objectId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _selectedObject = await _apiService.getObject(objectId);
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Nesne kaydet
  Future<ObjectModel?> registerObject({
    required String name,
    required List<String> base64Images,
    String? description,
    String? category,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final newObject = await _apiService.registerObject(
        name: name,
        base64Images: base64Images,
        description: description,
        category: category,
      );
      _objects.insert(0, newObject);
      notifyListeners();
      return newObject;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Nesne tanı
  Future<RecognitionResult?> recognizeObject(String base64Image) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      return await _apiService.recognizeObject(base64Image);
    } catch (e) {
      _error = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Not ekle
  Future<NoteModel?> addNote({
    required int objectId,
    required String text,
    double? latitude,
    double? longitude,
    String? locationName,
    String? image,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final note = await _apiService.createNote(
        objectId: objectId,
        text: text,
        latitude: latitude,
        longitude: longitude,
        locationName: locationName,
        image: image,
      );
      
      // Seçili nesneyi güncelle
      if (_selectedObject?.id == objectId) {
        await loadObject(objectId);
      }
      
      return note;
    } catch (e) {
      _error = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Nesne sil
  Future<bool> deleteObject(int objectId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _apiService.deleteObject(objectId);
      _objects.removeWhere((obj) => obj.id == objectId);
      if (_selectedObject?.id == objectId) {
        _selectedObject = null;
      }
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Favori durumunu değiştir
  Future<bool> toggleFavorite(int objectId) async {
    try {
      final isFavorite = await _apiService.toggleFavorite(objectId);
      
      // Liste içindeki nesneyi güncelle
      final index = _objects.indexWhere((obj) => obj.id == objectId);
      if (index != -1) {
        final updatedObject = ObjectModel(
          id: _objects[index].id,
          name: _objects[index].name,
          description: _objects[index].description,
          category: _objects[index].category,
          imageCount: _objects[index].imageCount,
          noteCount: _objects[index].noteCount,
          isFavorite: isFavorite,
          createdAt: _objects[index].createdAt,
          imagePaths: _objects[index].imagePaths,
        );
        _objects[index] = updatedObject;
      }
      
      // Seçili nesneyi güncelle
      if (_selectedObject?.id == objectId) {
        _selectedObject = ObjectModel(
          id: _selectedObject!.id,
          name: _selectedObject!.name,
          description: _selectedObject!.description,
          category: _selectedObject!.category,
          imageCount: _selectedObject!.imageCount,
          noteCount: _selectedObject!.noteCount,
          isFavorite: isFavorite,
          createdAt: _selectedObject!.createdAt,
          notes: _selectedObject!.notes,
          imagePaths: _selectedObject!.imagePaths,
        );
      }
      
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Not sil
  Future<bool> deleteNote(int noteId) async {
    try {
      await _apiService.deleteNote(noteId);
      
      // Seçili nesneyi güncelle
      if (_selectedObject != null) {
        await loadObject(_selectedObject!.id);
      }
      
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Hatayı temizle
  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Seçili nesneyi temizle
  void clearSelectedObject() {
    _selectedObject = null;
    notifyListeners();
  }
}
