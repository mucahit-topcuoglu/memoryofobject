"""
API - Route Tanımları
API - Route Definitions

FastAPI endpoint'leri.
"""

from fastapi import APIRouter, Depends, HTTPException, UploadFile, File, Form
from fastapi.responses import JSONResponse, FileResponse
from sqlalchemy.orm import Session
from typing import List, Optional
from pydantic import BaseModel, Field
import base64
import os
from datetime import datetime
from pathlib import Path

from ..database.connection import get_db
from ..database.crud import ObjectCRUD, NoteCRUD
from ..cv.embedding import get_embedding_extractor
from ..cv.similarity import get_similarity_calculator
from ..cv.classifier import get_classifier
from ..nlp.analyzer import get_nlp_analyzer

# Upload dizini
UPLOAD_DIR = Path(__file__).parent.parent.parent / "uploads" / "objects"
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)

router = APIRouter()


# ==================== Pydantic Modelleri ====================

class ObjectCreate(BaseModel):
    """Nesne oluşturma isteği"""
    name: str = Field(..., min_length=1, max_length=255, description="Nesne adı")
    description: Optional[str] = Field(None, description="Nesne açıklaması")
    category: Optional[str] = Field(None, description="Nesne kategorisi")
    images: List[str] = Field(..., min_items=1, description="Base64 kodlu görüntüler")


class ObjectResponse(BaseModel):
    """Nesne yanıtı"""
    id: int
    name: str
    description: Optional[str]
    category: Optional[str]
    image_count: int
    note_count: int
    is_favorite: bool = False
    created_at: Optional[str]


class RecognizeRequest(BaseModel):
    """Nesne tanıma isteği"""
    image: str = Field(..., description="Base64 kodlu görüntü")


class RecognizeResponse(BaseModel):
    """Nesne tanıma yanıtı"""
    found: bool
    object_id: Optional[int]
    object_name: Optional[str]
    similarity_score: float
    is_confident_match: bool
    all_matches: List[dict]


class NoteCreate(BaseModel):
    """Not oluşturma isteği"""
    object_id: int = Field(..., description="Nesne ID'si")
    text: str = Field(..., min_length=1, description="Not metni")
    latitude: Optional[float] = Field(None, description="Enlem")
    longitude: Optional[float] = Field(None, description="Boylam")
    location_name: Optional[str] = Field(None, description="Konum adı")
    image: Optional[str] = Field(None, description="Base64 kodlu fotoğraf")


class NoteResponse(BaseModel):
    """Not yanıtı"""
    id: int
    object_id: int
    text: str
    tags: List[str]
    entities: List[dict]
    keywords: List[str]
    sentiment: str
    confidence: float
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    location_name: Optional[str] = None
    image_path: Optional[str] = None
    created_at: Optional[str]


class AnalyzeNoteRequest(BaseModel):
    """Not analiz isteği"""
    text: str = Field(..., min_length=1, description="Analiz edilecek metin")


class AnalyzeNoteResponse(BaseModel):
    """Not analiz yanıtı"""
    original_text: str
    tags: List[str]
    entities: List[dict]
    keywords: List[str]
    sentiment: str
    confidence: float


# ==================== CV Endpoint'leri ====================

