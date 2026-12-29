"""Teknik Servis ve Tamir Takip Sistemi – web uygulaması."""
import pathlib
import secrets

import psycopg
from flask import Flask, render_template

import ayar
from . import db, gecikme, giris, sabitler, takip, talepler


def _gizli_anahtar(klasor):
    """Oturum imzalama anahtarı: ilk açılışta üretilir, repoya girmez."""
    dosya = pathlib.Path(klasor) / "gizli_anahtar"
    if not dosya.exists():
        dosya.parent.mkdir(parents=True, exist_ok=True)
        dosya.write_text(secrets.token_hex(32), encoding="ascii")
    return dosya.read_text(encoding="ascii")


def create_app(test_ayari=None):
    app = Flask(__name__, instance_path=str(pathlib.Path(ayar.__file__).resolve().parent / "instance"))
    app.config.update(DB_ADI=ayar.DB_ADI, SESSION_COOKIE_HTTPONLY=True,
                      SESSION_COOKIE_SAMESITE="Lax", MAX_CONTENT_LENGTH=64 * 1024)
    app.config.update(test_ayari or {})
    if not app.config.get("SECRET_KEY"):
        app.config["SECRET_KEY"] = _gizli_anahtar(app.instance_path)

    db.init_app(app)
    giris.init_app(app)
    app.register_blueprint(giris.bp)
    app.register_blueprint(talepler.bp)
    app.register_blueprint(takip.bp)
    app.register_blueprint(gecikme.bp)
    sabitler.init_app(app)
    gecikme.init_app(app)

    def hata(kod, baslik, metin):
        return lambda e: (render_template("hata.html", baslik=baslik, metin=metin), kod)

    app.register_error_handler(400, hata(400, "İstek geçersiz", "Sayfayı yenileyip yeniden deneyin."))
    app.register_error_handler(403, hata(403, "Bu işlem için yetkiniz yok", "Bu işlemi rolünüz yapamaz."))
    app.register_error_handler(404, hata(404, "Kayıt bulunamadı", "Böyle bir sayfa yok ya da görme yetkiniz bulunmuyor."))
    app.register_error_handler(psycopg.OperationalError, hata(
        503, "Veritabanına bağlanılamadı", "PostgreSQL'in çalıştığını ve kur.py'nin çalıştırıldığını kontrol edin."))
    return app
