"""Talep yaşam döngüsü (T0–T7) ve ödeme.

Her fonksiyon tek transaction'dır: talep değişikliği ile status_history kaydı
ya birlikte kalıcı olur ya da hiç olmaz (BR-10). Kurallar ayrıca veritabanı
trigger'larıyla zorlanır; buradaki denetimler anlaşılır ileti vermek içindir.
"""
import datetime
from decimal import Decimal, InvalidOperation

import psycopg

from .sabitler import DURUMLAR, YONTEMLER

EN_FAZLA_SURUM = 3  # BR-04


class IslemHatasi(Exception):
    """Kullanıcıya gösterilecek hata."""


def _metin(form, alan, ad, en_fazla):
    deger = (form.get(alan) or "").strip()
    if not deger:
        raise IslemHatasi(f"{ad} boş bırakılamaz.")
    if len(deger) > en_fazla:
        raise IslemHatasi(f"{ad} en fazla {en_fazla} karakter olabilir.")
    if "\x00" in deger:
        raise IslemHatasi(f"{ad} geçersiz karakter içeriyor.")
    return deger


def _tamsayi(form, alan, ad, en_az=1, en_fazla=2_000_000_000):
    try:
        deger = int((form.get(alan) or "").strip())
    except ValueError:
        raise IslemHatasi(f"{ad} seçilmeli ya da tam sayı olarak girilmelidir.") from None
    if not en_az <= deger <= en_fazla:
        raise IslemHatasi(f"{ad} {en_az} ile {en_fazla} arasında olmalıdır.")
    return deger


def _tutar(form):
    try:
        deger = Decimal((form.get("tutar") or "").strip().replace(",", "."))
    except InvalidOperation:
        raise IslemHatasi("Tutar sayı olarak girilmelidir (örnek: 1250,50).") from None
    if not deger.is_finite() or not Decimal(0) < deger < Decimal(10) ** 8:
        raise IslemHatasi("Tutar 0'dan büyük olmalıdır (BR-04).")
    if deger != deger.quantize(Decimal("0.01")):
        raise IslemHatasi("Tutarda en fazla iki ondalık basamak olabilir.")
    return deger


def _kilitle(c, talep_id, *beklenen):
    """Talebi kilitler; iki kişi aynı anda işlem yaparsa ikincisi güncel durumu görür."""
    t = c.execute("SELECT * FROM service_request WHERE request_id = %s FOR UPDATE",
                  (talep_id,)).fetchone()
    if t["status"] not in beklenen:
        raise IslemHatasi(f"Bu işlem yapılamaz: talep şu anda “{DURUMLAR[t['status']]}” durumunda.")
    return t


def _gecmis(c, talep_id, eski, yeni, yapan):
    c.execute("""INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
                 VALUES (%s, %s, %s, %s, CURRENT_TIMESTAMP)""", (talep_id, eski, yeni, yapan))


def _gecir(c, talep_id, eski, yeni, yapan):
    c.execute("UPDATE service_request SET status = %s WHERE request_id = %s", (yeni, talep_id))
    _gecmis(c, talep_id, eski, yeni, yapan)


def _sorumlu(t, teknisyen):
    if t["technician_id"] != teknisyen:
        raise IslemHatasi("Bu talep size atanmış değil (BR-03).")


def talep_ac(c, musteri, form):
    """T0 (FR-01). Kayıtlı cihaz seçilir ya da yeni cihaz kaydedilir (UC-12)."""
    ariza = _metin(form, "ariza", "Arıza açıklaması", 2000)
    with c.transaction():
        if form.get("cihaz") == "yeni":
            tur = _metin(form, "tur", "Cihaz türü", 40)
            marka = _metin(form, "marka", "Marka", 40)
            model = _metin(form, "model", "Model", 60)
            seri = _metin(form, "seri", "Seri numarası", 60)
            try:
                with c.transaction():
                    cihaz = c.execute(
                        """INSERT INTO device (customer_id, device_type, brand, model, serial_no)
                           VALUES (%s, %s, %s, %s, %s) RETURNING device_id""",
                        (musteri, tur, marka, model, seri)).fetchone()["device_id"]
            except psycopg.errors.UniqueViolation:
                raise IslemHatasi("Bu seri numarası zaten kayıtlı. Cihaz sizinse “Kayıtlı cihaz” "
                                  "listesinden seçin, değilse servise başvurun.") from None
        else:
            cihaz = _tamsayi(form, "cihaz", "Cihaz")
            if not c.execute("SELECT 1 FROM device WHERE device_id = %s AND customer_id = %s",
                             (cihaz, musteri)).fetchone():
                raise IslemHatasi("Seçilen cihaz size ait değil.")
        talep_id = c.execute(
            "INSERT INTO service_request (device_id, fault_description) VALUES (%s, %s) RETURNING request_id",
            (cihaz, ariza)).fetchone()["request_id"]
        _gecmis(c, talep_id, None, "OPENED", musteri)
    return talep_id


