# Nesnelerin Hafızası (Memory of Objects)

## 📌 Proje Hakkında

**Nesnelerin Hafızası**, fiziksel nesneleri kamera ile tanıyabilen, her nesneye özel "dijital parmak izi (embedding)" oluşturan ve bu nesnelere eklenen metin notlarını Doğal Dil İşleme (NLP) ile anlamsal olarak analiz eden bir mobil uygulama prototipidir.

Bu proje, akademik amaçlı geliştirilmiş olup, Bilgisayarlı Görü (Computer Vision) ve Doğal Dil İşleme (NLP) tekniklerinin pratik uygulamasını göstermektedir.

## 🏗️ Mimari

```
┌─────────────────────────────────────────────────────────────┐
│                    FLUTTER MOBİL UYGULAMA                    │
│  ┌─────────────┐ ┌─────────────┐ ┌─────────────┐ ┌────────┐ │
│  │ Nesne Kayıt │ │ Nesne Tanıma│ │  Not Ekleme │ │ Detay  │ │
│  └─────────────┘ └─────────────┘ └─────────────┘ └────────┘ │
└─────────────────────────┬───────────────────────────────────┘
                          │ REST API (HTTP)
                          ▼
┌─────────────────────────────────────────────────────────────┐
│                      FASTAPI BACKEND                         │
│  ┌──────────────────────────────────────────────────────┐   │
│  │                      API Layer                        │   │
│  │  /register-object  /recognize-object  /analyze-note  │   │
│  └──────────────────────────────────────────────────────┘   │
│                          │                                   │
│  ┌──────────────────┐   │   ┌──────────────────┐           │
│  │    CV Module     │◄──┴──►│    NLP Module    │           │
│  │  ┌────────────┐  │       │  ┌────────────┐  │           │
│  │  │  ResNet50  │  │       │  │  Analyzer  │  │           │
│  │  │ Embedding  │  │       │  │   spaCy    │  │           │
│  │  └────────────┘  │       │  └────────────┘  │           │
│  │  ┌────────────┐  │       │  ┌────────────┐  │           │
│  │  │ Similarity │  │       │  │    NER     │  │           │
│  │  │ Calculator │  │       │  │  Tagging   │  │           │
│  │  └────────────┘  │       │  └────────────┘  │           │
│  └──────────────────┘       └──────────────────┘           │
│                          │                                   │
│  ┌──────────────────────────────────────────────────────┐   │
│  │                   Database Layer                      │   │
│  │              SQLite + SQLAlchemy ORM                  │   │
│  └──────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

## 🔧 Teknoloji Stack

### Backend
- **Framework**: FastAPI
- **Database**: SQLite + SQLAlchemy ORM
- **Computer Vision**: PyTorch + ResNet50
- **NLP**: spaCy / Regex tabanlı analiz

### Mobile
- **Framework**: Flutter
- **State Management**: Provider
- **HTTP Client**: http package
- **Image Picker**: image_picker package

## 📂 Dosya Yapısı

```
nesnelerinhafizasi/
├── backend/
│   ├── app/
│   │   ├── __init__.py
│   │   ├── main.py              # FastAPI uygulaması
│   │   ├── api/
│   │   │   ├── __init__.py
│   │   │   └── routes.py        # API endpoint'leri
│   │   ├── cv/
│   │   │   ├── __init__.py
│   │   │   ├── embedding.py     # CNN embedding çıkarımı
│   │   │   └── similarity.py    # Benzerlik hesaplama
│   │   ├── nlp/
│   │   │   ├── __init__.py
│   │   │   └── analyzer.py      # NLP analiz modülü
│   │   └── database/
│   │       ├── __init__.py
│   │       ├── connection.py    # Veritabanı bağlantısı
│   │       ├── models.py        # ORM modelleri
│   │       └── crud.py          # CRUD işlemleri
│   ├── requirements.txt
│   └── run.py                   # Sunucu başlatıcı
├── mobile/
│   ├── lib/
│   │   ├── main.dart
│   │   ├── models/
│   │   │   └── models.dart      # Veri modelleri
│   │   ├── services/
│   │   │   └── api_service.dart # API servisi
│   │   ├── providers/
│   │   │   └── object_provider.dart
│   │   └── screens/
│   │       ├── home_screen.dart
│   │       ├── register_object_screen.dart
│   │       ├── recognize_object_screen.dart
│   │       ├── object_detail_screen.dart
│   │       └── add_note_screen.dart
│   └── pubspec.yaml
└── README.md
```

## 🚀 Kurulum ve Çalıştırma

### Gereksinimler
- Python 3.9+
- Flutter 3.0+
- Android Studio / Xcode (mobil geliştirme için)

### Backend Kurulumu

1. **Sanal ortam oluşturun:**
```bash
cd backend
python -m venv venv

# Windows
venv\Scripts\activate

# Linux/macOS
source venv/bin/activate
```

2. **Bağımlılıkları yükleyin:**
```bash
pip install -r requirements.txt
```

3. **spaCy modelini indirin (opsiyonel):**
```bash
python -m spacy download en_core_web_sm
```

4. **Sunucuyu başlatın:**
```bash
python run.py
```

Sunucu `http://localhost:8000` adresinde çalışacaktır.

API dokümantasyonu: `http://localhost:8000/docs`

### Flutter Kurulumu

1. **Bağımlılıkları yükleyin:**
```bash
cd mobile
flutter pub get
```

