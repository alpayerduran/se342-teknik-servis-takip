"""Testler kendi veritabanında çalışır; uygulama ve vize verisine dokunmaz."""
import datetime
import itertools
import os
import re

import psycopg
import pytest
from psycopg.rows import dict_row

import ayar
import kur
from servis import create_app

# Ek ad verilirse test dosyaları ayrı veritabanlarında aynı anda çalışabilir.
TEST_DB = "servis_takip_uygulama_test" + os.environ.get("TEST_EK", "")
GOREVLI, GOREVLI2, TEKNISYEN, TEKNISYEN2 = 1, 2, 3, 4
MUSTERI, MUSTERI2, YONETICI = 6, 7, 11
_seri = itertools.count(1)


@pytest.fixture(scope="session")
def app():
    kur.kur(TEST_DB, sifirla=True)
    with psycopg.connect(**ayar.baglanti_bilgisi(TEST_DB), autocommit=True) as c:
        # Test verisi kalıcı olmak zorunda değil; diske yazma beklenmez. Kural denetimleri aynı kalır.
        c.execute(f'ALTER DATABASE "{TEST_DB}" SET synchronous_commit = off')
    return create_app({"TESTING": True, "DB_ADI": TEST_DB, "SECRET_KEY": "test"})


@pytest.fixture(scope="session")
def db(app):
    with psycopg.connect(**ayar.baglanti_bilgisi(TEST_DB), autocommit=True, row_factory=dict_row) as c:
        yield c


class Tarayici:
    """Giriş yapmış bir kullanıcının tarayıcısı; formlardaki CSRF kodunu kendisi ekler."""

    def __init__(self, app, db, user_id):
        self.c = app.test_client()
        eposta = db.execute("SELECT email FROM app_user WHERE user_id = %s", (user_id,)).fetchone()["email"]
        y = self.post("/giris", eposta=eposta, sifre=ayar.DEMO_SIFRE)
        assert y.status_code == 302, y.text

    def kod(self):
        with self.c.session_transaction() as s:
            s.setdefault("csrf", "k")
            s.pop("_flashes", None)  # izlenmeyen yönlendirmelerin iletileri birikmesin
            return s["csrf"]

    def get(self, yol):
        return self.c.get(yol)

    def post(self, yol, **form):
        return self.c.post(yol, data={"csrf": self.kod(), **form})


@pytest.fixture(scope="session")
def kisi(app, db):
    acik = {}
    return lambda uid: acik.setdefault(uid, Tarayici(app, db, uid))


@pytest.fixture
def durum(db):
    return lambda no: db.execute("SELECT status FROM service_request WHERE request_id = %s", (no,)).fetchone()["status"]


@pytest.fixture
def talep(kisi, db):
    """İstenen duruma kadar web üzerinden ilerletilmiş yeni bir talep açar."""
    def yap(hedef="OPENED"):
        y = kisi(MUSTERI).post("/talepler/yeni", cihaz="yeni", tur="Tablet", marka="Test", model="T1",
                               seri=f"TEST-{next(_seri)}", ariza="Ekran açılmıyor")
        no = int(re.search(r"/talepler/(\d+)$", y.location).group(1))
        adimlar = [
            ("ASSIGNED", GOREVLI, "ata", lambda: {"teknisyen": TEKNISYEN}),
            ("IN_INSPECTION", TEKNISYEN, "incele", dict),
            ("QUOTED", TEKNISYEN, "teklif", lambda: {"tutar": "1250,50", "gun": 3, "aciklama": "Ekran değişimi"}),
            ("IN_REPAIR", MUSTERI, "karar", lambda: {"karar": "kabul", "teklif": teklif_no(db, no)}),
            ("REPAIRED", TEKNISYEN, "onarildi", dict),
            ("ODENDI", GOREVLI, "odeme", lambda: {"yontem": "CARD"}),
            ("DELIVERED", GOREVLI, "teslim", lambda: {"teslim_tarihi": simdi()}),
        ]
        if hedef != "OPENED":
            for ad, uid, islem, form in adimlar:
                y = kisi(uid).post(f"/talepler/{no}/{islem}", **form())
                assert y.status_code == 302, y.text
                if ad == hedef:
                    break
        return no
    return yap


def teklif_no(db, no):
    return db.execute("SELECT quote_id FROM quote WHERE request_id = %s ORDER BY version DESC", (no,)).fetchone()["quote_id"]


def simdi(**fark):
    return (datetime.datetime.now() + datetime.timedelta(**fark)).strftime("%Y-%m-%dT%H:%M")
