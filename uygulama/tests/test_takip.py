"""FR-08…FR-11 ve FR-13 kabul senaryoları, web istekleri üzerinden."""
import re
from concurrent.futures import ThreadPoolExecutor

import pytest

from conftest import (GOREVLI, GOREVLI2, MUSTERI, MUSTERI2, TEKNISYEN, TEKNISYEN2,
                      YONETICI, teklif_no)

BOS_TEKNISYEN = 5  # seed'de üzerinde açık iş yok
ACIK = "status NOT IN ('DELIVERED', 'CLOSED_REJECTED')"


def talep_nolari(html):
    return [int(n) for n in re.findall(r'href="/talepler/(\d+)"', html)]


def bolumler(html):
    """İş takibi sayfasının iki listesi: açık işler, bekleyen teklifler."""
    a, b = html.split("Müşteri kararı bekleyen")
    return talep_nolari(a), talep_nolari(b)


def devret(k, no, onceki=TEKNISYEN, yeni=TEKNISYEN2, gerekce="İzinli"):
    return k.post(f"/talepler/{no}/yeniden-ata", onceki=onceki, teknisyen=yeni, gerekce=gerekce)


def revize(k, db, no, tutar="900", **ek):
    form = {"teklif": teklif_no(db, no), "tutar": tutar, "gun": 2, "aciklama": "Uygun fiyatlı parça", **ek}
    return k.post(f"/talepler/{no}/revize", **form)


def teklifler(db, no):
    return [(q["version"], q["status"], str(q["amount"])) for q in db.execute(
        "SELECT * FROM quote WHERE request_id = %s ORDER BY version", (no,)).fetchall()]


# Yetki (SRS 2.1)
@pytest.mark.parametrize("yol,izinli", [("/takip", {GOREVLI, YONETICI}), ("/raporlar", {YONETICI}),
                                        ("/bildirimler", {GOREVLI, TEKNISYEN, MUSTERI, YONETICI})])
def test_sayfa_yetkileri(app, kisi, yol, izinli):
    assert app.test_client().get(yol).location == "/giris"
    for uid in (GOREVLI, TEKNISYEN, MUSTERI, YONETICI):
        assert kisi(uid).get(yol).status_code == (200 if uid in izinli else 403)
        assert (f'href="{yol}"' in kisi(uid).get("/talepler").text) == (uid in izinli)  # menü


def test_devir_ve_revizyon_yetkisi(kisi, talep, durum):
    atanmis, teklifli = talep("ASSIGNED"), talep("QUOTED")
    for uid in (TEKNISYEN, MUSTERI, YONETICI):
        assert devret(kisi(uid), atanmis).status_code == 403
    for uid in (GOREVLI, MUSTERI, YONETICI):
        assert kisi(uid).post(f"/talepler/{teklifli}/revize").status_code == 403


# FR-08
def test_acik_isler_yalnizca_secilen_teknisyenin(kisi, talep, db):
    acik, kapali = talep("IN_REPAIR"), talep("DELIVERED")
    beklenen = [r["request_id"] for r in db.execute(
        f"SELECT request_id FROM service_request WHERE technician_id = %s AND {ACIK} ORDER BY created_at, request_id",
        (TEKNISYEN,)).fetchall()]
    isler, _ = bolumler(kisi(GOREVLI).get(f"/takip?teknisyen={TEKNISYEN}").text)
    assert isler == beklenen and acik in isler and kapali not in isler
    assert talep_nolari(kisi(TEKNISYEN).get("/talepler").text) == beklenen


def test_isi_olmayan_teknisyen(kisi):
    y = kisi(YONETICI).get(f"/takip?teknisyen={BOS_TEKNISYEN}")
    assert y.status_code == 200 and "Burak Şahin üzerinde açık iş yok." in y.text


@pytest.mark.parametrize("deger", ["abc", "1", "99999999999999", "-3"])
def test_gecersiz_teknisyen_suzgeci(kisi, deger):
    assert kisi(GOREVLI).get(f"/takip?teknisyen={deger}").status_code == 404


def test_yalnizca_bekleyen_teklifler_eskiden_yeniye(kisi, talep, db):
    bekleyen, kabul = talep("QUOTED"), talep("IN_REPAIR")
    _, liste = bolumler(kisi(GOREVLI).get("/takip").text)
    assert bekleyen in liste and kabul not in liste
    assert liste == [r["request_id"] for r in db.execute(
        "SELECT request_id FROM quote WHERE status = 'PENDING' ORDER BY created_at, quote_id").fetchall()]