def ata(c, talep_id, gorevli, form):
    """T1 (FR-02)."""
    teknisyen = _tamsayi(form, "teknisyen", "Teknisyen")
    with c.transaction():
        _kilitle(c, talep_id, "OPENED")
        if not c.execute("SELECT 1 FROM app_user WHERE user_id = %s AND role = 'TECHNICIAN'",
                         (teknisyen,)).fetchone():
            raise IslemHatasi("Talep yalnızca bir teknisyene atanabilir (BR-02).")
        c.execute("UPDATE service_request SET technician_id = %s, status = 'ASSIGNED' WHERE request_id = %s",
                  (teknisyen, talep_id))
        _gecmis(c, talep_id, "OPENED", "ASSIGNED", gorevli)
    return "Talep teknisyene atandı."


def yeniden_ata(c, talep_id, gorevli, form):
    """FR-09: teklif verilene kadar, gerekçeyle; talebin durumu değişmez (BR-12)."""
    yeni = _tamsayi(form, "teknisyen", "Teknisyen")
    onceki = _tamsayi(form, "onceki", "Mevcut teknisyen")
    gerekce = _metin(form, "gerekce", "Gerekçe", 500)
    with c.transaction():
        t = _kilitle(c, talep_id, "ASSIGNED", "IN_INSPECTION")
        if t["technician_id"] != onceki:
            raise IslemHatasi("Talep bu sırada başka bir teknisyene devredilmiş; güncel durumu inceleyin.")
        if yeni == onceki:
            raise IslemHatasi("Talep zaten bu teknisyende.")
        if not c.execute("SELECT 1 FROM app_user WHERE user_id = %s AND role = 'TECHNICIAN'",
                         (yeni,)).fetchone():
            raise IslemHatasi("Talep yalnızca bir teknisyene atanabilir (BR-02).")
        c.execute("UPDATE service_request SET technician_id = %s WHERE request_id = %s", (yeni, talep_id))
        c.execute("""INSERT INTO assignment_history
                       (request_id, old_technician_id, new_technician_id, changed_by, changed_at, reason)
                     VALUES (%s, %s, %s, %s, clock_timestamp(), %s)""",
                  (talep_id, onceki, yeni, gorevli, gerekce))
    return "Talep yeni teknisyene devredildi."


def incele(c, talep_id, teknisyen, form):
    """T2 (FR-03)."""
    with c.transaction():
        _sorumlu(_kilitle(c, talep_id, "ASSIGNED"), teknisyen)
        _gecir(c, talep_id, "ASSIGNED", "IN_INSPECTION", teknisyen)
    return "İnceleme başladı."


def _teklif_alanlari(form):
    return (_tutar(form), _metin(form, "aciklama", "Teklif açıklaması", 2000),
            _tamsayi(form, "gun", "Tahmini süre (gün)", 1, 365))


def teklif_ver(c, talep_id, teknisyen, form):
    """T3 (FR-03): teklif ve QUOTED geçişi birlikte."""
    tutar, aciklama, gun = _teklif_alanlari(form)
    with c.transaction():
        _sorumlu(_kilitle(c, talep_id, "IN_INSPECTION"), teknisyen)
        c.execute("""INSERT INTO quote (request_id, created_by, amount, description, estimated_days)
                     VALUES (%s, %s, %s, %s, %s)""", (talep_id, teknisyen, tutar, aciklama, gun))
        _gecir(c, talep_id, "IN_INSPECTION", "QUOTED", teknisyen)
    return "Teklif müşteriye iletildi."


def teklif_revize(c, talep_id, teknisyen, form):
    """FR-10: eski sürüm kapanır, yeni sürüm verilir; talep QUOTED kalır (BR-14)."""
    alanlar = _teklif_alanlari(form)
    teklif = _tamsayi(form, "teklif", "Teklif")
    with c.transaction():
        _sorumlu(_kilitle(c, talep_id, "QUOTED"), teknisyen)
        q = c.execute("SELECT * FROM quote WHERE request_id = %s AND status = 'PENDING'", (talep_id,)).fetchone()
        if q["quote_id"] != teklif:
            raise IslemHatasi("Bu teklif artık geçerli değil; güncel teklifi inceleyin.")
        if q["version"] >= EN_FAZLA_SURUM:
            raise IslemHatasi(f"Bir talep için en fazla {EN_FAZLA_SURUM} teklif sürümü verilebilir (BR-14).")
        if alanlar == (q["amount"], q["description"], q["estimated_days"]):
            raise IslemHatasi("Teklifte değişiklik yapılmadı.")
        c.execute("UPDATE quote SET status = 'SUPERSEDED', decided_at = CURRENT_TIMESTAMP WHERE quote_id = %s",
                  (teklif,))
        c.execute("""INSERT INTO quote (request_id, version, created_by, amount, description, estimated_days)
                     VALUES (%s, %s, %s, %s, %s, %s)""", (talep_id, q["version"] + 1, teknisyen, *alanlar))
    return "Revize teklif müşteriye iletildi."


