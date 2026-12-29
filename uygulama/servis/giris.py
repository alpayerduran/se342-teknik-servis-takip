"""Giriş, çıkış, rol denetimi ve form güvenliği (CSRF)."""
import functools
import hmac
import secrets

from flask import (Blueprint, abort, flash, g, redirect, render_template,
                   request, session, url_for)
from werkzeug.security import check_password_hash, generate_password_hash

from .db import baglanti

bp = Blueprint("giris", __name__)

# E-posta kayıtlı değilken de özet hesaplanır; yanıt süresi kayıtlı e-postaları ele vermez.
_BOS_OZET = generate_password_hash(secrets.token_hex(16))


def csrf_token():
    if "csrf" not in session:
        session["csrf"] = secrets.token_hex(16)
    return session["csrf"]


def _istek_oncesi():
    if request.endpoint == "static":
        return
    if request.method == "POST":
        gelen = request.form.get("csrf", "")
        if not hmac.compare_digest(gelen.encode(), session.get("csrf", "").encode()) or not gelen:
            abort(400)
    g.kullanici = None
    if "user_id" in session:
        # Rol her istekte veritabanından okunur; oturumdaki eski bir role güvenilmez.
        g.kullanici = baglanti().execute(
            """SELECT user_id, full_name, email, role,
                      (SELECT count(*) FROM notification n
                        WHERE n.user_id = u.user_id AND n.read_at IS NULL) AS okunmamis
                 FROM app_user u WHERE user_id = %s""",
            (session["user_id"],)).fetchone()


def rol_gerekli(*roller):
    """Giriş yapılmamışsa giriş sayfasına yollar; rol uygun değilse 403 verir."""
    def sar(f):
        @functools.wraps(f)
        def ic(*a, **k):
            if g.kullanici is None:
                return redirect(url_for("giris.giris"))
            if roller and g.kullanici["role"] not in roller:
                abort(403)
            return f(*a, **k)
        return ic
    return sar


@bp.route("/giris", methods=["GET", "POST"])
def giris():
    if request.method == "GET":
        if g.kullanici:
            return redirect(url_for("talepler.liste"))
        return render_template("giris.html", eposta="")
    eposta = request.form.get("eposta", "").strip()
    satir = baglanti().execute(
        """SELECT u.user_id, c.password_hash
             FROM app_user u JOIN user_credential c USING (user_id)
            WHERE lower(u.email) = lower(%s)""", (eposta,)).fetchone()
    dogru = check_password_hash(satir["password_hash"] if satir else _BOS_OZET,
                                request.form.get("sifre", ""))
    if not (satir and dogru):
        flash("E-posta veya şifre hatalı.", "hata")
        return render_template("giris.html", eposta=eposta), 401
    session.clear()
    session["user_id"] = satir["user_id"]
    return redirect(url_for("talepler.liste"))


@bp.post("/cikis")
def cikis():
    session.clear()
    return redirect(url_for("giris.giris"))


def init_app(app):
    app.before_request(_istek_oncesi)
    app.jinja_env.globals["csrf_token"] = csrf_token
