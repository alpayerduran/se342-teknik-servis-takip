"""PostgreSQL'de veritabanını sıfırdan kurar ve tüm SQL dosyalarını sırayla çalıştırır.

    python calistir.py

Sıra: (servis_takip veritabanını sil ve yeniden oluştur)
      schema.sql → seed.sql → queries.sql
      → tests/negative_tests.sql → tests/performance_test.sql
Çıktılar (sorgu_ciktilari/ klasörü):
    sorgu_ciktilari.txt         queries.sql sonuçları
    negatif_test_ciktilari.txt  NFR-01 / NFR-03 test sonuçları
    performans_test_ciktisi.txt NFR-02 ölçümü

Bağlantı: psql'in standart ayarları kullanılır. Şifre PGPASSWORD ortam
değişkeninden veya %APPDATA%\\postgresql\\pgpass.conf dosyasından okunur;
bu betik şifre sormaz ve şifre saklamaz.
Ayarlanabilir ortam değişkenleri: PGHOST (localhost), PGPORT (5432),
PGUSER (postgres), PSQL (psql.exe yolu), SERVIS_DB (servis_takip).
"""
import datetime
import glob
import os
import re
import shutil
import subprocess
import sys

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

KLASOR = os.path.dirname(os.path.abspath(__file__))
CIKTI = os.path.join(KLASOR, "sorgu_ciktilari")
DB = os.environ.get("SERVIS_DB", "servis_takip")


def psql_yolu():
    if os.environ.get("PSQL"):
        return os.environ["PSQL"]
    bulunan = shutil.which("psql")
    if bulunan:
        return bulunan
    adaylar = sorted(glob.glob(r"C:\Program Files\PostgreSQL\*\bin\psql.exe"), reverse=True)
    if adaylar:
        return adaylar[0]
    sys.exit("psql bulunamadı. PostgreSQL'in bin klasörünü PATH'e ekleyin veya PSQL değişkenini ayarlayın.")


PSQL = psql_yolu()
# psql'in kendi iletileri İngilizce olsun (Windows kod sayfası karışmasın).
ORTAM = dict(os.environ, PGCLIENTENCODING="UTF8", LC_MESSAGES="C", LANG="C")
ORTAM.setdefault("PGHOST", "localhost")
ORTAM.setdefault("PGUSER", "postgres")


def psql(veritabani, *arglar, dosya=None, durdur=True):
    """psql'i çalıştırır; çıktıyı (stdout + stderr) döndürür."""
    komut = [PSQL, "-X", "-w", "-d", veritabani, "-v", f"ON_ERROR_STOP={1 if durdur else 0}", *arglar]
    if dosya:
        komut += ["-f", os.path.join(KLASOR, dosya)]
    sonuc = subprocess.run(komut, cwd=KLASOR, env=ORTAM, capture_output=True,
                           text=True, encoding="utf-8", errors="replace")
    cikti = sonuc.stdout + sonuc.stderr
    if sonuc.returncode != 0:
        sys.exit(f"[HATA] {dosya or ' '.join(arglar)}\n{cikti}")
    return cikti


def kaydet(ad, baslik, metin):
    with open(os.path.join(CIKTI, ad), "w", encoding="utf-8", newline="\n") as f:
        f.write(baslik + "\n\n" + metin)


def main():
    os.makedirs(CIKTI, exist_ok=True)
    surum = psql("postgres", "-A", "-t", "-c", "SHOW server_version").strip()
    zaman = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    ust = f"PostgreSQL {surum} · veritabanı: {DB} · çalıştırma: {zaman}"
    print(ust)

    psql("postgres", "-q", "-c", f'DROP DATABASE IF EXISTS "{DB}" WITH (FORCE)')
    psql("postgres", "-q", "-c", f"CREATE DATABASE \"{DB}\" ENCODING 'UTF8' TEMPLATE template0")
    print(f"[tamam] {DB} veritabanı sıfırdan oluşturuldu")

    for ad in ("schema.sql", "seed.sql"):
        psql(DB, "-q", dosya=ad)
        print(f"[tamam] {ad}")

    cikti = psql(DB, "-a", dosya="queries.sql")
    kaydet("sorgu_ciktilari.txt", f"queries.sql çıktıları — {ust}", cikti)
    uygun = cikti.count("| UYGUN")
    print(f"[tamam] queries.sql → sorgu_ciktilari/sorgu_ciktilari.txt (NFR-03 kontrolü: {uygun} talep UYGUN)")

    cikti = psql(DB, "-q", dosya=os.path.join("tests", "negative_tests.sql"))
    kaydet("negatif_test_ciktilari.txt", f"tests/negative_tests.sql sonuçları — {ust}", cikti)
    ozet = re.search(r"^\s*(\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*$", cikti, re.M)
    gecen, kalan, toplam = map(int, ozet.groups()) if ozet else (0, -1, 0)
    print(f"[tamam] negative_tests.sql → {gecen}/{toplam} geçti, {kalan} kaldı")

    cikti = psql(DB, "-q", dosya=os.path.join("tests", "performance_test.sql"))
    kaydet("performans_test_ciktisi.txt", f"tests/performance_test.sql sonuçları — {ust}", cikti)
    nfr02 = cikti.count("UYGUN (< 1 sn)")
    print(f"[tamam] performance_test.sql → {nfr02}/2 sorgu 1 saniyenin altında")

    # Komut satırına yalnızca ASCII gönderilir (Windows kod sayfası).
    talep, gecmis = psql(DB, "-A", "-t", "-F", " ", "-c",
                         "SELECT (SELECT COUNT(*) FROM service_request), "
                         "(SELECT COUNT(*) FROM status_history)").split()
    sayim = f"{talep} talep, {gecmis} geçmiş kaydı"
    print(f"[bilgi] testlerden sonra veritabanı: {sayim} (seed.sql ile aynı olmalı: 10 talep, 44 geçmiş kaydı)")
    return 0 if kalan == 0 and nfr02 == 2 and uygun == 10 else 1


if __name__ == "__main__":
    sys.exit(main())
