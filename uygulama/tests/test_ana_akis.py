"""FR-01…FR-07 ve FR-12 kabul senaryoları, web istekleri üzerinden."""
from concurrent.futures import ThreadPoolExecutor

import pytest

from conftest import GOREVLI, GOREVLI2, MUSTERI, MUSTERI2, TEKNISYEN, TEKNISYEN2, simdi, teklif_no

YENI = dict(cihaz="yeni", tur="Tablet", marka="A", model="B", ariza="Bozuk")


def say(db, tablo, no):
    return db.execute(f"SELECT count(*) AS n FROM {tablo} WHERE request_id = %s", (no,)).fetchone()["n"]


def test_bastan_sona_teslim(talep, durum, db, kisi):
    no = talep("DELIVERED")
    assert durum(no) == "DELIVERED"
    gecmis = db.execute("SELECT old_status, new_status, changed_by FROM status_history WHERE request_id = %s ORDER BY history_id", (no,)).fetchall()
    assert [(h["old_status"], h["new_status"], h["changed_by"]) for h in gecmis] == [
        (None, "OPENED", MUSTERI), ("OPENED", "ASSIGNED", GOREVLI), ("ASSIGNED", "IN_INSPECTION", TEKNISYEN),
        ("IN_INSPECTION", "QUOTED", TEKNISYEN), ("QUOTED", "IN_REPAIR", MUSTERI),
        ("IN_REPAIR", "REPAIRED", TEKNISYEN), ("REPAIRED", "DELIVERED", GOREVLI)]
    o = db.execute("SELECT * FROM payment WHERE request_id = %s", (no,)).fetchone()
    assert str(o["amount"]) == "1250.50" and o["received_by"] == GOREVLI
    assert "1.250,50 TL" in kisi(MUSTERI).get(f"/talepler/{no}").text


# FR-01
def test_eksik_ariza_kaydedilmez(kisi, db):
    once = db.execute("SELECT count(*) AS n FROM device").fetchone()["n"]
    y = kisi(MUSTERI).post("/talepler/yeni", **{**YENI, "ariza": "   ", "seri": "EKSIK-1"})
    assert y.status_code == 422 and "Arıza açıklaması boş bırakılamaz" in y.text
    assert 'value="EKSIK-1"' in y.text  # yazılanlar kaybolmaz
    assert db.execute("SELECT count(*) AS n FROM device").fetchone()["n"] == once


@pytest.mark.parametrize("alan", ["tur", "marka", "model", "seri"])
def test_eksik_cihaz_bilgisi(kisi, alan):
    y = kisi(MUSTERI).post("/talepler/yeni", **{**YENI, "seri": "EKSIK-2", alan: ""})
    assert y.status_code == 422


def test_kayitli_cihazla_talep(kisi, db):
    y = kisi(MUSTERI).post("/talepler/yeni", cihaz=1, ariza="Yine bozuldu")
    assert y.status_code == 302
    assert db.execute("SELECT count(*) AS n FROM device WHERE serial_no = 'LNV-E14-88213'").fetchone()["n"] == 1


def test_baskasinin_cihazi_ve_serisi(kisi):
    assert kisi(MUSTERI2).post("/talepler/yeni", cihaz=1, ariza="x").status_code == 422
    y = kisi(MUSTERI2).post("/talepler/yeni", **YENI, seri="LNV-E14-88213")
    assert y.status_code == 422 and "zaten kayıtlı" in y.text


# FR-02
@pytest.mark.parametrize("hedef", [MUSTERI, GOREVLI, 9999, "", "abc"])
def test_teknisyen_olmayana_atanmaz(kisi, talep, durum, hedef):
    no = talep()
    assert kisi(GOREVLI).post(f"/talepler/{no}/ata", teknisyen=hedef).status_code == 422
    assert durum(no) == "OPENED"


# FR-03
def test_baska_teknisyen_inceleyemez(kisi, talep, durum):
    no = talep("ASSIGNED")
    assert kisi(TEKNISYEN2).post(f"/talepler/{no}/incele").status_code == 404
    assert durum(no) == "ASSIGNED"


@pytest.mark.parametrize("tutar", ["0", "-50", "", "abc", "NaN", "Infinity", "1e99", "10,555", "100000000"])
def test_gecersiz_tutar(kisi, talep, durum, db, tutar):
    no = talep("IN_INSPECTION")
    y = kisi(TEKNISYEN).post(f"/talepler/{no}/teklif", tutar=tutar, gun=3, aciklama="x")
    assert y.status_code == 422 and durum(no) == "IN_INSPECTION" and say(db, "quote", no) == 0


@pytest.mark.parametrize("form", [{"gun": 0, "aciklama": "x"}, {"gun": "", "aciklama": "x"}, {"gun": 2, "aciklama": " "}])
def test_eksik_teklif(kisi, talep, db, form):
    no = talep("IN_INSPECTION")
    assert kisi(TEKNISYEN).post(f"/talepler/{no}/teklif", tutar="10", **form).status_code == 422
    assert say(db, "quote", no) == 0


