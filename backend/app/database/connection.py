"""
Veritabanı - Bağlantı Modülü
Database - Connection Module

SQLite bağlantısı ve session yönetimi.
"""

from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, Session
from sqlalchemy.ext.declarative import declarative_base
from typing import Generator
import os

# Veritabanı yolu
DATABASE_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DATABASE_PATH = os.path.join(DATABASE_DIR, "memory_of_objects.db")
DATABASE_URL = f"sqlite:///{DATABASE_PATH}"

# Engine oluştur
engine = create_engine(
    DATABASE_URL,
    connect_args={"check_same_thread": False},  # SQLite için gerekli
    echo=False  # SQL sorgularını logla (debug için True yapılabilir)
)

# Session factory
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

# Base class
Base = declarative_base()


def get_db() -> Generator[Session, None, None]:
    """
    Veritabanı session'ı döndüren dependency.
    FastAPI dependency injection ile kullanılır.
    """
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def init_db():
    """
    Veritabanı tablolarını oluşturur.
    """
    from .models import Base
    Base.metadata.create_all(bind=engine)
    print(f"Veritabanı oluşturuldu: {DATABASE_PATH}")
