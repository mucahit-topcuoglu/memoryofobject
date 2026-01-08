"""
Doğal Dil İşleme - Not Analiz Modülü
Natural Language Processing - Note Analysis Module

Bu modül, nesnelere eklenen notları analiz eder:
- Otomatik etiket çıkarımı (görev, şifre, anı)
- Named Entity Recognition (tarih, saat, URL)
- Türkçe ve İngilizce dil desteği
"""

import re
from typing import List, Dict, Optional, Tuple
from dataclasses import dataclass, field
from datetime import datetime
import json


@dataclass
class Entity:
    """Çıkarılan varlık (entity) veri sınıfı"""
    text: str
    type: str  # DATE, TIME, URL, PERSON, LOCATION, ORGANIZATION
    start: int
    end: int


@dataclass
class AnalysisResult:
    """Not analiz sonucu veri sınıfı"""
    original_text: str
    tags: List[str]
    entities: List[Entity]
    keywords: List[str] = field(default_factory=list)
    sentiment: str = "neutral"  # positive, negative, neutral
    confidence: float = 0.0


class NLPAnalyzer:
    """
    Not analiz sınıfı.
    Regex tabanlı ve kural tabanlı NLP analizi yapar.
    spaCy yüklüyse gelişmiş analiz, yoksa temel analiz.
    """
    
    def __init__(self, use_spacy: bool = True):
        """
        Args:
            use_spacy: spaCy kullanılsın mı?
        """
        self.nlp = None
        self.use_spacy = use_spacy
        
        # Etiket belirleme için anahtar kelimeler (kelime kökleri ve çekimli haller)
        self.tag_keywords = {
            "görev": [
                # Türkçe görev kelimeleri
                "almak", "almaya", "almalı", "alacak", "aldı", "alın", "alınız",
                "yapmak", "yapmalı", "yapacak", "yaptı", "yapın", "yapılacak",
                "gitmek", "gitme", "gitmeli", "gidecek", "gitti", "gidin",
                "getir", "getirmek", "getirecek", "götür", "götürmek",
                "göndermek", "gönder", "gönderecek", "gönderme",
                "aramak", "ara", "arama", "arayacak",
                "ödeme", "ödemek", "ödeyecek", "öde", "ödenecek",
                "temizle", "temizlemek", "temizlik", "temizlenecek",
                "kontrol", "kontrol et", "kontrol edilecek",
                "teslim", "teslim et", "teslim edilecek",
                "bitir", "bitirmek", "bitirecek", "tamamla",
                "başla", "başlamak", "başlayacak", "başlatmak",
                "hazırla", "hazırlamak", "hazırlık", "hazırlanacak",
                "unutma", "unutmamak", "hatırlat", "hatırlatma", "hatırlatıcı",
                "randevu", "toplantı", "görüşme", "buluşma",
                "işlem", "yapılması gereken", "yapılmalı",
                # İngilizce
                "todo", "task", "reminder", "buy", "get", "do", "send",
                "call", "pay", "clean", "check", "meeting", "appointment"
            ],
            "şifre": [
                # Şifre ve güvenlik
                "şifre", "şifresi", "parola", "parolası", "pin", "pin kodu",
                "kod", "kodu", "güvenlik kodu", "erişim kodu",
                "password", "pass", "passcode", "secret", "key",
                "giriş", "giriş kodu", "login", "oturum", "oturum açma",
                "güvenlik", "security", "anahtar", "kilitle", "kilit",
                "wifi", "wi-fi", "modem", "router", "ağ", "network",
                "banka", "banka şifresi", "kredi kartı", "kart",
                "kasa", "kasa şifresi", "safe", "vault",
                "hesap", "account", "kullanıcı adı", "username"
            ],
            "anı": [
                # Hatıra ve özel günler
                "hatıra", "hatırası", "anı", "anısı", "memory", "memories",
                "hediye", "hediyesi", "gift", "present", "armağan",
                "doğum", "doğum günü", "doğumgünü", "birthday",
                "yıldönümü", "yıl dönümü", "anniversary", "evlilik yıldönümü",
                "düğün", "düğünü", "wedding", "nikah", "nişan",
                "mezuniyet", "mezuniyet töreni", "graduation",
                "tatil", "tatili", "vacation", "holiday", "gezi",
                "seyahat", "seyahati", "travel", "trip", "yolculuk",
                "özel", "özel gün", "special", "important",
                "unutulmaz", "güzel", "harika", "wonderful", "amazing",
                "kutlama", "kutlama günü", "celebration", "parti", "party"
            ]
        }
        
        # Tarih pattern'leri (Türkçe ve İngilizce)
        self.date_patterns = [
            # Türkçe tarihler
            r'\b(\d{1,2})[./](\d{1,2})[./](\d{2,4})\b',  # 01/02/2024, 1.2.24
            r'\b(\d{1,2})\s+(ocak|şubat|mart|nisan|mayıs|haziran|temmuz|ağustos|eylül|ekim|kasım|aralık)\s*(\d{2,4})?\b',
            r'\b(bugün|yarın|dün|hafta|ay|yıl)\b',
            r'\b(pazartesi|salı|çarşamba|perşembe|cuma|cumartesi|pazar)\b',
            # İngilizce tarihler
            r'\b(january|february|march|april|may|june|july|august|september|october|november|december)\s+\d{1,2},?\s*\d{0,4}\b',
            r'\b(today|tomorrow|yesterday|week|month|year)\b',
            r'\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b',
        ]
        
        # Saat pattern'leri
        self.time_patterns = [
            r'\b(\d{1,2})[:.:](\d{2})\b',  # 14:00, 9.30
            r'\b(\d{1,2})\s*(am|pm|öğleden\s*sonra|öğleden\s*önce)\b',
            r'\bsaat\s+(\d{1,2})[:.:]?(\d{2})?\b',
            r'\b(sabah|öğle|akşam|gece)\b',
        ]
        
        # URL pattern'i
        self.url_pattern = r'https?://[^\s<>"{}|\\^`\[\]]+'
        
        # Email pattern'i
        self.email_pattern = r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b'
        
        # Telefon pattern'i
        self.phone_pattern = r'\b(?:\+90|0)?[\s.-]?(?:\d{3})[\s.-]?(?:\d{3})[\s.-]?(?:\d{2})[\s.-]?(?:\d{2})\b'
        
        # spaCy'yi yükle (varsa)
        if use_spacy:
            try:
                import spacy
                try:
                    self.nlp = spacy.load("en_core_web_sm")
                except OSError:
                    print("spaCy modeli bulunamadı. Temel analiz kullanılacak.")
                    self.use_spacy = False
            except ImportError:
                print("spaCy yüklü değil. Temel analiz kullanılacak.")
                self.use_spacy = False
    
    def _extract_entities_regex(self, text: str) -> List[Entity]:
        """
        Regex tabanlı entity çıkarımı.
        """
        entities = []
        text_lower = text.lower()
        
        # Tarihleri çıkar
        for pattern in self.date_patterns:
            for match in re.finditer(pattern, text_lower, re.IGNORECASE):
                entities.append(Entity(
                    text=match.group(),
                    type="DATE",
                    start=match.start(),
                    end=match.end()
                ))
        
        # Saatleri çıkar
        for pattern in self.time_patterns:
            for match in re.finditer(pattern, text_lower, re.IGNORECASE):
                entities.append(Entity(
                    text=match.group(),
                    type="TIME",
                    start=match.start(),
                    end=match.end()
                ))
        
        # URL'leri çıkar
        for match in re.finditer(self.url_pattern, text):
            entities.append(Entity(
                text=match.group(),
                type="URL",
                start=match.start(),
                end=match.end()
            ))
        
        # E-postaları çıkar
        for match in re.finditer(self.email_pattern, text, re.IGNORECASE):
            entities.append(Entity(
                text=match.group(),
                type="EMAIL",
                start=match.start(),
                end=match.end()
            ))
        
        # Telefon numaralarını çıkar
        for match in re.finditer(self.phone_pattern, text):
            entities.append(Entity(
                text=match.group(),
                type="PHONE",
                start=match.start(),
                end=match.end()
            ))
        
        return entities
    
    def _extract_entities_spacy(self, text: str) -> List[Entity]:
        """
        spaCy tabanlı entity çıkarımı.
        """
        entities = []
        
        if self.nlp is None:
            return self._extract_entities_regex(text)
        
        doc = self.nlp(text)
        
        for ent in doc.ents:
            entity_type = ent.label_
            # spaCy entity tiplerini dönüştür
            type_mapping = {
                "DATE": "DATE",
                "TIME": "TIME",
                "PERSON": "PERSON",
                "ORG": "ORGANIZATION",
                "GPE": "LOCATION",
                "LOC": "LOCATION",
                "MONEY": "MONEY",
                "CARDINAL": "NUMBER"
            }
            
            mapped_type = type_mapping.get(entity_type, entity_type)
            
            entities.append(Entity(
                text=ent.text,
                type=mapped_type,
                start=ent.start_char,
                end=ent.end_char
            ))
        
        # Regex ile ek entity'leri ekle (URL, email, telefon)
        regex_entities = self._extract_entities_regex(text)
        for re_ent in regex_entities:
            if re_ent.type in ["URL", "EMAIL", "PHONE"]:
                # Çakışma kontrolü
                overlap = False
                for ent in entities:
                    if not (re_ent.end <= ent.start or re_ent.start >= ent.end):
                        overlap = True
                        break
                if not overlap:
                    entities.append(re_ent)
        
        return entities
    
    def _classify_tags(self, text: str) -> Tuple[List[str], float]:
        """
        Metni etiketlere sınıflandırır.
        
        Returns:
            (etiketler listesi, güven skoru)
        """
        text_lower = text.lower()
        tags = []
        scores = {}
        
        for tag, keywords in self.tag_keywords.items():
            score = 0
            matched_keywords = set()
            
            for keyword in keywords:
                # Kelime sınırları ile eşleştir (partial match değil, tam kelime veya kelime grubu)
                # Örnek: "almak" hem "almak" hem "alacak" içinde geçmemeli
                keyword_pattern = r'\b' + re.escape(keyword) + r'\b'
                if re.search(keyword_pattern, text_lower, re.IGNORECASE):
                    matched_keywords.add(keyword)
                    score += 1
            
            if score > 0:
                scores[tag] = score
        
        # En yüksek skorlu etiketleri al
        if scores:
            max_score = max(scores.values())
            # Daha düşük threshold - en az 1 kelime yeterli
            threshold = 1
            
            for tag, score in scores.items():
                if score >= threshold:
                    tags.append(tag)
            
            # Güven skoru hesapla - daha fazla eşleşen kelime = daha yüksek güven
            confidence = min(max_score / 2.0, 1.0)  # 2+ kelime = %100 güven
        else:
            confidence = 0.0
        
        return tags, confidence
    
    def _extract_keywords(self, text: str) -> List[str]:
        """
        Metinden anahtar kelimeleri çıkarır.
        """
        # Basit keyword çıkarımı - stop words kaldır
        stop_words = {
            "bir", "bu", "şu", "o", "ve", "veya", "ile", "için", "de", "da",
            "den", "dan", "mi", "mı", "mu", "mü", "ki", "ama", "fakat",
            "the", "a", "an", "is", "are", "was", "were", "be", "been",
            "being", "have", "has", "had", "do", "does", "did", "will",
            "would", "could", "should", "may", "might", "must", "shall",
            "to", "of", "in", "for", "on", "with", "at", "by", "from"
        }
        
        # Kelimeleri ayır
        words = re.findall(r'\b[a-zA-ZğüşöçıİĞÜŞÖÇ]{3,}\b', text.lower())
        
        # Stop words'leri kaldır ve benzersiz yap
        keywords = list(set([w for w in words if w not in stop_words]))
        
        return keywords[:10]  # En fazla 10 keyword
    
    def _analyze_sentiment(self, text: str) -> str:
        """
        Basit duygu analizi.
        """
        positive_words = [
            "güzel", "harika", "muhteşem", "süper", "mükemmel", "iyi",
            "mutlu", "sevgi", "teşekkür", "başarı", "kazanç",
            "good", "great", "awesome", "excellent", "happy", "love",
            "wonderful", "amazing", "fantastic", "beautiful"
        ]
        
        negative_words = [
            "kötü", "berbat", "korkunç", "üzgün", "kayıp", "hata",
            "sorun", "problem", "sıkıntı", "başarısız",
            "bad", "terrible", "awful", "sad", "lost", "error",
            "problem", "issue", "failed", "wrong"
        ]
        
        text_lower = text.lower()
        
        pos_count = sum(1 for w in positive_words if w in text_lower)
        neg_count = sum(1 for w in negative_words if w in text_lower)
        
        if pos_count > neg_count:
            return "positive"
        elif neg_count > pos_count:
            return "negative"
        return "neutral"
    
    def analyze(self, text: str) -> AnalysisResult:
        """
        Metni tam olarak analiz eder.
        
        Args:
            text: Analiz edilecek metin
            
        Returns:
            AnalysisResult nesnesi
        """
        if not text or not text.strip():
            return AnalysisResult(
                original_text=text,
                tags=[],
                entities=[],
                keywords=[],
                sentiment="neutral",
                confidence=0.0
            )
        
        # Entity çıkarımı
        if self.use_spacy and self.nlp:
            entities = self._extract_entities_spacy(text)
        else:
            entities = self._extract_entities_regex(text)
        
        # Etiket sınıflandırma
        tags, confidence = self._classify_tags(text)
        
        # Keyword çıkarımı
        keywords = self._extract_keywords(text)
        
        # Duygu analizi
        sentiment = self._analyze_sentiment(text)
        
        return AnalysisResult(
            original_text=text,
            tags=tags,
            entities=entities,
            keywords=keywords,
            sentiment=sentiment,
            confidence=confidence
        )
    
    def to_dict(self, result: AnalysisResult) -> dict:
        """
        AnalysisResult'ı dictionary'ye çevirir.
        """
        return {
            "original_text": result.original_text,
            "tags": result.tags,
            "entities": [
                {
                    "text": e.text,
                    "type": e.type,
                    "start": e.start,
                    "end": e.end
                }
                for e in result.entities
            ],
            "keywords": result.keywords,
            "sentiment": result.sentiment,
            "confidence": result.confidence
        }


# Singleton instance
_analyzer_instance = None

def get_nlp_analyzer() -> NLPAnalyzer:
    """
    Singleton pattern ile NLPAnalyzer döndürür.
    """
    global _analyzer_instance
    if _analyzer_instance is None:
        _analyzer_instance = NLPAnalyzer(use_spacy=False)  # Varsayılan olarak regex kullan
    return _analyzer_instance
