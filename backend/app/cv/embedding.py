"""
Bilgisayarlı Görü - Embedding Çıkarım Modülü
Computer Vision - Embedding Extraction Module

Bu modül, ResNet50 kullanarak nesnelerden özellik vektörleri (embedding) çıkarır.
Instance-level nesne tanıma için kullanılır.

NOT: PyTorch kurulu değilse, basit bir hash tabanlı embedding üretilir.
"""

import numpy as np
from typing import List, Union
import io
import base64
import hashlib

# PyTorch'u opsiyonel olarak import et
TORCH_AVAILABLE = False
try:
    import torch
    import torch.nn as nn
    from torchvision import models, transforms
    TORCH_AVAILABLE = True
except ImportError:
    print("PyTorch yüklü değil. Basit embedding yöntemi kullanılacak.")

try:
    from PIL import Image
    PIL_AVAILABLE = True
except ImportError:
    PIL_AVAILABLE = False
    print("Pillow yüklü değil.")


class SimpleEmbeddingExtractor:
    """
    PyTorch olmadan basit embedding çıkarımı.
    Görüntü hash'i ve istatistiklerine dayalı özellik vektörü üretir.
    Demo amaçlıdır.
    """
    
    def __init__(self, embedding_dim: int = 512):
        self.embedding_dim = embedding_dim
    
    def extract_from_image(self, image) -> np.ndarray:
        """Görüntüden basit embedding çıkarır."""
        if not PIL_AVAILABLE:
            # Rastgele embedding üret
            np.random.seed(hash(str(image)) % (2**32))
            embedding = np.random.randn(self.embedding_dim).astype(np.float32)
            embedding = embedding / np.linalg.norm(embedding)
            return embedding
        
        # Görüntüyü küçük boyuta indir
        img_resized = image.resize((64, 64))
        
        # RGB'ye çevir
        if img_resized.mode != "RGB":
            img_resized = img_resized.convert("RGB")
        
        # Piksel değerlerini al
        pixels = np.array(img_resized).flatten().astype(np.float32)
        
        # İstatistikler hesapla
        features = []
        
        # Renk kanalları ortalamaları ve standart sapmaları
        for channel in range(3):
            channel_data = np.array(img_resized)[:, :, channel].flatten()
            features.extend([
                np.mean(channel_data),
                np.std(channel_data),
                np.min(channel_data),
                np.max(channel_data),
                np.median(channel_data)
            ])
        
        # Histogram özellikleri
        for channel in range(3):
            channel_data = np.array(img_resized)[:, :, channel].flatten()
            hist, _ = np.histogram(channel_data, bins=32, range=(0, 256))
            features.extend(hist.astype(np.float32) / hist.sum())
        
        # Hash tabanlı ek özellikler
        img_bytes = img_resized.tobytes()
        hash_digest = hashlib.sha256(img_bytes).digest()
        hash_features = [float(b) / 255.0 for b in hash_digest]
        features.extend(hash_features)
        
        # Boyutu embedding_dim'e tamamla
        features = np.array(features, dtype=np.float32)
        
        if len(features) < self.embedding_dim:
            # Padding ekle
            padding = np.zeros(self.embedding_dim - len(features), dtype=np.float32)
            features = np.concatenate([features, padding])
        else:
            features = features[:self.embedding_dim]
        
        # Normalize et
        embedding = features / (np.linalg.norm(features) + 1e-8)
        
        return embedding
    
    def extract_from_bytes(self, image_bytes: bytes) -> np.ndarray:
        """Byte dizisinden embedding çıkarır."""
        if PIL_AVAILABLE:
            image = Image.open(io.BytesIO(image_bytes))
            return self.extract_from_image(image)
        else:
            # Hash tabanlı basit embedding
            hash_digest = hashlib.sha256(image_bytes).digest()
            np.random.seed(int.from_bytes(hash_digest[:4], 'big'))
            embedding = np.random.randn(self.embedding_dim).astype(np.float32)
            embedding = embedding / np.linalg.norm(embedding)
            return embedding
    
    def extract_from_base64(self, base64_string: str) -> np.ndarray:
        """Base64 kodlu görüntüden embedding çıkarır."""
        image_bytes = base64.b64decode(base64_string)
        return self.extract_from_bytes(image_bytes)
    
    def extract_average_embedding(self, images: List) -> np.ndarray:
        """Çoklu görüntüden ortalama embedding çıkarır."""
        embeddings = []
        for img in images:
            if isinstance(img, bytes):
                embedding = self.extract_from_bytes(img)
            elif isinstance(img, str):
                embedding = self.extract_from_base64(img)
            else:
                embedding = self.extract_from_image(img)
            embeddings.append(embedding)
        
        avg_embedding = np.mean(embeddings, axis=0)
        avg_embedding = avg_embedding / (np.linalg.norm(avg_embedding) + 1e-8)
        return avg_embedding
    
    def embedding_to_list(self, embedding: np.ndarray) -> List[float]:
        return embedding.tolist()
    
    def list_to_embedding(self, embedding_list: List[float]) -> np.ndarray:
        return np.array(embedding_list, dtype=np.float32)


