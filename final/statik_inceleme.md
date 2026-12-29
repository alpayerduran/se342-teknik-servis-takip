# Final – statik inceleme (yeni modül)

**İnceleyen:** Alpay Erduran (LLM yardımıyla) · **Tarih:** 29.12.2026 · **Yöntem:** kontrol listesiyle kod ve gereksinim incelemesi (checklist-based review); kod çalıştırılmadan yapıldı.
**İncelenen sürüm:** commit `7d84b8b` – `uygulama/servis/gecikme.py`, `uygulama/sql/02_gecikme.sql`, `uygulama/servis/templates/taban.html`, `uygulama/kur.py`; gereksinimler `final/test_plani.md` Bölüm 1. Satır numaraları bu sürüme aittir.

| No | Kontrol maddesi | İncelenen yer | Bulgu | Sonuç |
|---|---|---|---|---|
| S-01 | Hata yolları: veritabanına ulaşılamazsa hata sayfası açılabiliyor mu? | `gecikme.py` 21–24; `taban.html` 18; `servis/__init__.py` 503 işleyicisi | Menüdeki sayaç her sayfada, **hata sayfasında da** veritabanına sorgu atıyor. Bağlantı istek sırasında koparsa 503 sayfası çizilirken ikinci kez hata oluşur ve kullanıcı 500 alır | **Kusur** (orta). Düzeltildi: SVATMP-150 |
| S-02 | Kurulum: modül, daha önce kurulmuş veritabanıyla çalışıyor mu? | `kur.py` `kur()`; `02_gecikme.sql` 3 | `kur.py` veritabanı varsa hiçbir betik çalıştırmıyor; `fn_gecikmeler` oluşmaz ve görevli, yönetici, teknisyen sayfaları açılmaz. Tek çare veriyi silen `--sifirla` | **Kusur** (yüksek). Düzeltildi: SVATMP-151 |
| S-03 | Tekrarlanan sabitler: 3 günlük eşik tek yerde mi? | `02_gecikme.sql` 16 ve 20; `gecikme.py` 11 | Eşik üç yerde yazılı; biri değişip diğeri unutulursa ekran ile kural çelişir | **İyileştirme** (düşük). Düzeltildi (commit `cb1e089`, `e25e02c`): süre yalnızca `fn_karar_suresi()` içinde |
| S-04 | Sınır koşulu gereksinimle aynı mı? | `02_gecikme.sql` 13 ve 20 | FR-14 K2 ve FR-15 K1 "tam son tarihte uyarı yok" diyor; kodda `>` kullanılmış (`>=` değil) | Uygun |
| S-05 | Yetki (BR-16) her giriş noktasında uygulanıyor mu? | `gecikme.py` 14–18, 28–29, 44; `talepler.py` `talep_bul` | Liste ve sayaç aynı `_kosul()` süzgecini kullanıyor; müşteri 403 alıyor; talep sayfasında teknisyen yalnızca kendi talebine ulaşabiliyor | Uygun |
| S-06 | SQL enjeksiyonu: kullanıcı girdisi sorgu metnine giriyor mu? | `gecikme.py` 24, 31, 48–55 | f-string'e yalnızca kodda sabit olan koşul metni ekleniyor; değerler `%s` parametresiyle gidiyor | Uygun |
| S-07 | Gereksinim tutarlılığı: FR-15, vize varsayımı V-05 ile çelişiyor mu? | `gereksinimler.md` V-05; `test_plani.md` FR-15 | V-05 "teklifin geçerlilik süresi yoktur" diyor. FR-15 yalnızca uyarır, teklifi geçersiz kılmaz; çelişki yok | Uygun |

S-01 ve S-02 daha sonra dinamik testle doğrulandı: `uygulama/kanit/2_modul_ilk_calistirma` (düzeltmeden önce kaldı), `uygulama/kanit/3_modul_sonrasi` (düzeltmeden sonra geçti). S-03'ün düzeltmesi TC-F10 ile sınandı; ilk çalıştırma düzeltmenin kendisinde bir hata buldu (SVATMP-162).