def karar_ver(c, talep_id, musteri, form):
    """T4 / T5 (FR-04, FR-05): karar ve durum geçişi birlikte."""
    secenek = {"kabul": ("ACCEPTED", "IN_REPAIR", "Teklifi kabul ettiniz; onarım başladı."),
               "ret": ("REJECTED", "CLOSED_REJECTED", "Teklifi reddettiniz; talep kapandı.")}
    if form.get("karar") not in secenek:
        raise IslemHatasi("Kabul ya da ret seçilmelidir.")
    teklif_durumu, yeni, ileti = secenek[form["karar"]]
    teklif = _tamsayi(form, "teklif", "Teklif")
    with c.transaction():
        _kilitle(c, talep_id, "QUOTED")
        # Müşterinin ekranda gördüğü teklif hâlâ geçerli olmalı (araya revizyon girmiş olabilir).
        n = c.execute("""UPDATE quote SET status = %s, decided_at = CURRENT_TIMESTAMP
                          WHERE quote_id = %s AND request_id = %s AND status = 'PENDING'""",
                      (teklif_durumu, teklif, talep_id)).rowcount
        if n != 1:
            raise IslemHatasi("Bu teklif artık geçerli değil; güncel teklifi inceleyin.")
        _gecir(c, talep_id, "QUOTED", yeni, musteri)
    return ileti


def onarildi(c, talep_id, teknisyen, form):
    """T6 (FR-06)."""
    with c.transaction():
        _sorumlu(_kilitle(c, talep_id, "IN_REPAIR"), teknisyen)
        _gecir(c, talep_id, "IN_REPAIR", "REPAIRED", teknisyen)
    return "Onarım tamamlandı olarak işaretlendi."


def odeme_al(c, talep_id, gorevli, form):
    """FR-12: tutar formdan değil, kabul edilen tekliften alınır (BR-13)."""
    yontem = form.get("yontem")
    if yontem not in YONTEMLER:
        raise IslemHatasi("Ödeme yöntemi seçilmelidir.")
    with c.transaction():
        _kilitle(c, talep_id, "REPAIRED")
        if c.execute("SELECT 1 FROM payment WHERE request_id = %s", (talep_id,)).fetchone():
            raise IslemHatasi("Bu talebin ödemesi zaten alınmış.")
        c.execute("""INSERT INTO payment (request_id, amount, method, received_by, paid_at)
                     SELECT request_id, amount, %s, %s, CURRENT_TIMESTAMP
                       FROM quote WHERE request_id = %s AND status = 'ACCEPTED'""",
                  (yontem, gorevli, talep_id))
    return "Ödeme kaydedildi."


def teslim_et(c, talep_id, gorevli, form):
    """T7 (FR-06): teslim tarihi zorunlu, ödeme alınmış olmalı."""
    try:
        zaman = datetime.datetime.strptime(form.get("teslim_tarihi") or "", "%Y-%m-%dT%H:%M")
    except ValueError:
        raise IslemHatasi("Teslim tarihi girilmelidir (BR-08).") from None
    with c.transaction():
        _kilitle(c, talep_id, "REPAIRED")
        odeme = c.execute("SELECT paid_at, LOCALTIMESTAMP AS simdi FROM payment WHERE request_id = %s",
                          (talep_id,)).fetchone()
        if not odeme:
            raise IslemHatasi("Ödeme alınmadan cihaz teslim edilemez (BR-13).")
        if not odeme["paid_at"].replace(second=0, microsecond=0) <= zaman <= odeme["simdi"]:
            raise IslemHatasi("Teslim tarihi ödemeden önce ya da gelecekte olamaz.")
        # Form dakika hassasiyetindedir; ödemeyle aynı dakikadaki teslim ödemeden önceye düşmesin.
        zaman = max(zaman, odeme["paid_at"])
        c.execute("UPDATE service_request SET status = 'DELIVERED', delivered_at = %s WHERE request_id = %s",
                  (zaman, talep_id))
        _gecmis(c, talep_id, "REPAIRED", "DELIVERED", gorevli)
    return "Cihaz teslim edildi."
