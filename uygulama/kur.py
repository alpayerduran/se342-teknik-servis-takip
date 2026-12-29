"""Uygulama veritabanını kurar: schema.sql + seed.sql + giriş tablosu.

    python kur.py             veritabanı yoksa kurar; varsa veriyi koruyup modülleri günceller
    python kur.py --sifirla   var olanı SİLER ve örnek veriyle yeniden kurar

Vize veritabanına (servis_takip) dokunmaz.
"""
import pathlib
import sys

import psycopg
from psycopg import sql
from werkzeug.security import generate_password_hash

import ayar

KLASOR = pathlib.Path(__file__).resolve().parent
SQL_DOSYALARI = [
    KLASOR.parent / "veritabani" / "schema.sql",
    KLASOR.parent / "veritabani" / "seed.sql",
    KLASOR / "sql" / "01_giris.sql",
]
# Yinelenebilir betikler: veritabanı önceden kurulmuşsa da veriyi silmeden uygulanır (S-02).
MODUL_DOSYALARI = [KLASOR / "sql" / "02_gecikme.sql"]


def _modulleri_uygula(db):
    with psycopg.connect(**ayar.baglanti_bilgisi(db), autocommit=True) as c:
        for dosya in MODUL_DOSYALARI:
            c.execute(dosya.read_text(encoding="utf-8"))


def kur(db, sifirla=False):
    """Veritabanını kurar. Zaten varsa ve sifirla=False ise False döner."""
    if db == "servis_takip":
        raise SystemExit("servis_takip vize veritabanıdır; uygulama için başka bir ad kullanın.")
    with psycopg.connect(**ayar.baglanti_bilgisi("postgres"), autocommit=True) as c:
        var = c.execute("SELECT 1 FROM pg_database WHERE datname = %s", (db,)).fetchone()
    if var and not sifirla:
        _modulleri_uygula(db)
        return False
    with psycopg.connect(**ayar.baglanti_bilgisi("postgres"), autocommit=True) as c:
        ad = sql.Identifier(db)
        c.execute(sql.SQL("DROP DATABASE IF EXISTS {} WITH (FORCE)").format(ad))
        c.execute(sql.SQL("CREATE DATABASE {} ENCODING 'UTF8' TEMPLATE template0").format(ad))
    with psycopg.connect(**ayar.baglanti_bilgisi(db), autocommit=True) as c:
        for dosya in SQL_DOSYALARI:
            c.execute(dosya.read_text(encoding="utf-8"))
        for (uid,) in c.execute("SELECT user_id FROM app_user ORDER BY user_id").fetchall():
            c.execute("INSERT INTO user_credential (user_id, password_hash) VALUES (%s, %s)",
                      (uid, generate_password_hash(ayar.DEMO_SIFRE)))
    _modulleri_uygula(db)
    return True


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    if kur(ayar.DB_ADI, "--sifirla" in sys.argv[1:]):
        print(f"[tamam] {ayar.DB_ADI} kuruldu (10 örnek talep, 11 kullanıcı).")
    else:
        print(f"[bilgi] {ayar.DB_ADI} zaten var; veriye dokunulmadı, modüller güncellendi. Sıfırlamak için: python kur.py --sifirla")
