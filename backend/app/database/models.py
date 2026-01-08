"""
Veritabanı - Model Tanımları
Database - Model Definitions

SQLAlchemy ORM modelleri.
"""

from sqlalchemy import Column, Integer, String, Text, DateTime, ForeignKey, JSON, Float, Boolean
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from .connection import Base
from datetime import datetime


class ObjectModel(Base):
    """
    Nesne tablosu.
    Her kayıtlı nesne için bir kayıt tutar.
    """
    __tablename__ = "objects"
    
    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    name = Column(String(255), nullable=False, index=True)
    description = Column(Text, nullable=True)
    
    # Embedding vektörü (JSON olarak saklanır)
    embedding = Column(JSON, nullable=False)
    embedding_dim = Column(Integer, default=2048)
    
    # Fotoğraf yolları (JSON array)
    image_paths = Column(JSON, default=list, nullable=True)
    
    # Metadata
    category = Column(String(100), nullable=True)
    image_count = Column(Integer, default=1)
    is_favorite = Column(Boolean, default=False, nullable=False)
    
    # Zaman damgaları
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())
    
    # İlişkiler
    notes = relationship("NoteModel", back_populates="object", cascade="all, delete-orphan")
    
    def __repr__(self):
        return f"<Object(id={self.id}, name='{self.name}')>"
    
    def to_dict(self):
        return {
            "id": self.id,
            "name": self.name,
            "description": self.description,
            "category": self.category,
            "image_count": self.image_count,
            "image_paths": self.image_paths or [],
            "is_favorite": self.is_favorite if self.is_favorite is not None else False,
            "created_at": self.created_at.isoformat() if self.created_at else None,
            "updated_at": self.updated_at.isoformat() if self.updated_at else None,
            "note_count": len(self.notes) if self.notes else 0
        }


class NoteModel(Base):
    """
    Not tablosu.
    Nesnelere eklenen notları saklar.
    """
    __tablename__ = "notes"
    
    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    object_id = Column(Integer, ForeignKey("objects.id"), nullable=False)
    
    # Not içeriği
    text = Column(Text, nullable=False)
    
    # NLP analiz sonuçları (JSON olarak saklanır)
    tags = Column(JSON, default=list)  # ["görev", "şifre", "anı"]
    entities = Column(JSON, default=list)  # [{"text": "...", "type": "DATE", ...}]
    keywords = Column(JSON, default=list)
    sentiment = Column(String(20), default="neutral")
    confidence = Column(Float, default=0.0)
    
    # Konum bilgisi
    latitude = Column(Float, nullable=True)
    longitude = Column(Float, nullable=True)
    location_name = Column(String(255), nullable=True)
    
    # Fotoğraf yolu (not eklerken çekilen fotoğraf)
    image_path = Column(String(500), nullable=True)
    
    # Zaman damgaları
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())
    
    # İlişkiler
    object = relationship("ObjectModel", back_populates="notes")
    
    def __repr__(self):
        return f"<Note(id={self.id}, object_id={self.object_id})>"
    
    def to_dict(self):
        return {
            "id": self.id,
            "object_id": self.object_id,
            "text": self.text,
            "tags": self.tags or [],
            "entities": self.entities or [],
            "keywords": self.keywords or [],
            "sentiment": self.sentiment,
            "confidence": self.confidence,
            "latitude": self.latitude,
            "longitude": self.longitude,
            "location_name": self.location_name,
            "image_path": self.image_path,
            "created_at": self.created_at.isoformat() if self.created_at else None,
            "updated_at": self.updated_at.isoformat() if self.updated_at else None
        }
