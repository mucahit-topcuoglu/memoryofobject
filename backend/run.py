#!/usr/bin/env python3
"""
Nesnelerin Hafızası - Sunucu Başlatıcı
Memory of Objects - Server Runner

Tek komutla backend'i başlatır.
"""

import uvicorn
import sys
import os

# Proje kök dizinini ekle
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


def main():
    """Ana fonksiyon - Sunucuyu başlatır"""
    print("=" * 50)
    print("🧠 Nesnelerin Hafızası - Backend API")
    print("=" * 50)
    
    uvicorn.run(
        "app.main:app",
        host="0.0.0.0",
        port=8000,
        reload=True,
        log_level="info"
    )


if __name__ == "__main__":
    main()