@router.post("/register-object", response_model=ObjectResponse, tags=["Computer Vision"])
async def register_object(
    request: ObjectCreate,
    db: Session = Depends(get_db)
):
    """
    Yeni nesne kaydeder.
    
    - Çoklu görüntü alır
    - Her görüntüden embedding çıkarır
    - Ortalama embedding hesaplar
    - Fotoğrafları diske kaydeder
    - Veritabanına kaydeder
    """
    try:
        extractor = get_embedding_extractor()
        
        # Base64 görüntülerden embedding çıkar ve fotoğrafları kaydet
        embeddings = []
        image_paths = []
        
        for idx, img_base64 in enumerate(request.images):
            # Data URL formatını temizle
            if "," in img_base64:
                img_base64 = img_base64.split(",")[1]
            
            # Embedding çıkar
            embedding = extractor.extract_from_base64(img_base64)
            embeddings.append(embedding)
            
            # Fotoğrafı kaydet
            timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
            filename = f"{request.name.replace(' ', '_')}_{timestamp}_{idx}.jpg"
            filepath = UPLOAD_DIR / filename
            
            # Base64'ü decode et ve kaydet
            img_data = base64.b64decode(img_base64)
            with open(filepath, "wb") as f:
                f.write(img_data)
            
            # Relative path kaydet
            image_paths.append(f"objects/{filename}")
        
        # Ortalama embedding hesapla
        import numpy as np
        avg_embedding = np.mean(embeddings, axis=0)
        avg_embedding = avg_embedding / np.linalg.norm(avg_embedding)
        
        # Veritabanına kaydet
        db_object = ObjectCRUD.create(
            db=db,
            name=request.name,
            embedding=avg_embedding.tolist(),
            description=request.description,
            category=request.category,
            image_count=len(request.images),
            image_paths=image_paths
        )
        
        return ObjectResponse(
            id=db_object.id,
            name=db_object.name,
            description=db_object.description,
            category=db_object.category,
            image_count=db_object.image_count,
            note_count=0,
            created_at=db_object.created_at.isoformat() if db_object.created_at else None
        )
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Nesne kaydedilemedi: {str(e)}")


@router.post("/recognize-object", response_model=RecognizeResponse, tags=["Computer Vision"])
async def recognize_object(
    request: RecognizeRequest,
    db: Session = Depends(get_db)
):
    """
    Görüntüdeki nesneyi tanır.
    
    - Görüntüden embedding çıkarır
    - Kayıtlı nesnelerle karşılaştırır
    - En yüksek benzerliği döndürür
    """
    try:
        extractor = get_embedding_extractor()
        calculator = get_similarity_calculator()
        
        # Base64'ten embedding çıkar
        img_base64 = request.image
        if "," in img_base64:
            img_base64 = img_base64.split(",")[1]
        
        query_embedding = extractor.extract_from_base64(img_base64)
        
        # Kayıtlı nesneleri getir
        registered_objects = ObjectCRUD.get_all_with_embeddings(db)
        
        if not registered_objects:
            return RecognizeResponse(
                found=False,
                object_id=None,
                object_name=None,
                similarity_score=0.0,
                is_confident_match=False,
                all_matches=[]
            )
        
        # En iyi eşleşmeleri bul
        matches = calculator.find_all_matches(query_embedding, registered_objects, top_k=5)
        
        best_match = matches[0] if matches else None
        
        return RecognizeResponse(
            found=best_match is not None and best_match.is_match,
            object_id=best_match.object_id if best_match else None,
            object_name=best_match.object_name if best_match else None,
            similarity_score=best_match.similarity_score if best_match else 0.0,
            is_confident_match=best_match.is_match if best_match else False,
            all_matches=[
                {
                    "object_id": m.object_id,
                    "object_name": m.object_name,
                    "similarity_score": round(m.similarity_score, 4),
                    "is_match": m.is_match
                }
                for m in matches
            ]
        )
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Nesne tanınamadı: {str(e)}")


@router.post("/classify-object", tags=["Computer Vision"])
async def classify_object(request: RecognizeRequest):
    """
    Görüntüdeki nesneyi COCO dataset sınıfları ile tanır.
    Gerçek zamanlı nesne tanıma için kullanılır.
    
    - YOLOv8 nano modelini kullanır
    - COCO'daki 80 sınıf arasından tahmin yapar (bottle, phone, laptop, cup, etc.)
    - Top-5 tespit döndürür
    """
    try:
        classifier = get_classifier()
        
        if not classifier.available:
            return JSONResponse(
                status_code=503,
                content={"error": "Classifier kullanılamıyor. YOLOv8/PIL yüklü değil."}
            )
        
        # Base64'ten görüntüyü sınıflandır
        img_base64 = request.image
        if "," in img_base64:
            img_base64 = img_base64.split(",")[1]
        
        predictions = classifier.classify_from_base64(img_base64, top_k=5)
        
        # Person filtrele ve %30+ güvenli tahminleri döndür
        filtered_predictions = [
            (class_name, confidence)
            for class_name, confidence in predictions
            if confidence >= 0.30 and class_name.lower() not in ['person']
        ]
        
        return {
            "predictions": [
                {
                    "class_name": class_name,
                    "confidence": round(confidence, 4)
                }
                for class_name, confidence in filtered_predictions
            ]
        }
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Nesne sınıflandırılamadı: {str(e)}")


