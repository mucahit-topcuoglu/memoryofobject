import sqlite3

conn = sqlite3.connect('memory_of_objects.db')
cursor = conn.cursor()

# Notes tablosuna yeni kolonları ekle
try:
    cursor.execute("ALTER TABLE notes ADD COLUMN latitude REAL")
    print("latitude kolonu eklendi")
except:
    print("latitude kolonu zaten var")

try:
    cursor.execute("ALTER TABLE notes ADD COLUMN longitude REAL")
    print("longitude kolonu eklendi")
except:
    print("longitude kolonu zaten var")

try:
    cursor.execute("ALTER TABLE notes ADD COLUMN location_name TEXT")
    print("location_name kolonu eklendi")
except:
    print("location_name kolonu zaten var")

try:
    cursor.execute("ALTER TABLE notes ADD COLUMN image_path TEXT")
    print("image_path kolonu eklendi")
except:
    print("image_path kolonu zaten var")

try:
    cursor.execute("ALTER TABLE objects ADD COLUMN is_favorite INTEGER DEFAULT 0")
    print("is_favorite kolonu eklendi")
except:
    print("is_favorite kolonu zaten var")

conn.commit()
print("Veritabanı güncellendi!")
conn.close()
