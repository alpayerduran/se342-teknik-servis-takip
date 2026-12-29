"""Yeni modül: gecikme uyarısı (FR-14, FR-15, BR-15, BR-16)."""
import psycopg
from flask import Blueprint, g, render_template

from .db import baglanti
from .giris import rol_gerekli

bp = Blueprint("gecikme", __name__)

GOREBILEN = ("SERVICE_AGENT", "MANAGER", "TECHNICIAN")


def _kosul():
    """BR-16: teknisyen yalnızca kendi taleplerinin uyarısını görür."""
    k = g.kullanici
    if k["role"] == "TECHNICIAN":
        return " WHERE x.technician_id = %s", (k["user_id"],)
    return "", ()


def sayi():
    """Menüdeki sayaç. Hata sayfasında da çağrılır; bağlantı kopuksa sayfayı düşürmez (S-01)."""
    kosul, deger = _kosul()
    try:
        return baglanti().execute(f"SELECT count(*) AS n FROM fn_gecikmeler() x{kosul}", deger).fetchone()["n"]
    except psycopg.OperationalError:
        return 0


def talebin_uyarisi(talep_id):
    if g.kullanici["role"] not in GOREBILEN:
        return None
    return baglanti().execute(
        "SELECT x.*, LOCALTIMESTAMP - x.son_tarih AS gecikme FROM fn_gecikmeler() x WHERE x.request_id = %s",
        (talep_id,)).fetchone()


def sure(fark):
    """Gecikme süresi: tam gün; bir günden kısaysa saat."""
    if fark.days:
        return f"{fark.days} gün"
    saat = fark.seconds // 3600
    return f"{saat} saat" if saat else "1 saatten az"


def uyari_metni(x):
    """Gün sayısı uyarının kendi verisinden gelir; süre yalnızca fn_karar_suresi()'nde tanımlıdır (S-03)."""
    if x["tur"] == "ONARIM":
        return "Onarım tahmini süreyi aştı"
    return f"Teklif {(x['son_tarih'] - x['baslangic']).days} günden uzun süredir karar bekliyor"


@bp.get("/gecikmeler")
@rol_gerekli(*GOREBILEN)
def liste():
    kosul, deger = _kosul()
    satirlar = baglanti().execute(
        f"""SELECT x.*, LOCALTIMESTAMP - x.son_tarih AS gecikme, d.brand, d.model,
                   m.full_name AS musteri, m.phone, t.full_name AS teknisyen
              FROM fn_gecikmeler() x
              JOIN service_request r ON r.request_id = x.request_id
              JOIN device d          ON d.device_id = r.device_id
              JOIN app_user m        ON m.user_id = d.customer_id
              JOIN app_user t        ON t.user_id = x.technician_id
            {kosul} ORDER BY x.son_tarih, x.request_id""", deger).fetchall()
    return render_template("gecikmeler.html", gecikmeler=satirlar)


def init_app(app):
    app.jinja_env.filters.update(sure=sure, uyari_metni=uyari_metni)
    app.jinja_env.globals.update(gecikme_sayisi=sayi, GECIKME_GOREBILEN=GOREBILEN)
