"""İş takibi listeleri (FR-08), bildirimler (FR-11) ve yönetici raporları (FR-13)."""
import re
from decimal import Decimal

from flask import Blueprint, abort, flash, g, redirect, render_template, request, url_for

from .db import baglanti
from .giris import rol_gerekli
from .sabitler import DURUMLAR, tl
from .talepler import TALEP_SQL

bp = Blueprint("takip", __name__)


@bp.get("/takip")
@rol_gerekli("SERVICE_AGENT", "MANAGER")
def liste():
    c = baglanti()
    teknisyenler = c.execute(
        "SELECT user_id, full_name FROM app_user WHERE role = 'TECHNICIAN' ORDER BY full_name").fetchall()
    secim = request.args.get("teknisyen", "")
    secili = next((t for t in teknisyenler if str(t["user_id"]) == secim), None)
    if secim and secili is None:
        abort(404)
    # queries.sql Sorgu 1: açık talepler, eskiden yeniye.
    kosul, deger = ("r.technician_id = %s", (secili["user_id"],)) if secili else ("r.technician_id IS NOT NULL", ())
    isler = c.execute(TALEP_SQL + f""" WHERE {kosul} AND r.status NOT IN ('DELIVERED', 'CLOSED_REJECTED')
                                       ORDER BY r.created_at, r.request_id""", deger).fetchall()
    # queries.sql Sorgu 2: karar bekleyen teklifler, en eski önce.
    teklifler = c.execute(
        """SELECT q.request_id, q.amount, q.version, q.created_at, d.brand, d.model,
                  m.full_name AS musteri, m.phone, t.full_name AS teknisyen
             FROM quote q
             JOIN service_request r ON r.request_id = q.request_id
             JOIN device d          ON d.device_id = r.device_id
             JOIN app_user m        ON m.user_id = d.customer_id
             JOIN app_user t        ON t.user_id = r.technician_id
            WHERE q.status = 'PENDING'
            ORDER BY q.created_at, q.quote_id""").fetchall()
    return render_template("takip.html", teknisyenler=teknisyenler, secili=secili,
                           isler=isler, teklifler=teklifler)


def bildirim_metni(b):
    """Veritabanının ürettiği iletideki durum kodunu ve tutarı Türkçe gösterir."""
    metin = b["message"]
    if b["event"] == "QUOTE_READY":
        return f"Talep #{b['request_id']} için fiyat teklifi hazır."
    if b["event"] == "STATUS_CHANGED":
        return re.sub(r"[A-Z_]+$", lambda m: DURUMLAR.get(m[0], m[0]), metin)
    if b["event"] in ("QUOTE_REVISED", "PAYMENT_RECEIVED"):
        return re.sub(r"(\d+\.\d\d) TL", lambda m: tl(Decimal(m[1])), metin)
    return metin


@bp.get("/bildirimler")
@rol_gerekli()
def bildirimler():
    k, tumu = g.kullanici, request.args.get("tumu") == "1"
    satirlar = baglanti().execute(
        f"""SELECT n.*, d.brand, d.model,
                   -- Devredilen iş eski teknisyene kapalıdır; açılamayacak talebe bağlantı verilmez.
                   (%(rol)s <> 'TECHNICIAN' OR r.technician_id = %(uid)s) AS acilabilir
              FROM notification n
              JOIN service_request r ON r.request_id = n.request_id
              JOIN device d          ON d.device_id = r.device_id
             WHERE n.user_id = %(uid)s {'' if tumu else 'AND n.read_at IS NULL'}
             ORDER BY n.created_at DESC, n.notification_id DESC LIMIT 200""",
        {"uid": k["user_id"], "rol": k["role"]}).fetchall()
    return render_template("bildirimler.html", bildirimler=satirlar, tumu=tumu, metin=bildirim_metni)


def _okundu(kosul, deger):
    return baglanti().execute(
        f"""UPDATE notification SET read_at = GREATEST(LOCALTIMESTAMP, created_at)
             WHERE user_id = %s AND read_at IS NULL AND {kosul}""",
        (g.kullanici["user_id"], deger)).rowcount


@bp.post("/bildirimler/<int:no>/oku")
@rol_gerekli()
def oku(no):
    b = no <= 2_147_483_647 and baglanti().execute(
        "SELECT request_id FROM notification WHERE notification_id = %s AND user_id = %s",
        (no, g.kullanici["user_id"])).fetchone()
    if not b:
        abort(404)
    _okundu("notification_id = %s", no)
    if request.form.get("ac"):
        return redirect(url_for("talepler.detay", talep_id=b["request_id"]))
    return redirect(url_for("takip.bildirimler"))


@bp.post("/bildirimler/hepsini-oku")
@rol_gerekli()
def hepsini_oku():
    # Yalnızca ekranda görülenler: sayfa açıkken gelen yeni bildirim okunmamış kalır.
    son = request.form.get("son", type=int)
    if son is None or not 0 <= son <= 2_147_483_647:
        abort(400)
    flash(f"{_okundu('notification_id <= %s', son)} bildirim okundu olarak işaretlendi.", "tamam")
    return redirect(url_for("takip.bildirimler"))


@bp.get("/raporlar")
@rol_gerekli("MANAGER")
def raporlar():
    c = baglanti()
    return render_template(
        "raporlar.html",
        is_yuku=c.execute("SELECT * FROM v_technician_workload ORDER BY open_requests DESC, technician").fetchall(),
        sureler=c.execute("SELECT * FROM v_repair_duration ORDER BY technician").fetchall(),
        teklif=c.execute("SELECT * FROM v_quote_statistics").fetchone(),
        tahsilat=c.execute("SELECT * FROM v_payment_summary ORDER BY month DESC, method").fetchall())
