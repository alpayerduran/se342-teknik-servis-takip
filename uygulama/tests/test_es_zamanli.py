"""Eş zamanlı kullanım (TC-E01…E06). Test ID'leri final/test_plani.md ile aynıdır.

İki istek ayrı iş parçacıklarında, ayrı veritabanı bağlantılarıyla gönderilir. Test, talebin
kilidini önce kendisi alır; iki istek de kilitte beklerken bırakır. Çakışma böylece kesindir
ve hangi isteğin önce geldiği bilinir.
"""
import contextlib
import itertools
import time
from concurrent.futures import ThreadPoolExecutor

import psycopg
import pytest

import ayar
from conftest import (GOREVLI, GOREVLI2, MUSTERI, MUSTERI2, TEKNISYEN, TEKNISYEN2, TEST_DB, YONETICI,
                      Tarayici, teklif_no)

SIRALAR = pytest.mark.parametrize("ters", [False, True], ids=["once_ilk", "once_ikinci"])
_seri = itertools.count(1)


def _bekleyen(db, n):
    """Kilitte bekleyen istek sayısı n olana kadar bekler."""
    son = time.monotonic() + 5
    while time.monotonic() < son:
        if db.execute("""SELECT count(*) AS n FROM pg_stat_activity
                          WHERE datname = %s AND wait_event_type = 'Lock'""", (TEST_DB,)).fetchone()["n"] >= n:
            return
        time.sleep(0.01)
    raise AssertionError(f"{n} istek kilitte beklemedi; çakışma oluşmadı")


@contextlib.contextmanager
def _kilit(sorgu, deger):
    with psycopg.connect(**ayar.baglanti_bilgisi(TEST_DB)) as c:
        c.execute(sorgu, deger)
        yield
        c.rollback()


def yaristir(db, istekler, ters, sorgu, deger, sirali=True):
    """İki isteği verilen sırayla kilide sokar ve birlikte bırakır; (kazanan, kaybedenin sayfası) döner."""
    sira = [1, 0] if ters else [0, 1]
    with ThreadPoolExecutor(2) as havuz:
        with _kilit(sorgu, deger):
            isler = {}
            for n, i in enumerate(sira, 1):
                isler[i] = havuz.submit(istekler[i])
                _bekleyen(db, n)
        yanit = [isler[i].result(timeout=15) for i in (0, 1)]
    assert sorted(y.status_code for y in yanit) == [302, 422]
    kazanan = [y.status_code for y in yanit].index(302)
    if sirali:
        assert kazanan == sira[0]  # satır kilidi geliş sırasını korur
    return kazanan, yanit[1 - kazanan].text


def talepte(db, no, istekler, ters):
    return yaristir(db, istekler, ters, "SELECT 1 FROM service_request WHERE request_id = %s FOR UPDATE", (no,))


def gecmis(db, no, *durumlar):
    return [s["new_status"] for s in db.execute(
        "SELECT new_status FROM status_history WHERE request_id = %s AND new_status = ANY(%s)",
        (no, list(durumlar))).fetchall()]


@SIRALAR
def test_TC_E01_kabul_ve_revizyon(app, kisi, talep, db, durum, ters):
    no = talep("QUOTED")
    q = teklif_no(db, no)
    m, t = kisi(MUSTERI), kisi(TEKNISYEN)
    kazanan, ileti = talepte(db, no, [
        lambda: m.post(f"/talepler/{no}/karar", karar="kabul", teklif=q),
        lambda: t.post(f"/talepler/{no}/revize", teklif=q, tutar="900", gun=2, aciklama="İndirimli")], ters)
    teklifler = [(x["version"], x["status"]) for x in db.execute(
        "SELECT version, status FROM quote WHERE request_id = %s ORDER BY version", (no,)).fetchall()]
    if kazanan == 0:
        assert (durum(no), teklifler) == ("IN_REPAIR", [(1, "ACCEPTED")])
        assert "Bu işlem yapılamaz" in ileti
    else:
        assert (durum(no), teklifler) == ("QUOTED", [(1, "SUPERSEDED"), (2, "PENDING")])
        assert "Bu teklif artık geçerli değil" in ileti


