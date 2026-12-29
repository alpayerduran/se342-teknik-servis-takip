"""Ekranda gösterilen Türkçe adlar ve biçimler."""
ROLLER = {"CUSTOMER": "Müşteri", "SERVICE_AGENT": "Servis görevlisi",
          "TECHNICIAN": "Teknisyen", "MANAGER": "Servis yöneticisi"}

DURUMLAR = {"OPENED": "Açıldı", "ASSIGNED": "Atandı", "IN_INSPECTION": "İnceleniyor",
            "QUOTED": "Teklif verildi", "IN_REPAIR": "Onarımda", "REPAIRED": "Onarıldı",
            "DELIVERED": "Teslim edildi", "CLOSED_REJECTED": "Teklif reddedildi"}

TEKLIF_DURUMLARI = {"PENDING": "Karar bekliyor", "ACCEPTED": "Kabul edildi",
                    "REJECTED": "Reddedildi", "SUPERSEDED": "Yerine yenisi verildi"}

YONTEMLER = {"CASH": "Nakit", "CARD": "Kart", "TRANSFER": "Havale / EFT"}

ANA_AKIS = ["OPENED", "ASSIGNED", "IN_INSPECTION", "QUOTED", "IN_REPAIR", "REPAIRED", "DELIVERED"]
KAPALI = ("DELIVERED", "CLOSED_REJECTED")  # BR-11


def tl(tutar):
    return f"{tutar:,.2f}".replace(",", "_").replace(".", ",").replace("_", ".") + " TL"


def tarih(t):
    return t.strftime("%d.%m.%Y %H:%M") if t else "–"


AYLAR = ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz",
         "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"]


def ay(t):
    return f"{AYLAR[t.month - 1]} {t.year}"


def init_app(app):
    app.jinja_env.filters.update(tl=tl, tarih=tarih, ay=ay)
    app.jinja_env.globals.update(ROLLER=ROLLER, DURUMLAR=DURUMLAR, YONTEMLER=YONTEMLER,
                                 TEKLIF_DURUMLARI=TEKLIF_DURUMLARI, ANA_AKIS=ANA_AKIS)