def test_ikinci_teklif_verilemez(kisi, talep, db):
    no = talep("QUOTED")
    assert kisi(TEKNISYEN).post(f"/talepler/{no}/teklif", tutar="10", gun=1, aciklama="x").status_code == 422
    assert say(db, "quote", no) == 1


# FR-04, FR-05
def test_baskasinin_teklifine_karar_verilemez(kisi, talep, durum, db):
    no = talep("QUOTED")
    y = kisi(MUSTERI2).post(f"/talepler/{no}/karar", karar="kabul", teklif=teklif_no(db, no))
    assert y.status_code == 404 and durum(no) == "QUOTED"


def test_ret_talebi_kapatir_ve_geri_alinamaz(kisi, talep, durum, db):
    no = talep("QUOTED")
    q = teklif_no(db, no)
    assert kisi(MUSTERI).post(f"/talepler/{no}/karar", karar="ret", teklif=q).status_code == 302
    assert durum(no) == "CLOSED_REJECTED"
    assert kisi(MUSTERI).post(f"/talepler/{no}/karar", karar="kabul", teklif=q).status_code == 422
    assert kisi(TEKNISYEN).post(f"/talepler/{no}/onarildi").status_code == 422
    assert durum(no) == "CLOSED_REJECTED"
    assert kisi(MUSTERI).get(f"/talepler/{no}").status_code == 200


def test_eski_ya_da_yabanci_teklif_numarasi_reddedilir(kisi, talep, durum):
    no = talep("QUOTED")
    assert kisi(MUSTERI).post(f"/talepler/{no}/karar", karar="kabul", teklif=1).status_code == 422
    assert durum(no) == "QUOTED"


def test_kabul_edilmeden_onarim_bitirilemez(kisi, talep, durum):
    no = talep("QUOTED")
    assert kisi(TEKNISYEN).post(f"/talepler/{no}/onarildi").status_code == 422
    assert durum(no) == "QUOTED"


# FR-06, FR-12
def test_ayni_dakikada_odeme_ve_teslim(talep, db):
    """Teslim saati dakikaya yuvarlanır; ödemeden önceye düşmemeli."""
    no = talep("DELIVERED")
    s = db.execute("SELECT delivered_at, paid_at FROM service_request JOIN payment USING (request_id) WHERE request_id = %s", (no,)).fetchone()
    assert s["delivered_at"] >= s["paid_at"]


def test_erken_teslim_ve_erken_odeme(kisi, talep, durum, db):
    no = talep("IN_REPAIR")
    assert kisi(GOREVLI).post(f"/talepler/{no}/teslim", teslim_tarihi=simdi()).status_code == 422
    assert kisi(GOREVLI).post(f"/talepler/{no}/odeme", yontem="CASH").status_code == 422
    assert durum(no) == "IN_REPAIR" and say(db, "payment", no) == 0


def test_odemesiz_teslim(kisi, talep, durum):
    no = talep("REPAIRED")
    y = kisi(GOREVLI).post(f"/talepler/{no}/teslim", teslim_tarihi=simdi())
    assert y.status_code == 422 and "Ödeme alınmadan" in y.text and durum(no) == "REPAIRED"


def test_tanimsiz_yontem_ve_ikinci_odeme(kisi, talep, db):
    no = talep("REPAIRED")
    assert kisi(GOREVLI).post(f"/talepler/{no}/odeme", yontem="CEK").status_code == 422
    # Formdan gönderilen tutar dikkate alınmaz.
    assert kisi(GOREVLI).post(f"/talepler/{no}/odeme", yontem="CASH", tutar="1").status_code == 302
    assert kisi(GOREVLI).post(f"/talepler/{no}/odeme", yontem="CASH").status_code == 422
    assert str(db.execute("SELECT amount FROM payment WHERE request_id = %s", (no,)).fetchone()["amount"]) == "1250.50"


@pytest.mark.parametrize("zaman", ["", "dün", simdi(days=1), simdi(days=-1)])
def test_gecersiz_teslim_tarihi(kisi, talep, durum, zaman):
    no = talep("ODENDI")
    assert kisi(GOREVLI).post(f"/talepler/{no}/teslim", teslim_tarihi=zaman).status_code == 422
    assert durum(no) == "REPAIRED"


def test_ayni_anda_iki_atama_yalnizca_biri_gecer(kisi, talep, db):
    no = talep()
    a, b = kisi(GOREVLI), kisi(GOREVLI2)
    with ThreadPoolExecutor(2) as p:
        isler = [p.submit(k.post, f"/talepler/{no}/ata", teknisyen=t) for k, t in ((a, TEKNISYEN), (b, TEKNISYEN2))]
        assert sorted(i.result().status_code for i in isler) == [302, 422]
    assert say(db, "status_history", no) == 2


def test_html_icerigi_etkisizlestirilir(kisi):
    y = kisi(MUSTERI).post("/talepler/yeni", cihaz=1, ariza="<script>alert(1)</script>")
    metin = kisi(MUSTERI).get(y.location).text
    assert "<script>alert(1)" not in metin and "&lt;script&gt;" in metin


def test_tum_ornek_talepler_her_rolde_acilir(kisi, db):
    for uid in (GOREVLI, 11):
        for no in range(1, 11):
            assert kisi(uid).get(f"/talepler/{no}").status_code == 200