2. **Uygulamayı çalıştırın:**
```bash
# Android emulator
flutter run

# Web (geliştirme için)
flutter run -d chrome
```

3. **Backend URL'ini ayarlayın:**

`lib/services/api_service.dart` dosyasında:
```dart
// Android emulator için
static const String baseUrl = 'http://10.0.2.2:8000/api/v1';

// iOS simulator için
static const String baseUrl = 'http://localhost:8000/api/v1';

// Gerçek cihaz için (bilgisayar IP'sini girin)
static const String baseUrl = 'http://192.168.1.X:8000/api/v1';
```

## 📡 API Endpoint'leri

### Bilgisayarlı Görü (CV)

#### POST /api/v1/register-object
Yeni nesne kaydeder.

**Request:**
```json
{
  "name": "Anahtarlık",
  "description": "Mavi renkli anahtarlık",
  "category": "Kişisel",
  "images": ["base64_image_1", "base64_image_2"]
}
```

**Response:**
```json
{
  "id": 1,
  "name": "Anahtarlık",
  "description": "Mavi renkli anahtarlık",
  "category": "Kişisel",
  "image_count": 2,
  "note_count": 0,
  "created_at": "2024-01-01T12:00:00"
}
```

#### POST /api/v1/recognize-object
Görüntüdeki nesneyi tanır.

**Request:**
```json
{
  "image": "base64_encoded_image"
}
```

**Response:**
```json
{
  "found": true,
  "object_id": 1,
  "object_name": "Anahtarlık",
  "similarity_score": 0.92,
  "is_confident_match": true,
  "all_matches": [
    {"object_id": 1, "object_name": "Anahtarlık", "similarity_score": 0.92, "is_match": true},
    {"object_id": 2, "object_name": "Cüzdan", "similarity_score": 0.45, "is_match": false}
  ]
}
```

### Doğal Dil İşleme (NLP)

#### POST /api/v1/analyze-note
Metni analiz eder.

**Request:**
```json
{
  "text": "Yarın saat 14:00'te ilacımı al"
}
```

**Response:**
```json
{
  "original_text": "Yarın saat 14:00'te ilacımı al",
  "tags": ["görev"],
  "entities": [
    {"text": "yarın", "type": "DATE", "start": 0, "end": 5},
    {"text": "14:00", "type": "TIME", "start": 11, "end": 16}
  ],
  "keywords": ["ilacımı", "yarın", "saat"],
  "sentiment": "neutral",
  "confidence": 0.67
}
```

### Nesne CRUD

- `GET /api/v1/objects` - Tüm nesneleri listele
- `GET /api/v1/objects/{id}` - Nesne detayı
- `DELETE /api/v1/objects/{id}` - Nesne sil

### Not CRUD

- `POST /api/v1/notes` - Not oluştur
- `GET /api/v1/notes?object_id={id}` - Nesneye ait notlar
- `DELETE /api/v1/notes/{id}` - Not sil

## 🧠 Teknik Detaylar

### Bilgisayarlı Görü Modülü

1. **Embedding Çıkarımı:**
   - ResNet50 (ImageNet üzerinde önceden eğitilmiş)
   - Son fully-connected katman kaldırılarak 2048 boyutlu özellik vektörü üretilir
   - Vektörler L2 normalize edilir

2. **Benzerlik Hesaplama:**
   - Cosine Similarity kullanılır
   - Eşik değeri: 0.7 (ayarlanabilir)
   - Triplet Loss mantığına uygun: Aynı nesne → yüksek benzerlik, farklı nesneler → düşük benzerlik

3. **Çoklu Görüntü:**
   - Farklı açılardan çekilen fotoğrafların ortalaması alınır
   - Bu sayede daha güvenilir tanıma sağlanır

### Doğal Dil İşleme Modülü

1. **Otomatik Etiketleme:**
   - Kural tabanlı sınıflandırma
   - `görev`: al, yap, git, getir, gönder...
   - `şifre`: şifre, parola, pin, kod, password...
   - `anı`: hatıra, anı, doğum, yıldönümü...

2. **Named Entity Recognition:**
   - Regex tabanlı pattern matching
   - Tarih: 01/02/2024, yarın, pazartesi...
   - Saat: 14:00, saat 9:30, sabah...
   - URL, Email, Telefon

3. **Duygu Analizi:**
   - Anahtar kelime tabanlı basit analiz
   - Pozitif, negatif, nötr sınıflandırma

## 📱 Mobil Uygulama Ekranları

1. **Ana Ekran:** Kayıtlı nesnelerin listesi
2. **Nesne Kayıt:** Kamera ile fotoğraf çekme ve nesne kaydetme
3. **Nesne Tanıma:** Fotoğraf çekip eşleştirme
4. **Nesne Detay:** Nesneye ait notları görüntüleme
5. **Not Ekleme:** NLP analizi ile akıllı not ekleme

## ⚠️ Bilinen Kısıtlamalar

1. CV modeli ilk çalıştırmada uzun süre yüklenebilir
2. spaCy modeli opsiyoneldir, yoksa regex tabanlı analiz kullanılır
3. Gerçek cihazda test için backend URL'inin güncellenmesi gerekir
4. Prototip seviyesinde olup, production için ek optimizasyonlar gerekebilir

## 📄 Lisans

Bu proje akademik amaçlı geliştirilmiştir. MIT Lisansı altında sunulmaktadır.

## 👥 İletişim

Akademik Proje - 2024