class TorchEmbeddingExtractor:
    """
    CNN tabanlı embedding çıkarım sınıfı.
    ResNet50'nin son katmanından özellik vektörleri üretir.
    """
    
    def __init__(self, model_name: str = "resnet50", embedding_dim: int = 2048):
        """
        Args:
            model_name: Kullanılacak model ismi (resnet50, mobilenet_v2, efficientnet_b0)
            embedding_dim: Embedding vektör boyutu
        """
        self.device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
        self.embedding_dim = embedding_dim
        self.model = self._load_model(model_name)
        self.transform = self._get_transform()
        
    def _load_model(self, model_name: str):
        """
        Önceden eğitilmiş modeli yükler ve son katmanı kaldırır.
        """
        if model_name == "resnet50":
            model = models.resnet50(weights=models.ResNet50_Weights.IMAGENET1K_V2)
            model.fc = nn.Identity()
        elif model_name == "mobilenet_v2":
            model = models.mobilenet_v2(weights=models.MobileNet_V2_Weights.IMAGENET1K_V2)
            model.classifier = nn.Identity()
            self.embedding_dim = 1280
        elif model_name == "efficientnet_b0":
            model = models.efficientnet_b0(weights=models.EfficientNet_B0_Weights.IMAGENET1K_V1)
            model.classifier = nn.Identity()
            self.embedding_dim = 1280
        else:
            raise ValueError(f"Desteklenmeyen model: {model_name}")
        
        model = model.to(self.device)
        model.eval()
        return model
    
    def _get_transform(self):
        """Görüntü ön işleme pipeline'ı döndürür."""
        return transforms.Compose([
            transforms.Resize(256),
            transforms.CenterCrop(224),
            transforms.ToTensor(),
            transforms.Normalize(
                mean=[0.485, 0.456, 0.406],
                std=[0.229, 0.224, 0.225]
            )
        ])
    
    def extract_from_image(self, image) -> np.ndarray:
        """Tek bir görüntüden embedding çıkarır."""
        if image.mode != "RGB":
            image = image.convert("RGB")
        
        img_tensor = self.transform(image).unsqueeze(0).to(self.device)
        
        with torch.no_grad():
            embedding = self.model(img_tensor)
        
        embedding = embedding.cpu().numpy().flatten()
        embedding = embedding / np.linalg.norm(embedding)
        
        return embedding
    
    def extract_from_bytes(self, image_bytes: bytes) -> np.ndarray:
        """Byte dizisinden embedding çıkarır."""
        image = Image.open(io.BytesIO(image_bytes))
        return self.extract_from_image(image)
    
    def extract_from_base64(self, base64_string: str) -> np.ndarray:
        """Base64 kodlu görüntüden embedding çıkarır."""
        image_bytes = base64.b64decode(base64_string)
        return self.extract_from_bytes(image_bytes)
    
    def extract_average_embedding(self, images: List[Union[bytes, str]]) -> np.ndarray:
        """Çoklu görüntüden ortalama embedding çıkarır."""
        embeddings = []
        
        for img in images:
            if isinstance(img, bytes):
                embedding = self.extract_from_bytes(img)
            elif isinstance(img, str):
                embedding = self.extract_from_base64(img)
            else:
                embedding = self.extract_from_image(img)
            embeddings.append(embedding)
        
        avg_embedding = np.mean(embeddings, axis=0)
        avg_embedding = avg_embedding / np.linalg.norm(avg_embedding)
        
        return avg_embedding
    
    def embedding_to_list(self, embedding: np.ndarray) -> List[float]:
        """Embedding'i JSON serileştirilebilir listeye çevirir."""
        return embedding.tolist()
    
    def list_to_embedding(self, embedding_list: List[float]) -> np.ndarray:
        """Listeden numpy embedding'e çevirir."""
        return np.array(embedding_list, dtype=np.float32)


# EmbeddingExtractor alias - PyTorch varsa gerçek CNN, yoksa basit yöntem
if TORCH_AVAILABLE and PIL_AVAILABLE:
    EmbeddingExtractor = TorchEmbeddingExtractor
else:
    EmbeddingExtractor = SimpleEmbeddingExtractor


# Singleton instance
_extractor_instance = None

def get_embedding_extractor() -> Union[TorchEmbeddingExtractor, SimpleEmbeddingExtractor]:
    """
    Singleton pattern ile EmbeddingExtractor döndürür.
    """
    global _extractor_instance
    if _extractor_instance is None:
        if TORCH_AVAILABLE and PIL_AVAILABLE:
            print("PyTorch ile ResNet50 embedding kullanılacak...")
            _extractor_instance = TorchEmbeddingExtractor()
        else:
            print("Basit embedding yöntemi kullanılacak...")
            _extractor_instance = SimpleEmbeddingExtractor()
    return _extractor_instance