# FR-09
@pytest.mark.parametrize("hedef", ["ASSIGNED", "IN_INSPECTION"])
def test_gecerli_devir(kisi, talep, durum, db, hedef):
    no = talep(hedef)
    assert devret(kisi(GOREVLI), no).status_code == 302
    assert durum(no) == hedef
    a = db.execute("SELECT * FROM assignment_history WHERE request_id = %s", (no,)).fetchall()
    assert [(x["old_technician_id"], x["new_technician_id"], x["changed_by"], x["reason"]) for x in a] == [
        (TEKNISYEN, TEKNISYEN2, GOREVLI, "İzinli")]
    assert kisi(TEKNISYEN).get(f"/talepler/{no}").status_code == 404
    assert kisi(TEKNISYEN2).get(f"/talepler/{no}").status_code == 200
    b = db.execute("SELECT user_id FROM notification WHERE request_id = %s AND event = 'REASSIGNED'", (no,)).fetchall()
    assert [x["user_id"] for x in b] == [TEKNISYEN2]
    # Gerekçe servis içidir.
    assert "İzinli" in kisi(YONETICI).get(f"/talepler/{no}").text
    assert "İzinli" not in kisi(MUSTERI).get(f"/talepler/{no}").text


def test_geri_devir(kisi, talep, db):
    no = talep("ASSIGNED")
    assert devret(kisi(GOREVLI), no).status_code == 302
    assert devret(kisi(GOREVLI2), no, TEKNISYEN2, TEKNISYEN).status_code == 302
    assert kisi(TEKNISYEN).post(f"/talepler/{no}/incele").status_code == 302


@pytest.mark.parametrize("hedef,ek", [
    ("ASSIGNED", {"gerekce": "  "}), ("ASSIGNED", {"yeni": TEKNISYEN}), ("ASSIGNED", {"yeni": YONETICI}),
    ("ASSIGNED", {"yeni": ""}), ("ASSIGNED", {"onceki": BOS_TEKNISYEN}), ("QUOTED", {}), ("OPENED", {})])
def test_gecersiz_devir(kisi, talep, db, hedef, ek):
    no = talep(hedef)
    once = db.execute("SELECT technician_id FROM service_request WHERE request_id = %s", (no,)).fetchone()
    assert devret(kisi(GOREVLI), no, **ek).status_code == 422
    assert db.execute("SELECT technician_id FROM service_request WHERE request_id = %s", (no,)).fetchone() == once
    assert not db.execute("SELECT 1 FROM assignment_history WHERE request_id = %s", (no,)).fetchone()


def test_ayni_anda_iki_devir(kisi, talep, db):
    no = talep("ASSIGNED")
    a, b = kisi(GOREVLI), kisi(GOREVLI2)
    with ThreadPoolExecutor(2) as p:
        isler = [p.submit(devret, k, no, TEKNISYEN, t) for k, t in ((a, TEKNISYEN2), (b, BOS_TEKNISYEN))]
        assert sorted(i.result().status_code for i in isler) == [302, 422]


# FR-10
def test_revizyon_ve_surum_siniri(kisi, talep, durum, db):
    no = talep("QUOTED")
    ilk = teklif_no(db, no)
    assert revize(kisi(TEKNISYEN), db, no, "900").status_code == 302
    assert teklifler(db, no) == [(1, "SUPERSEDED", "1250.50"), (2, "PENDING", "900.00")] and durum(no) == "QUOTED"
    # Müşteri eski sürümü kabul edemez.
    assert kisi(MUSTERI).post(f"/talepler/{no}/karar", karar="kabul", teklif=ilk).status_code == 422
    assert revize(kisi(TEKNISYEN), db, no, "800,25").status_code == 302
    y = revize(kisi(TEKNISYEN), db, no, "700")
    assert y.status_code == 422 and "en fazla 3" in y.text
    assert teklifler(db, no)[-1] == (3, "PENDING", "800.25") and len(teklifler(db, no)) == 3
    assert kisi(MUSTERI).post(f"/talepler/{no}/karar", karar="kabul", teklif=teklif_no(db, no)).status_code == 302
    assert durum(no) == "IN_REPAIR"


@pytest.mark.parametrize("ek", [{"tutar": "0"}, {"tutar": "abc"}, {"gun": 0}, {"aciklama": " "}, {"teklif": 1}, {"teklif": ""},
                                {"tutar": "1250,5", "gun": 3, "aciklama": "Ekran değişimi"}])
def test_gecersiz_revizyon(kisi, talep, db, ek):
    no = talep("QUOTED")
    assert revize(kisi(TEKNISYEN), db, no, **ek).status_code == 422
    assert teklifler(db, no) == [(1, "PENDING", "1250.50")]


def test_revizyon_yanlis_kisi_ve_yanlis_durum(kisi, talep, db):
    no, onarimda = talep("QUOTED"), talep("IN_REPAIR")
    assert revize(kisi(TEKNISYEN2), db, no).status_code == 404
    assert revize(kisi(TEKNISYEN), db, onarimda).status_code == 422
    assert len(teklifler(db, no)) == len(teklifler(db, onarimda)) == 1


def test_ayni_anda_revizyon_ve_kabul(kisi, talep, db, durum):
    """Müşteri görmediği bir tutarı asla kabul etmiş olmaz."""
    no = talep("QUOTED")
    ilk, t, m = teklif_no(db, no), kisi(TEKNISYEN), kisi(MUSTERI)
    with ThreadPoolExecutor(2) as p:
        r = p.submit(revize, t, db, no, "9000", teklif=ilk)
        k = p.submit(m.post, f"/talepler/{no}/karar", karar="kabul", teklif=ilk)
        assert sorted([r.result().status_code, k.result().status_code]) == [302, 422]
    son = teklifler(db, no)
    assert son == [(1, "ACCEPTED", "1250.50")] or son == [(1, "SUPERSEDED", "1250.50"), (2, "PENDING", "9000.00")]


