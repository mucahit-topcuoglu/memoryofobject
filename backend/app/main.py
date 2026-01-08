"""
Nesnelerin Hafızası - Ana Uygulama
Memory of Objects - Main Application

FastAPI ana uygulama dosyası.
"""

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from contextlib import asynccontextmanager
import uvicorn

from .api.routes import router
from .database.connection import init_db, engine
from .database.models import Base


@asynccontextmanager
async def lifespan(app: FastAPI):
    """
    Uygulama yaşam döngüsü yönetimi.
    Başlangıçta veritabanını oluşturur.
    """
    # Startup
    print("🚀 Nesnelerin Hafızası API başlatılıyor...")
    
    # Veritabanı tablolarını oluştur
    Base.metadata.create_all(bind=engine)
    print("✅ Veritabanı tabloları hazır")
    
    # CV ve NLP modüllerini önceden yükle
    try:
        from .cv.embedding import get_embedding_extractor
        print("⏳ CV modeli yükleniyor (ilk seferde uzun sürebilir)...")
        get_embedding_extractor()
        print("✅ CV modeli yüklendi")
    except Exception as e:
        print(f"⚠️ CV modeli yüklenemedi: {e}")
    
    try:
        from .nlp.analyzer import get_nlp_analyzer
        get_nlp_analyzer()
        print("✅ NLP modülü yüklendi")
    except Exception as e:
        print(f"⚠️ NLP modülü yüklenemedi: {e}")
    
    print("✅ API hazır!")
    print("📖 API Dokümantasyonu: http://localhost:8000/docs")
    
    yield
    
    # Shutdown
    print("👋 API kapatılıyor...")


# FastAPI uygulaması
app = FastAPI(
    title="Nesnelerin Hafızası API",
    description="""
    ## Memory of Objects - Akademik Proje
    
    Fiziksel nesneleri kamera ile tanıyan ve notları akıllı hale getiren API.
    
    ### Özellikler:
    
    * **Bilgisayarlı Görü (CV)**: Nesneye özel embedding çıkarımı ve benzerlik eşleştirme
    * **Doğal Dil İşleme (NLP)**: Otomatik etiketleme ve varlık tanıma
    * **REST API**: İstemci-sunucu mimarisi
    
    ### Modüller:
    
    1. **Computer Vision**: ResNet50 tabanlı embedding çıkarımı
    2. **NLP**: Etiket ve entity çıkarımı
    3. **Database**: SQLite ile veri saklama
    """,
    version="1.0.0",
    contact={
        "name": "Akademik Proje",
        "email": "project@example.com"
    },
    license_info={
        "name": "MIT License"
    },
    lifespan=lifespan
)

# CORS middleware - Flutter uygulaması için gerekli
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # Geliştirme için tüm originlere izin ver
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Router'ı ekle
app.include_router(router, prefix="/api/v1")


# Root endpoint
@app.get("/")
async def root():
    """Ana sayfa - API bilgisi"""
    return {
        "name": "Nesnelerin Hafızası API",
        "version": "1.0.0",
        "description": "Memory of Objects - Akademik Proje",
        "documentation": "/docs",
        "health": "/api/v1/health"
    }


if __name__ == "__main__":
    uvicorn.run(
        "app.main:app",
        host="0.0.0.0",
        port=8000,
        reload=True
    )
