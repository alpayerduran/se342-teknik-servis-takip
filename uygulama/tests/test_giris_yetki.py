"""Giriş, oturum ve SRS 2.1 yetki matrisi."""
import pytest

import ayar
from conftest import (GOREVLI, MUSTERI, MUSTERI2, TEKNISYEN, TEKNISYEN2, YONETICI, Tarayici)


def test_girissiz_sayfa_giris_ekranina_gider(app):
    for yol in ("/", "/talepler", "/talepler/1", "/talepler/yeni"):
        y = app.test_client().get(yol)
        assert y.status_code == 302 and y.location == "/giris"


@pytest.mark.parametrize("eposta,sifre", [
    ("ayse.yilmaz@mail.example", "yanlis"), ("yok@mail.example", ayar.DEMO_SIFRE),
    ("", ""), ("' OR 1=1 --", "x")])
def test_hatali_giris(app, eposta, sifre):
    c = app.test_client()
    with c.session_transaction() as s:
        s["csrf"] = "k"
    y = c.post("/giris", data={"csrf": "k", "eposta": eposta, "sifre": sifre})
    assert y.status_code == 401 and "E-posta veya şifre hatalı" in y.text
    assert c.get("/talepler").status_code == 302


def test_sifre_acik_saklanmaz(db):
    satirlar = db.execute("SELECT password_hash FROM user_credential").fetchall()
    assert len(satirlar) == 11
    assert all(ayar.DEMO_SIFRE not in s["password_hash"] for s in satirlar)
    assert len({s["password_hash"] for s in satirlar}) == 11  # her kullanıcıya ayrı tuz


def test_cikis_oturumu_kapatir(app, db):
    k = Tarayici(app, db, MUSTERI)
    assert k.get("/talepler").status_code == 200
    k.post("/cikis")
    assert k.get("/talepler").status_code == 302


def test_csrf_kodu_olmayan_form_reddedilir(kisi, talep, durum):
    no = talep()
    y = kisi(GOREVLI).c.post(f"/talepler/{no}/ata", data={"teknisyen": TEKNISYEN})
    assert y.status_code == 400 and durum(no) == "OPENED"


@pytest.mark.parametrize("hedef,islem,izinli", [
    ("OPENED", "ata", GOREVLI), ("ASSIGNED", "incele", TEKNISYEN), ("IN_INSPECTION", "teklif", TEKNISYEN),
    ("QUOTED", "karar", MUSTERI), ("IN_REPAIR", "onarildi", TEKNISYEN),
    ("REPAIRED", "odeme", GOREVLI), ("ODENDI", "teslim", GOREVLI)])
def test_islemi_yalnizca_yetkili_rol_yapar(kisi, talep, durum, hedef, islem, izinli):
    no = talep(hedef)
    once = durum(no)
    for uid in {GOREVLI, TEKNISYEN, MUSTERI, YONETICI} - {izinli}:
        assert kisi(uid).post(f"/talepler/{no}/{islem}").status_code == 403
    assert durum(no) == once


def test_talep_acma_yalnizca_musteride(kisi):
    for uid in (GOREVLI, TEKNISYEN, YONETICI):
        assert kisi(uid).get("/talepler/yeni").status_code == 403


def test_talebi_gorebilenler(kisi, talep):
    no = talep("ASSIGNED")
    for uid, kod in ((MUSTERI, 200), (MUSTERI2, 404), (GOREVLI, 200),
                     (TEKNISYEN, 200), (TEKNISYEN2, 404), (YONETICI, 200)):
        assert kisi(uid).get(f"/talepler/{no}").status_code == kod
        baglanti = f'href="/talepler/{no}"' in kisi(uid).get("/talepler").text
        assert baglanti == (kod == 200)


def test_teknisyen_durum_gecmisini_gormez(kisi, talep):
    no = talep("ASSIGNED")
    assert "Durum geçmişi" not in kisi(TEKNISYEN).get(f"/talepler/{no}").text
    for uid in (MUSTERI, GOREVLI, YONETICI):
        assert "Durum geçmişi" in kisi(uid).get(f"/talepler/{no}").text


def test_olmayan_kayit_ve_islem_404(kisi):
    for no in (999999, 99999999999999):
        assert kisi(GOREVLI).get(f"/talepler/{no}").status_code == 404
    assert kisi(GOREVLI).post("/talepler/1/uydurma").status_code == 404
