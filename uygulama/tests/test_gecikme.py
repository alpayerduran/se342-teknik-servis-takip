"""Yeni modül: gecikme uyarısı. Test ID'leri final/test_plani.md ile aynıdır."""
import datetime
import re
import time

import psycopg
import pytest

import ayar
import kur
from conftest import (GOREVLI, MUSTERI, TEKNISYEN, TEKNISYEN2, YONETICI, TEST_DB, teklif_no)

SN = datetime.timedelta(seconds=1)
GUN = datetime.timedelta(days=1)


def eskit(db, no, gun):
    """Talebin bütün zamanlarını geriye alır: "gun" gün önce yaşanmış gibi.

    Geçmiş kayıtları trigger'larla korunduğu için trigger'lar yalnızca bu
    transaction'da, yalnızca test veritabanında kapatılır.
    """
    with db.transaction():
        db.execute("SET LOCAL session_replication_role = replica")
        f = datetime.timedelta(days=gun)
        db.execute("UPDATE service_request SET created_at = created_at - %s WHERE request_id = %s", (f, no))
        db.execute("UPDATE status_history SET changed_at = changed_at - %s WHERE request_id = %s", (f, no))
        db.execute("UPDATE quote SET created_at = created_at - %s, decided_at = decided_at - %s WHERE request_id = %s", (f, f, no))


def uyarilar(db, no, simdi=None):
    if simdi is None:
        return db.execute("SELECT * FROM fn_gecikmeler() WHERE request_id = %s", (no,)).fetchall()
    return db.execute("SELECT * FROM fn_gecikmeler(%s) WHERE request_id = %s", (simdi, no)).fetchall()


def satir(kisi, uid, no):
    """Gecikmeler sayfasında talebin satırı; yoksa None."""
    y = kisi(uid).get("/gecikmeler")
    assert y.status_code == 200
    s = [x for x in y.text.split("<tr>") if f'href="/talepler/{no}"' in x]
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", s[0])) if s else None


def sayac(kisi, uid):
    m = re.search(r'Gecikmeler <span class="adet">(\d+)', kisi(uid).get("/talepler").text)
    return int(m[1]) if m else 0


def geciken_onarim(talep, db):
    no = talep("IN_REPAIR")  # tahmini 3 gün
    eskit(db, no, 6)
    return no


def test_TC_F01_geciken_onarim_gorunur(kisi, talep, db):
    no = geciken_onarim(talep, db)
    s = satir(kisi, GOREVLI, no)
    assert "Onarım tahmini süreyi aştı" in s and "3 gün" in s and "Ayşe Yılmaz" in s and "Mert Kaya" in s
    assert "Onarım tahmini süreyi aştı" in kisi(GOREVLI).get(f"/talepler/{no}").text
    zamaninda = talep("IN_REPAIR")
    assert satir(kisi, GOREVLI, zamaninda) is None
    assert "tahmini süreyi aştı" not in kisi(GOREVLI).get(f"/talepler/{zamaninda}").text


@pytest.mark.parametrize("fark,beklenen", [(-SN, 0), (0 * SN, 0), (SN, 1)])
def test_TC_F02_onarim_siniri(talep, db, fark, beklenen):
    no = talep("IN_REPAIR")
    bas = db.execute("SELECT changed_at FROM status_history WHERE request_id = %s AND new_status = 'IN_REPAIR'", (no,)).fetchone()["changed_at"]
    assert len(uyarilar(db, no, bas + 3 * GUN + fark)) == beklenen


@pytest.mark.parametrize("fark,beklenen", [(-SN, 0), (0 * SN, 0), (SN, 1)])
def test_TC_F03_karar_siniri(talep, db, fark, beklenen):
    no = talep("QUOTED")
    bas = db.execute("SELECT created_at FROM quote WHERE request_id = %s", (no,)).fetchone()["created_at"]
    assert len(uyarilar(db, no, bas + 3 * GUN + fark)) == beklenen


def test_TC_F04_onarim_bitince_uyari_kalkar(kisi, talep, db, durum):
    no = geciken_onarim(talep, db)
    once = sayac(kisi, GOREVLI)
    assert satir(kisi, GOREVLI, no)
    assert kisi(TEKNISYEN).post(f"/talepler/{no}/onarildi").status_code == 302
    assert satir(kisi, GOREVLI, no) is None and sayac(kisi, GOREVLI) == once - 1
    assert durum(no) == "REPAIRED"


def test_TC_F05_karar_verilince_uyari_kalkar(kisi, talep, db):
    no = talep("QUOTED")
    eskit(db, no, 4)
    s = satir(kisi, YONETICI, no)
    assert "Teklif 3 günden uzun süredir karar bekliyor" in s and s.endswith(" 1 gün ")
    assert kisi(MUSTERI).post(f"/talepler/{no}/karar", karar="kabul", teklif=teklif_no(db, no)).status_code == 302
    assert satir(kisi, YONETICI, no) is None and uyarilar(db, no) == []


def test_TC_F06_revizyon_sureyi_yeniden_baslatir(kisi, talep, db):
    no = talep("QUOTED")
    eskit(db, no, 4)
    assert satir(kisi, GOREVLI, no)
    y = kisi(TEKNISYEN).post(f"/talepler/{no}/revize", teklif=teklif_no(db, no), tutar="900", gun=2, aciklama="Uygun parça")
    assert y.status_code == 302 and satir(kisi, GOREVLI, no) is None
    yeni = db.execute("SELECT max(created_at) AS t FROM quote WHERE request_id = %s", (no,)).fetchone()["t"]
    assert uyarilar(db, no, yeni + 3 * GUN) == [] and len(uyarilar(db, no, yeni + 3 * GUN + SN)) == 1