# ==================== NLP Endpoint'leri ====================

@router.post("/analyze-note", response_model=AnalyzeNoteResponse, tags=["Natural Language Processing"])
async def analyze_note(request: AnalyzeNoteRequest):
    """
    Metni analiz eder.
    
    - Otomatik etiket çıkarır (görev, şifre, anı)
    - Named Entity Recognition uygular
    - Anahtar kelimeleri çıkarır
    - Duygu analizi yapar
    """
    try:
        analyzer = get_nlp_analyzer()
        result = analyzer.analyze(request.text)
        
        return AnalyzeNoteResponse(
            original_text=result.original_text,
            tags=result.tags,
            entities=[
                {
                    "text": e.text,
                    "type": e.type,
                    "start": e.start,
                    "end": e.end
                }
                for e in result.entities
            ],
            keywords=result.keywords,
            sentiment=result.sentiment,
            confidence=result.confidence
        )
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Metin analiz edilemedi: {str(e)}")


# ==================== Nesne CRUD Endpoint'leri ====================

@router.get("/objects", response_model=List[ObjectResponse], tags=["Objects"])
async def get_objects(
    skip: int = 0,
    limit: int = 100,
    db: Session = Depends(get_db)
):
    """Tüm nesneleri listeler."""
    objects = ObjectCRUD.get_all(db, skip=skip, limit=limit)
    return [
        ObjectResponse(
            id=obj.id,
            name=obj.name,
            description=obj.description,
            category=obj.category,
            image_count=obj.image_count,
            note_count=len(obj.notes) if obj.notes else 0,
            created_at=obj.created_at.isoformat() if obj.created_at else None
        )
        for obj in objects
    ]


@router.get("/objects/{object_id}", tags=["Objects"])
async def get_object(
    object_id: int,
    db: Session = Depends(get_db)
):
    """Belirli bir nesneyi getirir."""
    obj = ObjectCRUD.get_by_id(db, object_id)
    if not obj:
        raise HTTPException(status_code=404, detail="Nesne bulunamadı")
    
    return {
        **obj.to_dict(),
        "notes": [note.to_dict() for note in obj.notes]
    }


@router.delete("/objects/{object_id}", tags=["Objects"])
async def delete_object(
    object_id: int,
    db: Session = Depends(get_db)
):
    """Nesneyi siler."""
    success = ObjectCRUD.delete(db, object_id)
    if not success:
        raise HTTPException(status_code=404, detail="Nesne bulunamadı")
    return {"message": "Nesne silindi", "object_id": object_id}


@router.patch("/objects/{object_id}/favorite", tags=["Objects"])
async def toggle_favorite(
    object_id: int,
    db: Session = Depends(get_db)
):
    """Nesnenin favori durumunu değiştirir."""
    obj = ObjectCRUD.get_by_id(db, object_id)
    if not obj:
        raise HTTPException(status_code=404, detail="Nesne bulunamadı")
    
    # Favori durumunu tersine çevir
    obj.is_favorite = not (obj.is_favorite if obj.is_favorite is not None else False)
    db.commit()
    db.refresh(obj)
    
    return {
        "object_id": object_id,
        "is_favorite": obj.is_favorite,
        "message": "Favorilere eklendi" if obj.is_favorite else "Favorilerden çıkarıldı"
    }


# ==================== Not CRUD Endpoint'leri ====================