@SIRALAR
def test_TC_E02_iki_odeme(kisi, talep, db, ters):
    no = talep("REPAIRED")
    a, b = kisi(GOREVLI), kisi(GOREVLI2)
    kazanan, ileti = talepte(db, no, [
        lambda: a.post(f"/talepler/{no}/odeme", yontem="CARD"),
        lambda: b.post(f"/talepler/{no}/odeme", yontem="CASH")], ters)
    odemeler = db.execute("SELECT received_by, method FROM payment WHERE request_id = %s", (no,)).fetchall()
    assert [tuple(o.values()) for o in odemeler] == [[(GOREVLI, "CARD"), (GOREVLI2, "CASH")][kazanan]]
    assert "Bu talebin ödemesi zaten alınmış" in ileti


@SIRALAR
def test_TC_E03_iki_atama(kisi, talep, db, ters):
    no = talep()
    a, b = kisi(GOREVLI), kisi(GOREVLI2)
    kazanan, ileti = talepte(db, no, [
        lambda: a.post(f"/talepler/{no}/ata", teknisyen=TEKNISYEN),
        lambda: b.post(f"/talepler/{no}/ata", teknisyen=TEKNISYEN2)], ters)
    t = db.execute("SELECT technician_id FROM service_request WHERE request_id = %s", (no,)).fetchone()
    assert t["technician_id"] == (TEKNISYEN, TEKNISYEN2)[kazanan]
    assert gecmis(db, no, "ASSIGNED") == ["ASSIGNED"]
    assert "Bu işlem yapılamaz" in ileti


@SIRALAR
def test_TC_E04_kabul_ve_ret(app, talep, db, durum, ters):
    no = talep("QUOTED")
    q = teklif_no(db, no)
    sekme1, sekme2 = Tarayici(app, db, MUSTERI), Tarayici(app, db, MUSTERI)
    kazanan, ileti = talepte(db, no, [
        lambda: sekme1.post(f"/talepler/{no}/karar", karar="kabul", teklif=q),
        lambda: sekme2.post(f"/talepler/{no}/karar", karar="ret", teklif=q)], ters)
    son = ("IN_REPAIR", "CLOSED_REJECTED")[kazanan]
    assert durum(no) == son and gecmis(db, no, "IN_REPAIR", "CLOSED_REJECTED") == [son]
    assert "Bu işlem yapılamaz" in ileti


@SIRALAR
def test_TC_E05_ayni_seri_numarasi(kisi, db, ters):
    seri = f"YARIS-{next(_seri)}"
    form = dict(cihaz="yeni", tur="Tablet", marka="Test", model="T1", seri=seri, ariza="Açılmıyor")
    a, b = kisi(MUSTERI), kisi(MUSTERI2)
    # Kilit: aynı seri numarasının henüz kesinleşmemiş kaydı; geri alınınca iki istek yarışır.
    kazanan, ileti = yaristir(
        db, [lambda: a.post("/talepler/yeni", **form), lambda: b.post("/talepler/yeni", **form)], ters,
        "INSERT INTO device (customer_id, device_type, brand, model, serial_no) VALUES (%s, 'x', 'x', 'x', %s)",
        (MUSTERI, seri), sirali=False)  # benzersizlik denetiminde PostgreSQL sıra garantisi vermez
    kayit = db.execute("""SELECT d.customer_id, count(r.request_id) AS talep FROM device d
                            LEFT JOIN service_request r USING (device_id)
                           WHERE d.serial_no = %s GROUP BY d.device_id""", (seri,)).fetchall()
    assert [tuple(k.values()) for k in kayit] == [((MUSTERI, MUSTERI2)[kazanan], 1)]
    assert "Bu seri numarası zaten kayıtlı" in ileti


def test_TC_E06_yirmi_oturum(app, db, talep):
    talep("QUOTED")
    sayfalar = {MUSTERI: ["/talepler", "/bildirimler"], GOREVLI: ["/talepler", "/takip", "/gecikmeler"],
                TEKNISYEN: ["/talepler", "/gecikmeler"], YONETICI: ["/talepler", "/raporlar", "/gecikmeler"]}
    oturumlar = [(Tarayici(app, db, uid), sayfalar[uid]) for uid in list(sayfalar) * 5]

    def gez(o):
        t, yollar = o
        sonuc = []
        for yol in itertools.islice(itertools.cycle(yollar), 10):
            bas = time.perf_counter()
            sonuc.append((t.get(yol).status_code, time.perf_counter() - bas))
        return sonuc

    with ThreadPoolExecutor(20) as havuz:
        sonuc = [s for liste in havuz.map(gez, oturumlar) for s in liste]
    print(f"20 oturum: {len(sonuc)} istek, en yavas {max(s for _, s in sonuc) * 1000:.0f} ms")
    assert len(sonuc) == 200 and {k for k, _ in sonuc} == {200}