# FR-11
def bildirim(db, uid, no):
    return db.execute("SELECT * FROM notification WHERE user_id = %s AND request_id = %s ORDER BY notification_id",
                      (uid, no)).fetchall()


def test_bildirimler_olusur_ve_turkce_gorunur(kisi, talep, db):
    no = talep("QUOTED")
    revize(kisi(TEKNISYEN), db, no, "1900,50")
    assert [b["event"] for b in bildirim(db, TEKNISYEN, no)] == ["ASSIGNED"]
    assert [b["event"] for b in bildirim(db, MUSTERI, no)] == ["STATUS_CHANGED"] * 3 + ["QUOTE_READY", "QUOTE_REVISED"]
    html = kisi(MUSTERI).get("/bildirimler").text
    for metin in (f"Talep #{no} durumu: Atandı", f"Talep #{no} için fiyat teklifi hazır", "1.900,50 TL"):
        assert metin in html
    assert not re.search(r"durumu: [A-Z_]{3,}<", html)


def test_okundu_isaretleme(kisi, talep, db):
    no = talep("ASSIGNED")
    b = bildirim(db, MUSTERI, no)[-1]
    yol = f"/bildirimler/{b['notification_id']}/oku"
    assert kisi(MUSTERI2).post(yol).status_code == 404
    assert bildirim(db, MUSTERI, no)[-1]["read_at"] is None
    y = kisi(MUSTERI).post(yol, ac="1")
    assert y.location == f"/talepler/{no}"
    ilk = bildirim(db, MUSTERI, no)[-1]["read_at"]
    assert ilk is not None
    assert kisi(MUSTERI).post(yol).status_code == 302  # yineleme hata vermez, zamanı değiştirmez
    assert bildirim(db, MUSTERI, no)[-1]["read_at"] == ilk
    assert yol not in kisi(MUSTERI).get("/bildirimler").text
    assert f"Talep #{no} durumu: Atandı" in kisi(MUSTERI).get("/bildirimler?tumu=1").text


def test_hepsini_oku_sonradan_geleni_ve_baskasini_etkilemez(kisi, talep, db):
    no = talep("OPENED")
    son = bildirim(db, MUSTERI, no)[-1]["notification_id"]
    kisi(GOREVLI).post(f"/talepler/{no}/ata", teknisyen=TEKNISYEN)
    diger = db.execute("SELECT count(*) AS n FROM notification WHERE user_id <> %s AND read_at IS NULL", (MUSTERI,)).fetchone()
    assert kisi(MUSTERI).post("/bildirimler/hepsini-oku", son=son).status_code == 302
    assert [b["read_at"] is None for b in bildirim(db, MUSTERI, no)] == [False, True]
    assert db.execute("SELECT count(*) AS n FROM notification WHERE user_id <> %s AND read_at IS NULL", (MUSTERI,)).fetchone() == diger
    assert kisi(MUSTERI).post("/bildirimler/hepsini-oku").status_code == 400


def test_devredilen_isin_bildirimi_eski_teknisyende_baglantisiz(kisi, talep):
    no = talep("ASSIGNED")
    devret(kisi(GOREVLI), no)
    html = kisi(TEKNISYEN).get("/bildirimler").text
    satir = next(s for s in html.split("<li") if f"Talep #{no} " in s)
    assert "Talebi aç" not in satir and "Okundu" in satir


# FR-13
def test_raporlar_kayitlarla_ayni(kisi, talep, db):
    talep("DELIVERED")
    html = kisi(YONETICI).get("/raporlar").text
    duz = re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", html))
    for t in db.execute(f"""SELECT u.full_name, count(r.request_id) FILTER (WHERE r.{ACIK}) AS n
                              FROM app_user u LEFT JOIN service_request r ON r.technician_id = u.user_id
                             WHERE u.role = 'TECHNICIAN' GROUP BY u.user_id""").fetchall():
        assert f"{t['full_name']} {t['n']} " in duz
    o = db.execute("SELECT count(*) AS n, sum(amount) AS t FROM payment").fetchone()
    toplam = f"{o['t']:,.2f}".translate(str.maketrans(",.", ".,"))
    assert f"Toplam {o['n']} {toplam} TL" in duz
    q = db.execute("SELECT count(*) FILTER (WHERE status = 'ACCEPTED') AS k, count(*) FILTER (WHERE status = 'REJECTED') AS r FROM quote").fetchone()
    assert f"Kabul edilen {q['k']} Reddedilen {q['r']} " in duz
    assert "%" + f"{100 * q['k'] / (q['k'] + q['r']):.1f}".replace(".", ",") in duz


def test_yoneticiye_is_atanamaz(kisi, talep, durum):
    no = talep()
    assert kisi(GOREVLI).post(f"/talepler/{no}/ata", teknisyen=YONETICI).status_code == 422
    assert durum(no) == "OPENED"
