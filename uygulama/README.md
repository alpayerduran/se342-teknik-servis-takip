# Web uygulaması (final, geliştiriliyor)

Python 3 + Flask + PostgreSQL. Vize dosyalarını (`../veritabani/schema.sql`, `seed.sql`) değiştirmeden kullanır.

## Kurulum (bir kez)

```powershell
cd uygulama
python -m venv .venv
.venv\Scripts\python -m pip install -r requirements.txt
.venv\Scripts\python kur.py
```

`kur.py`, `servis_takip_uygulama` veritabanını örnek veriyle kurar. PostgreSQL şifresi `PGPASSWORD` değişkeninden veya `pgpass.conf` dosyasından okunur. Örnek veriye dönmek için: `kur.py --sifirla` (girilen talepler silinir).

## Çalıştırma

```powershell
.venv\Scripts\python uygulama.py
```

Adres: http://localhost:5000. Örnek kullanıcıların ortak demo şifresi `ayar.py` içindeki `DEMO_SIFRE` değeridir.

| Rol | E-posta |
|---|---|
| Müşteri | deniz.celik@mail.example |
| Servis görevlisi | selin.aydin@servis.example |
| Teknisyen | mert.kaya@servis.example |
| Servis yöneticisi | hakan.yildiz@servis.example |

## Test

```powershell
.venv\Scripts\python -m pytest -q
```

Testler ayrı bir veritabanında (`servis_takip_uygulama_test`) çalışır.

## Durum

- Hazır: giriş ve rol yetkileri, FR-01…FR-13.
- Bildirimler uygulama içindedir; e-posta / SMS gönderimi yoktur.
