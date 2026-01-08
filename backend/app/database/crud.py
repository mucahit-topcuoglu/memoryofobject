"""
Veritabanı - CRUD İşlemleri
Database - CRUD Operations

Create, Read, Update, Delete işlemleri.
"""

from sqlalchemy.orm import Session
from sqlalchemy import desc
from typing import List, Optional, Dict, Any
from .models import ObjectModel, NoteModel
import json


class ObjectCRUD:
    """Nesne CRUD işlemleri"""
    
    @staticmethod
    def create(
        db: Session,
        name: str,
        embedding: List[float],
        description: Optional[str] = None,
        category: Optional[str] = None,
        image_count: int = 1,
        image_paths: Optional[List[str]] = None
    ) -> ObjectModel:
        """
        Yeni nesne oluşturur.
        """
        db_object = ObjectModel(
            name=name,
            description=description,
            embedding=embedding,
            embedding_dim=len(embedding),
            category=category,
            image_count=image_count,
            image_paths=image_paths or []
        )
        db.add(db_object)
        db.commit()
        db.refresh(db_object)
        return db_object
    
    @staticmethod
    def get_by_id(db: Session, object_id: int) -> Optional[ObjectModel]:
        """
        ID'ye göre nesne getirir.
        """
        return db.query(ObjectModel).filter(ObjectModel.id == object_id).first()
    
    @staticmethod
    def get_all(db: Session, skip: int = 0, limit: int = 100) -> List[ObjectModel]:
        """
        Tüm nesneleri getirir.
        """
        return db.query(ObjectModel).order_by(desc(ObjectModel.created_at)).offset(skip).limit(limit).all()
    
    @staticmethod
    def get_all_with_embeddings(db: Session) -> List[Dict[str, Any]]:
        """
        Tüm nesneleri embedding'leriyle birlikte getirir.
        Benzerlik karşılaştırması için kullanılır.
        """
        objects = db.query(ObjectModel).all()
        return [
            {
                "id": obj.id,
                "name": obj.name,
                "embedding": obj.embedding
            }
            for obj in objects
        ]
    
    @staticmethod
    def update(
        db: Session,
        object_id: int,
        name: Optional[str] = None,
        description: Optional[str] = None,
        category: Optional[str] = None,
        embedding: Optional[List[float]] = None
    ) -> Optional[ObjectModel]:
        """
        Nesneyi günceller.
        """
        db_object = ObjectCRUD.get_by_id(db, object_id)
        if not db_object:
            return None
        
        if name is not None:
            db_object.name = name
        if description is not None:
            db_object.description = description
        if category is not None:
            db_object.category = category
        if embedding is not None:
            db_object.embedding = embedding
            db_object.embedding_dim = len(embedding)
        
        db.commit()
        db.refresh(db_object)
        return db_object
    
    @staticmethod
    def delete(db: Session, object_id: int) -> bool:
        """
        Nesneyi siler.
        """
        db_object = ObjectCRUD.get_by_id(db, object_id)
        if not db_object:
            return False
        
        db.delete(db_object)
        db.commit()
        return True
    
    @staticmethod
    def search_by_name(db: Session, name: str) -> List[ObjectModel]:
        """
        İsme göre nesne arar.
        """
        return db.query(ObjectModel).filter(
            ObjectModel.name.ilike(f"%{name}%")
        ).all()


class NoteCRUD:
    """Not CRUD işlemleri"""
    
    @staticmethod
    def create(
        db: Session,
        object_id: int,
        text: str,
        tags: List[str] = None,
        entities: List[Dict] = None,
        keywords: List[str] = None,
        sentiment: str = "neutral",
        confidence: float = 0.0,
        latitude: float = None,
        longitude: float = None,
        location_name: str = None,
        image_path: str = None
    ) -> Optional[NoteModel]:
        """
        Yeni not oluşturur.
        """
        # Nesnenin var olduğunu kontrol et
        obj = ObjectCRUD.get_by_id(db, object_id)
        if not obj:
            return None
        
        db_note = NoteModel(
            object_id=object_id,
            text=text,
            tags=tags or [],
            entities=entities or [],
            keywords=keywords or [],
            sentiment=sentiment,
            confidence=confidence,
            latitude=latitude,
            longitude=longitude,
            location_name=location_name,
            image_path=image_path
        )
        db.add(db_note)
        db.commit()
        db.refresh(db_note)
        return db_note
    
    @staticmethod
    def get_by_id(db: Session, note_id: int) -> Optional[NoteModel]:
        """
        ID'ye göre not getirir.
        """
        return db.query(NoteModel).filter(NoteModel.id == note_id).first()
    
    @staticmethod
    def get_by_object(db: Session, object_id: int) -> List[NoteModel]:
        """
        Nesneye ait tüm notları getirir.
        """
        return db.query(NoteModel).filter(
            NoteModel.object_id == object_id
        ).order_by(desc(NoteModel.created_at)).all()
    
    @staticmethod
    def get_all(db: Session, skip: int = 0, limit: int = 100) -> List[NoteModel]:
        """
        Tüm notları getirir.
        """
        return db.query(NoteModel).order_by(desc(NoteModel.created_at)).offset(skip).limit(limit).all()
    
    @staticmethod
    def get_by_tag(db: Session, tag: str) -> List[NoteModel]:
        """
        Etikete göre notları getirir.
        """
        # JSON içinde arama (SQLite için)
        notes = db.query(NoteModel).all()
        return [note for note in notes if tag in (note.tags or [])]
    
    @staticmethod
    def update(
        db: Session,
        note_id: int,
        text: Optional[str] = None,
        tags: Optional[List[str]] = None,
        entities: Optional[List[Dict]] = None,
        keywords: Optional[List[str]] = None,
        sentiment: Optional[str] = None,
        confidence: Optional[float] = None
    ) -> Optional[NoteModel]:
        """
        Notu günceller.
        """
        db_note = NoteCRUD.get_by_id(db, note_id)
        if not db_note:
            return None
        
        if text is not None:
            db_note.text = text
        if tags is not None:
            db_note.tags = tags
        if entities is not None:
            db_note.entities = entities
        if keywords is not None:
            db_note.keywords = keywords
        if sentiment is not None:
            db_note.sentiment = sentiment
        if confidence is not None:
            db_note.confidence = confidence
        
        db.commit()
        db.refresh(db_note)
        return db_note
    
    @staticmethod
    def delete(db: Session, note_id: int) -> bool:
        """
        Notu siler.
        """
        db_note = NoteCRUD.get_by_id(db, note_id)
        if not db_note:
            return False
        
        db.delete(db_note)
        db.commit()
        return True
