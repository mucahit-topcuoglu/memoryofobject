"""
Bilgisayarlı Görü - Nesne Sınıflandırıcı
Computer Vision - Object Classifier

YOLOv8 ile COCO dataset üzerinde gerçek zamanlı nesne tespiti.
80 günlük nesne sınıfı (araba, telefon, şişe, bardak, klavye, fare, laptop vb.)
Multi-scale detection - uzaklık/yakınlık fark etmez.
"""

import numpy as np
from typing import List, Tuple, Optional
import io
import base64
from pathlib import Path

# YOLOv8'i opsiyonel olarak import et
YOLO_AVAILABLE = False
try:
    from ultralytics import YOLO
    YOLO_AVAILABLE = True
except ImportError:
    print("Ultralytics YOLOv8 yüklü değil. Classifier kullanılamayacak.")

try:
    from PIL import Image
    PIL_AVAILABLE = True
except ImportError:
    PIL_AVAILABLE = False


class ObjectClassifier:
    """
    YOLOv8 ile COCO dataset üzerinde gerçek zamanlı nesne tespiti.
    80 günlük nesne sınıfı: bicycle, car, motorcycle, bottle, cup, 
    keyboard, mouse, laptop, cell phone, book, clock, vase, scissors vb.
    """
    
    _instance = None
    
    def __new__(cls):
        if cls._instance is None:
            cls._instance = super().__new__(cls)
            cls._instance._initialized = False
        return cls._instance
    
    def __init__(self):
        if self._initialized:
            return
        
        if not YOLO_AVAILABLE or not PIL_AVAILABLE:
            print("YOLOv8 veya PIL yüklü değil. Classifier devre dışı.")
            self.available = False
            self._initialized = True
            return
        
        self.model = self._load_model()
        self.available = True
        self._initialized = True
        print(f"ObjectClassifier hazır (YOLOv8n COCO - 80 sınıf)")
    
    def _load_model(self):
        """YOLOv8 nano modelini yükle (hızlı + doğru)."""
        # YOLOv8n: En hızlı model, gerçek zamanlı için ideal
        model = YOLO('yolov8n.pt')  # Otomatik indirir
        return model
    
    def classify_image(self, image: Image.Image, top_k: int = 5) -> List[Tuple[str, float]]:
        """
        Görüntüdeki nesneleri tespit eder (multi-scale).
        
        Args:
            image: PIL Image
            top_k: En yüksek kaç tespit döndürülecek
            
        Returns:
            List of (class_name, confidence) tuples
        """
        if not self.available:
            return [("Classifier kullanılamıyor", 0.0)]
        
        # Görüntüyü RGB'ye çevir
        if image.mode != "RGB":
            image = image.convert("RGB")
        
        # YOLOv8 inference (multi-scale, auto-augmentation)
        # conf=0.25: Minimum %25 güven eşiği
        # iou=0.45: Non-max suppression için
        # max_det=10: Maksimum 10 tespit
        results = self.model.predict(
            source=image,
            conf=0.25,
            iou=0.45,
            max_det=10,
            verbose=False
        )
        
        # Sonuçları parse et
        detections = []
        if results and len(results) > 0:
            result = results[0]
            if result.boxes is not None and len(result.boxes) > 0:
                boxes = result.boxes
                
                for i in range(len(boxes)):
                    conf = float(boxes.conf[i])
                    cls_id = int(boxes.cls[i])
                    class_name = result.names[cls_id]
                    
                    detections.append((class_name, conf))
        
        # Güven skoruna göre sırala ve top_k al
        detections.sort(key=lambda x: x[1], reverse=True)
        return detections[:top_k] if detections else [("Nesne bulunamadı", 0.0)]
    
    def classify_from_bytes(self, image_bytes: bytes, top_k: int = 5) -> List[Tuple[str, float]]:
        """Bytes'tan görüntü sınıflandır."""
        if not self.available or not PIL_AVAILABLE:
            return [("Classifier kullanılamıyor", 0.0)]
        
        image = Image.open(io.BytesIO(image_bytes))
        return self.classify_image(image, top_k)
    
    def classify_from_base64(self, base64_string: str, top_k: int = 5) -> List[Tuple[str, float]]:
        """Base64'ten görüntü sınıflandır."""
        if not self.available:
            return [("Classifier kullanılamıyor", 0.0)]
        
        image_bytes = base64.b64decode(base64_string)
        return self.classify_from_bytes(image_bytes, top_k)


# Global singleton instance
_classifier = None

def get_classifier() -> ObjectClassifier:
    """Classifier singleton instance'ı döndürür."""
    global _classifier
    if _classifier is None:
        _classifier = ObjectClassifier()
    return _classifier
