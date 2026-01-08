"""
Bilgisayarlı Görü - Benzerlik Hesaplama Modülü
Computer Vision - Similarity Calculation Module

Bu modül, embedding vektörleri arasındaki benzerliği hesaplar.
Cosine Similarity ve Euclidean Distance desteklenir.
"""

import numpy as np
from typing import List, Tuple, Optional
from dataclasses import dataclass


@dataclass
class SimilarityResult:
    """Benzerlik sonucu veri sınıfı"""
    object_id: int
    object_name: str
    similarity_score: float
    distance: float
    is_match: bool


class SimilarityCalculator:
    """
    Embedding benzerlik hesaplama sınıfı.
    Triplet Loss / Contrastive Loss mantığına uygun eşikleme yapar.
    """
    
    def __init__(
        self,
        similarity_threshold: float = 0.7,
        distance_threshold: float = 1.0,
        method: str = "cosine"
    ):
        """
        Args:
            similarity_threshold: Eşleşme için minimum benzerlik skoru (cosine için)
            distance_threshold: Eşleşme için maksimum mesafe (euclidean için)
            method: Benzerlik metodu ("cosine" veya "euclidean")
        """
        self.similarity_threshold = similarity_threshold
        self.distance_threshold = distance_threshold
        self.method = method
    
    def cosine_similarity(self, embedding1: np.ndarray, embedding2: np.ndarray) -> float:
        """
        İki embedding arasındaki cosine benzerliğini hesaplar.
        
        Cosine Similarity = (A · B) / (||A|| * ||B||)
        
        Embeddingler zaten normalize edilmiş olduğundan, sadece dot product yeterli.
        
        Returns:
            -1 ile 1 arasında benzerlik skoru (1 = aynı, -1 = tam zıt)
        """
        # Normalize et (güvenlik için)
        norm1 = np.linalg.norm(embedding1)
        norm2 = np.linalg.norm(embedding2)
        
        if norm1 == 0 or norm2 == 0:
            return 0.0
        
        embedding1 = embedding1 / norm1
        embedding2 = embedding2 / norm2
        
        return float(np.dot(embedding1, embedding2))
    
    def euclidean_distance(self, embedding1: np.ndarray, embedding2: np.ndarray) -> float:
        """
        İki embedding arasındaki Öklid mesafesini hesaplar.
        
        Euclidean Distance = sqrt(Σ(a_i - b_i)²)
        
        Returns:
            0'dan büyük mesafe değeri (0 = aynı, büyük = farklı)
        """
        return float(np.linalg.norm(embedding1 - embedding2))
    
    def calculate_similarity(
        self,
        query_embedding: np.ndarray,
        target_embedding: np.ndarray
    ) -> Tuple[float, float]:
        """
        Sorgu ve hedef embedding arasındaki benzerlik ve mesafeyi hesaplar.
        
        Returns:
            (similarity_score, distance) tuple'ı
        """
        similarity = self.cosine_similarity(query_embedding, target_embedding)
        distance = self.euclidean_distance(query_embedding, target_embedding)
        return similarity, distance
    
    def is_match(self, similarity: float, distance: float) -> bool:
        """
        Benzerlik ve mesafe değerlerine göre eşleşme olup olmadığını belirler.
        """
        if self.method == "cosine":
            return similarity >= self.similarity_threshold
        else:  # euclidean
            return distance <= self.distance_threshold
    
    def find_best_match(
        self,
        query_embedding: np.ndarray,
        registered_objects: List[dict]
    ) -> Optional[SimilarityResult]:
        """
        Kayıtlı nesneler arasından en iyi eşleşmeyi bulur.
        
        Args:
            query_embedding: Sorgu görüntüsünün embedding'i
            registered_objects: Kayıtlı nesneler listesi
                Her nesne: {"id": int, "name": str, "embedding": List[float]}
                
        Returns:
            En iyi eşleşme sonucu veya None
        """
        if not registered_objects:
            return None
        
        best_result = None
        best_similarity = -float('inf')
        
        for obj in registered_objects:
            target_embedding = np.array(obj["embedding"], dtype=np.float32)
            similarity, distance = self.calculate_similarity(query_embedding, target_embedding)
            
            if similarity > best_similarity:
                best_similarity = similarity
                best_result = SimilarityResult(
                    object_id=obj["id"],
                    object_name=obj.get("name", f"Object_{obj['id']}"),
                    similarity_score=similarity,
                    distance=distance,
                    is_match=self.is_match(similarity, distance)
                )
        
        return best_result
    
    def find_all_matches(
        self,
        query_embedding: np.ndarray,
        registered_objects: List[dict],
        top_k: int = 5
    ) -> List[SimilarityResult]:
        """
        Tüm kayıtlı nesnelerle karşılaştırır ve en iyi k sonucu döndürür.
        
        Args:
            query_embedding: Sorgu görüntüsünün embedding'i
            registered_objects: Kayıtlı nesneler listesi
            top_k: Döndürülecek maksimum sonuç sayısı
            
        Returns:
            Benzerlik skoruna göre sıralı sonuç listesi
        """
        results = []
        
        for obj in registered_objects:
            target_embedding = np.array(obj["embedding"], dtype=np.float32)
            similarity, distance = self.calculate_similarity(query_embedding, target_embedding)
            
            results.append(SimilarityResult(
                object_id=obj["id"],
                object_name=obj.get("name", f"Object_{obj['id']}"),
                similarity_score=similarity,
                distance=distance,
                is_match=self.is_match(similarity, distance)
            ))
        
        # Benzerlik skoruna göre sırala (büyükten küçüğe)
        results.sort(key=lambda x: x.similarity_score, reverse=True)
        
        return results[:top_k]


# Singleton instance
_calculator_instance = None

def get_similarity_calculator() -> SimilarityCalculator:
    """
    Singleton pattern ile SimilarityCalculator döndürür.
    """
    global _calculator_instance
    if _calculator_instance is None:
        _calculator_instance = SimilarityCalculator()
    return _calculator_instance
