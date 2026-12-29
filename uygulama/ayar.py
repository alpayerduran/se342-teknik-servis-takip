"""Uygulama ayarları. Hepsi ortam değişkeniyle değiştirilebilir.

PostgreSQL şifresi burada tutulmaz; PGPASSWORD değişkeninden veya
%APPDATA%\\postgresql\\pgpass.conf dosyasından okunur (calistir.py ile aynı).
"""
import os

DB_ADI = os.environ.get("SERVIS_UYGULAMA_DB", "servis_takip_uygulama")
DB_HOST = os.environ.get("PGHOST", "localhost")
DB_PORT = os.environ.get("PGPORT", "5432")
DB_KULLANICI = os.environ.get("PGUSER", "postgres")

# Yalnızca örnek (seed) kullanıcılar için ortak demo şifresi.
DEMO_SIFRE = os.environ.get("SERVIS_DEMO_SIFRE", "Demo-2026")


def baglanti_bilgisi(db=None):
    return dict(host=DB_HOST, port=DB_PORT, user=DB_KULLANICI,
                dbname=db or DB_ADI, client_encoding="UTF8", connect_timeout=5)