@router.post("/notes", response_model=NoteResponse, tags=["Notes"])
async def create_note(
    request: NoteCreate,
    db: Session = Depends(get_db)
):
    """
    Yeni not oluşturur.
    
    - Metni NLP ile analiz eder
    - Etiketleri ve entity'leri çıkarır
    - Fotoğraf varsa kaydeder
    - Konum bilgisini kaydeder
    - Veritabanına kaydeder
    """
    # NLP analizi yap
    analyzer = get_nlp_analyzer()
    analysis = analyzer.analyze(request.text)
    
    # Fotoğraf varsa kaydet
    image_path = None
    if request.image:
        img_base64 = request.image
        if "," in img_base64:
            img_base64 = img_base64.split(",")[1]
        
        timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
        filename = f"note_{request.object_id}_{timestamp}.jpg"
        filepath = UPLOAD_DIR / filename
        
        img_data = base64.b64decode(img_base64)
        with open(filepath, "wb") as f:
            f.write(img_data)
        
        image_path = f"objects/{filename}"
    
    # Veritabanına kaydet
    db_note = NoteCRUD.create(
        db=db,
        object_id=request.object_id,
        text=request.text,
        tags=analysis.tags,
        entities=[
            {"text": e.text, "type": e.type, "start": e.start, "end": e.end}
            for e in analysis.entities
        ],
        keywords=analysis.keywords,
        sentiment=analysis.sentiment,
        confidence=analysis.confidence,
        latitude=request.latitude,
        longitude=request.longitude,
        location_name=request.location_name,
        image_path=image_path
    )
    
    if not db_note:
        raise HTTPException(status_code=404, detail="Nesne bulunamadı")
    
    return NoteResponse(
        id=db_note.id,
        object_id=db_note.object_id,
        text=db_note.text,
        tags=db_note.tags or [],
        entities=db_note.entities or [],
        keywords=db_note.keywords or [],
        sentiment=db_note.sentiment,
        confidence=db_note.confidence,
        latitude=db_note.latitude,
        longitude=db_note.longitude,
        location_name=db_note.location_name,
        image_path=db_note.image_path,
        created_at=db_note.created_at.isoformat() if db_note.created_at else None
    )


@router.get("/notes", response_model=List[NoteResponse], tags=["Notes"])
async def get_notes(
    object_id: Optional[int] = None,
    tag: Optional[str] = None,
    skip: int = 0,
    limit: int = 100,
    db: Session = Depends(get_db)
):
    """
    Notları listeler.
    
    - object_id ile filtreleme
    - tag ile filtreleme
    """
    if object_id:
        notes = NoteCRUD.get_by_object(db, object_id)
    elif tag:
        notes = NoteCRUD.get_by_tag(db, tag)
    else:
        notes = NoteCRUD.get_all(db, skip=skip, limit=limit)
    
    return [
        NoteResponse(
            id=note.id,
            object_id=note.object_id,
            text=note.text,
            tags=note.tags or [],
            entities=note.entities or [],
            keywords=note.keywords or [],
            sentiment=note.sentiment,
            confidence=note.confidence,
            created_at=note.created_at.isoformat() if note.created_at else None
        )
        for note in notes
    ]


@router.get("/notes/{note_id}", response_model=NoteResponse, tags=["Notes"])
async def get_note(
    note_id: int,
    db: Session = Depends(get_db)
):
    """Belirli bir notu getirir."""
    note = NoteCRUD.get_by_id(db, note_id)
    if not note:
        raise HTTPException(status_code=404, detail="Not bulunamadı")
    
    return NoteResponse(
        id=note.id,
        object_id=note.object_id,
        text=note.text,
        tags=note.tags or [],
        entities=note.entities or [],
        keywords=note.keywords or [],
        sentiment=note.sentiment,
        confidence=note.confidence,
        created_at=note.created_at.isoformat() if note.created_at else None
    )


# ==================== Fotoğraf Endpoint'leri ====================

@router.get("/images/{image_path:path}", tags=["Images"])
async def get_image(image_path: str):
    """
    Fotoğraf döndürür.
    
    - image_path: objects/filename.jpg formatında
    """
    try:
        full_path = UPLOAD_DIR.parent / image_path
        
        if not full_path.exists():
            raise HTTPException(status_code=404, detail="Fotoğraf bulunamadı")
        
        return FileResponse(full_path)
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Fotoğraf getirilemedi: {str(e)}")


@router.delete("/notes/{note_id}", tags=["Notes"])
async def delete_note(
    note_id: int,
    db: Session = Depends(get_db)
):
    """Notu siler."""
    success = NoteCRUD.delete(db, note_id)
    if not success:
        raise HTTPException(status_code=404, detail="Not bulunamadı")
    return {"message": "Not silindi", "note_id": note_id}


# ==================== Sağlık Kontrolü ====================

@router.get("/health", tags=["System"])
async def health_check():
    """API sağlık kontrolü."""
    return {
        "status": "healthy",
        "message": "Nesnelerin Hafızası API çalışıyor",
        "version": "1.0.0"
    }
