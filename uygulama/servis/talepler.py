"""Talep sayfaları. Kimin neyi görebildiği SRS 2.1 yetki matrisine göredir."""
import datetime

import psycopg
from flask import (Blueprint, abort, current_app, flash, g, redirect,
                   render_template, request, url_for)

from . import gecikme, islemler
from .db import baglanti
from .giris import rol_gerekli
from .islemler import IslemHatasi

bp = Blueprint("talepler", __name__)

TALEP_SQL = """
    SELECT r.*, d.device_type, d.brand, d.model, d.serial_no, d.customer_id,
           m.full_name AS musteri, m.phone AS musteri_telefon, t.full_name AS teknisyen
      FROM service_request r
      JOIN device d        ON d.device_id = r.device_id
      JOIN app_user m      ON m.user_id = d.customer_id
      LEFT JOIN app_user t ON t.user_id = r.technician_id
"""

# URL'deki işlem adı → (yapabilen rol, işlem)
ISLEMLER = {
    "ata": ("SERVICE_AGENT", islemler.ata),
    "yeniden-ata": ("SERVICE_AGENT", islemler.yeniden_ata),
    "incele": ("TECHNICIAN", islemler.incele),
    "teklif": ("TECHNICIAN", islemler.teklif_ver),
    "revize": ("TECHNICIAN", islemler.teklif_revize),
    "karar": ("CUSTOMER", islemler.karar_ver),
    "onarildi": ("TECHNICIAN", islemler.onarildi),
    "odeme": ("SERVICE_AGENT", islemler.odeme_al),
    "teslim": ("SERVICE_AGENT", islemler.teslim_et),
}


def talep_bul(talep_id):
    """Talebi getirir. Kullanıcının göremeyeceği talep, hiç yokmuş gibi 404 verir."""
    if talep_id > 2_147_483_647:
        abort(404)
    t = baglanti().execute(TALEP_SQL + " WHERE r.request_id = %s", (talep_id,)).fetchone()
    k = g.kullanici
    if (t is None
            or (k["role"] == "CUSTOMER" and t["customer_id"] != k["user_id"])
            or (k["role"] == "TECHNICIAN" and t["technician_id"] != k["user_id"])):
        abort(404)
    return t


@bp.get("/")
@rol_gerekli()
def ana():
    return redirect(url_for("talepler.liste"))


@bp.get("/talepler")
@rol_gerekli()
def liste():
    k = g.kullanici
    kosul, deger, yon = "", (), "DESC"
    if k["role"] == "CUSTOMER":
        kosul, deger = " WHERE d.customer_id = %s", (k["user_id"],)
    elif k["role"] == "TECHNICIAN":
        kosul = " WHERE r.technician_id = %s AND r.status NOT IN ('DELIVERED', 'CLOSED_REJECTED')"
        deger, yon = (k["user_id"],), "ASC"  # FR-08 (a): eskiden yeniye
    satirlar = baglanti().execute(
        TALEP_SQL + kosul + f" ORDER BY r.created_at {yon}, r.request_id {yon}", deger).fetchall()
    return render_template("liste.html", talepler=satirlar)


@bp.route("/talepler/yeni", methods=["GET", "POST"])
@rol_gerekli("CUSTOMER")
def yeni():
    uid, kod = g.kullanici["user_id"], 200
    if request.method == "POST":
        try:
            talep_id = islemler.talep_ac(baglanti(), uid, request.form)
            flash(f"Talebiniz alındı. Talep numaranız: {talep_id}", "tamam")
            return redirect(url_for("talepler.detay", talep_id=talep_id))
        except IslemHatasi as e:
            flash(str(e), "hata")
            kod = 422
    cihazlar = baglanti().execute(
        "SELECT * FROM device WHERE customer_id = %s ORDER BY brand, model", (uid,)).fetchall()
    return render_template("yeni.html", cihazlar=cihazlar, form=request.form), kod


def _detay(talep_id, form=None, kod=200):
    t, c, rol = talep_bul(talep_id), baglanti(), g.kullanici["role"]
    teklifler = c.execute("SELECT * FROM quote WHERE request_id = %s ORDER BY version DESC",
                          (talep_id,)).fetchall()
    odeme = c.execute("SELECT * FROM payment WHERE request_id = %s", (talep_id,)).fetchone()
    # Yetki matrisi: teknisyen durum geçmişini görmez.
    gecmis = None if rol == "TECHNICIAN" else c.execute(
        """SELECT h.*, u.full_name, u.role FROM status_history h
             JOIN app_user u ON u.user_id = h.changed_by
            WHERE h.request_id = %s ORDER BY h.changed_at, h.history_id""", (talep_id,)).fetchall()
    # Devir gerekçesi servisin iç bilgisidir; müşteriye gösterilmez.
    devirler = c.execute(
        """SELECT a.changed_at, a.reason, e.full_name AS eski, y.full_name AS yeni, u.full_name AS yapan
             FROM assignment_history a
             JOIN app_user e ON e.user_id = a.old_technician_id
             JOIN app_user y ON y.user_id = a.new_technician_id
             JOIN app_user u ON u.user_id = a.changed_by
            WHERE a.request_id = %s ORDER BY a.changed_at DESC, a.assignment_id DESC""",
        (talep_id,)).fetchall() if rol in ("SERVICE_AGENT", "MANAGER") else []
    teknisyenler = []
    if rol == "SERVICE_AGENT" and t["status"] in ("OPENED", "ASSIGNED", "IN_INSPECTION"):
        teknisyenler = c.execute(
            """SELECT u.user_id, u.full_name, count(r.request_id) AS acik_is
                 FROM app_user u
                 LEFT JOIN service_request r ON r.technician_id = u.user_id
                      AND r.status NOT IN ('DELIVERED', 'CLOSED_REJECTED')
                WHERE u.role = 'TECHNICIAN'
                GROUP BY u.user_id ORDER BY acik_is, u.full_name""").fetchall()
    return render_template("detay.html", t=t, teklifler=teklifler, odeme=odeme, gecmis=gecmis, uyari=gecikme.talebin_uyarisi(talep_id),
                           devirler=devirler, en_fazla_surum=islemler.EN_FAZLA_SURUM,
                           teknisyenler=teknisyenler, form=form or {},
                           simdi=datetime.datetime.now().strftime("%Y-%m-%dT%H:%M")), kod


@bp.get("/talepler/<int:talep_id>")
@rol_gerekli()
def detay(talep_id):
    return _detay(talep_id)


@bp.post("/talepler/<int:talep_id>/<islem>")
@rol_gerekli()
def islem_yap(talep_id, islem):
    if islem not in ISLEMLER:
        abort(404)
    rol, fonksiyon = ISLEMLER[islem]
    if g.kullanici["role"] != rol:
        abort(403)
    talep_bul(talep_id)
    try:
        flash(fonksiyon(baglanti(), talep_id, g.kullanici["user_id"], request.form), "tamam")
    except IslemHatasi as e:
        flash(str(e), "hata")
        return _detay(talep_id, request.form, 422)
    except (psycopg.errors.IntegrityError, psycopg.errors.InsufficientPrivilege) as e:
        # Uygulama denetiminden geçip veritabanı kuralına takılan işlem.
        current_app.logger.warning("Veritabanı işlemi reddetti: %s", e)
        flash("İşlem veritabanı kuralları nedeniyle reddedildi; hiçbir değişiklik yapılmadı.", "hata")
        return _detay(talep_id, request.form, 422)
    return redirect(url_for("talepler.detay", talep_id=talep_id))
