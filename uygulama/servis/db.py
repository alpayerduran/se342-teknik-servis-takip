"""Veritabanı bağlantı havuzu: her istek havuzdan bir bağlantı alır ve geri verir."""
from flask import current_app, g
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool

import ayar


def baglanti():
    if "db" not in g:
        havuz = current_app.extensions["havuz"]
        havuz.open()  # açıksa bir şey yapmaz
        g.db = havuz.getconn()
    return g.db


def _birak(_hata=None):
    c = g.pop("db", None)
    if c is not None:
        current_app.extensions["havuz"].putconn(c)


def init_app(app):
    app.extensions["havuz"] = ConnectionPool(
        kwargs=dict(ayar.baglanti_bilgisi(app.config["DB_ADI"]), autocommit=True, row_factory=dict_row),
        min_size=1, max_size=10, timeout=5, open=False,
        # Veritabanı yeniden başlatılmış ya da sıfırlanmışsa kopuk bağlantı kullanılmaz.
        check=ConnectionPool.check_connection)
    app.teardown_appcontext(_birak)