def test_TC_F07_geciken_is_yok(kisi, db):
    """Teknisyen 5'in işi yok; ayrıca hiçbir gecikmenin olmadığı an için sorgu boş döner."""
    y = kisi(5).get("/gecikmeler")
    assert y.status_code == 200 and "Geciken iş yok." in y.text and '<span class="sayi">0</span>' in y.text
    assert sayac(kisi, 5) == 0
    assert db.execute("SELECT count(*) AS n FROM fn_gecikmeler('2026-01-01')").fetchone()["n"] == 0


def test_TC_F08_yetki(app, kisi, talep, db):
    no = geciken_onarim(talep, db)
    assert app.test_client().get("/gecikmeler").location == "/giris"
    assert kisi(MUSTERI).get("/gecikmeler").status_code == 403
    m = kisi(MUSTERI).get(f"/talepler/{no}").text
    assert "tahmini süreyi aştı" not in m and "Gecikmeler" not in m
    assert satir(kisi, TEKNISYEN, no) and satir(kisi, YONETICI, no)
    assert satir(kisi, TEKNISYEN2, no) is None


def test_TC_F09_performans(app, db):
    """10.000 talep; vizedeki yük verisi yüklenir, ölçülür ve geri alınır."""
    yol = kur.KLASOR.parent / "veritabani" / "tests" / "performance_test.sql"
    yukleme = yol.read_text(encoding="utf-8").split("BEGIN;", 1)[1].split("ANALYZE app_user;")[0]
    sorgular = {
        "gecikme uyarilari": "SELECT * FROM fn_gecikmeler()",
        "acik isler (FR-08 a)": "SELECT * FROM service_request WHERE technician_id = 1001 AND status NOT IN ('DELIVERED', 'CLOSED_REJECTED') ORDER BY created_at",
        "bekleyen teklifler (FR-08 b)": "SELECT * FROM quote WHERE status = 'PENDING' ORDER BY created_at"}
    with psycopg.connect(**ayar.baglanti_bilgisi(TEST_DB)) as c:
        c.execute(yukleme)
        c.execute("ALTER TABLE status_history DISABLE TRIGGER USER")
        c.execute("""INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
                     SELECT request_id, 'QUOTED', 'IN_REPAIR', technician_id, created_at + INTERVAL '2 days'
                       FROM service_request WHERE request_id > 1000 AND status IN ('IN_REPAIR', 'REPAIRED', 'DELIVERED')""")
        c.execute("ANALYZE")
        assert c.execute("SELECT count(*) FROM service_request WHERE request_id > 1000").fetchone()[0] == 10000
        for ad, sorgu in sorgular.items():
            sureler = []
            for _ in range(5):
                t = time.perf_counter()
                n = len(c.execute(sorgu).fetchall())
                sureler.append((time.perf_counter() - t) * 1000)
            print(f"{ad}: {n} satir, en yavas {max(sureler):.1f} ms")
            assert n > 0 and max(sureler) < 1000
        c.rollback()


# Statik incelemede bulunan kusurların testleri (final/statik_inceleme.md, S-01 ve S-02)
def test_S01_veritabani_kopunca_hata_sayfasi(app, kisi, monkeypatch):
    """Menü sayacı veritabanına ulaşamazsa sayfa yine açılmalı (500 vermemeli)."""
    def kopuk():
        raise psycopg.OperationalError("bağlantı koptu")
    k = kisi(GOREVLI)
    monkeypatch.setattr("servis.gecikme.baglanti", kopuk)
    monkeypatch.setitem(app.config, "TESTING", False)
    assert k.get("/bildirimler").status_code == 200


def test_S02_kurulu_veritabanina_modul_eklenir(db):
    """Modülden önce kurulmuş veritabanında kur.py, veriyi silmeden modülü ekler."""
    n = db.execute("SELECT count(*) AS n FROM service_request").fetchone()
    db.execute("DROP FUNCTION fn_gecikmeler")
    try:
        assert kur.kur(TEST_DB) is False
        assert db.execute("SELECT count(*) AS n FROM fn_gecikmeler()").fetchone()["n"] >= 0
        assert db.execute("SELECT count(*) AS n FROM service_request").fetchone() == n
    finally:
        db.execute((kur.KLASOR / "sql" / "02_gecikme.sql").read_text(encoding="utf-8"))


def test_TC_F10_karar_suresi_tek_yerde(kisi, talep, db):
    """S-03: süre yalnızca fn_karar_suresi()'nde değişince kural da ekrandaki yazı da değişir."""
    # Betikteki tanımın kendisi kullanılır; yalnızca gün sayısı değişir.
    betik = (kur.KLASOR / "sql" / "02_gecikme.sql").read_text(encoding="utf-8")
    ilk = re.search(r"CREATE OR REPLACE FUNCTION fn_karar_suresi.*?SELECT 3 \$\$;", betik, re.S).group()
    dort, alti = talep("QUOTED"), talep("QUOTED")
    eskit(db, dort, 4)
    eskit(db, alti, 6)
    assert "3 günden uzun" in satir(kisi, GOREVLI, dort)
    db.execute(ilk.replace("SELECT 3", "SELECT 5"))
    try:
        assert satir(kisi, GOREVLI, dort) is None
        s = satir(kisi, GOREVLI, alti)
        assert "Teklif 5 günden uzun süredir karar bekliyor" in s and s.endswith(" 1 gün ")
        assert "5 günden uzun" in kisi(GOREVLI).get(f"/talepler/{alti}").text
    finally:
        db.execute(ilk)
