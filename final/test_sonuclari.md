# Final – test sonuçları

**Alpay Erduran · 230706002** · SE 342 Final · 29.12.2026
Test tasarımı ve beklenen sonuçlar: `test_plani.md` (TC-F01…F09 ve TC-R: commit `49f3206`; TC-D: `2adb947`; TC-E ve TC-F10: `fcb83e4`; hepsi testlerden önce). Kanıt yolları `uygulama/kanit/` klasörüne göredir.

## 1. Ortam ve çalıştırmalar

Windows 11, Python 3.11.9, Flask 3.1, PostgreSQL 18, pytest 8.4.2. Her test dosyası `schema.sql` + `seed.sql` + `uygulama/sql/*.sql` ile sıfırdan kurulan ayrı bir veritabanında çalışır.

| Çalıştırma | Zaman | Sürüm | Otomatik test sonucu | Kanıt |
|---|---|---|---|---|
| 1. Modül öncesi | 13:03 | `0f23227` | 99 geçti, 0 kaldı | `1_modul_oncesi/` |
| 2. Modülün ilk çalıştırması | 13:08 | `7d84b8b` | 12 geçti, 3 kaldı | `2_modul_ilk_calistirma/` |
| 3. Modül sonrası | 13:10 | `8c08761` | 114 geçti, 0 kaldı (99 eski + 15 yeni) | `3_modul_sonrasi/` |
| 4. Tarayıcıda elle | 13:12 | `8c08761` | 11 ekran görüntüsü | `ekran/` |
| 5. Masaüstü uygulaması, uçtan uca | 13:37 | Electron 45.8.2 | 35 kontrol geçti, 0 kaldı | `5_masaustu/` |
| 6. Masaüstünden sonra bütün testler | 13:33 | `2adb947` | 114 geçti, 0 kaldı | `6_son_kontrol/` |
| 7. Eş zamanlı testler ve TC-F10, ilk çalıştırma | 13:52 | `cb1e089` | 25 geçti, 2 kaldı | `7_es_zamanli/*_ilk.txt` |
| 8. Düzeltmeden sonra bütün testler | 13:53 | `e25e02c` | 126 geçti, 0 kaldı (99 eski + 27 yeni) | `7_es_zamanli/` |
| 9. Masaüstü uygulaması, tekrar | 13:55 | `e25e02c` | 35 kontrol geçti, 0 kaldı | `7_es_zamanli/masaustu_uctan_uca.txt` |

1 ve 3 numaralı çalıştırmalardaki eski test dosyaları, `schema.sql` ve `seed.sql` aynıdır (SHA-256 özetleri `ortam.txt` dosyalarında).

## 2. Test case sonuçları

| Test ID | Gereksinim | Tür | Beklenen | Gerçek sonuç | Durum | Kanıt | Jira hata |
|---|---|---|---|---|:--:|---|---|
| TC-F01 | FR-14 K1 | Normal | Geciken onarım listede ve talep sayfasında görünür | Otomatik: 5 gün önce başlayan, 2 gün tahminli iş "3 gün" gecikmeyle listede. Elle: talep 4 "25 gün" gecikmeyle listede ve talep sayfasında | PASS | `ekran/TC-F01_*.jpg`, `3_…/test_gecikme.txt` | – |
| TC-F02 | FR-14 K2 | Sınır değer | −1 sn yok, tam son tarih yok, +1 sn var | Yok, yok, var | PASS | `3_…/test_gecikme.txt` | – |
| TC-F03 | FR-15 K1 | Sınır değer | 3 gün −1 sn yok, tam 3 gün yok, +1 sn var | Yok, yok, var | PASS | `3_…/test_gecikme.txt` | – |
| TC-F04 | FR-14 K3, BR-15 | Entegrasyon | Onarım bitince uyarı ve sayaçtaki 1 kalkar | Durum `REPAIRED`; talep sayfasında uyarı yok, teknisyenin sayacı 2'den 1'e indi | PASS | `ekran/TC-F04_*.jpg`, `3_…/test_gecikme.txt` | – |
| TC-F05 | FR-15 K2 | Entegrasyon | Müşteri karar verince uyarı kalkar | Talep 9 kabul edilince listeden çıktı; onarım uyarısı da oluşmadı. İlk otomatik çalıştırma kaldı; neden test betiğiydi (Bölüm 3) | PASS (2. çalıştırma) | `ekran/TC-F05_*.jpg`, `2_…`, `3_…/test_gecikme.txt` | – |
| TC-F06 | FR-15 K3 | Entegrasyon | Revizyonda süre yeniden başlar | Revizyondan sonra uyarı kalktı; yeni sürüm 3 günü aşınca yeniden çıktı | PASS | `ekran/TC-F06_*.jpg`, `3_…/test_gecikme.txt` | – |
| TC-F07 | BR-15 | Uç durum (boş) | "Geciken iş yok", 0, sayaç yok | Üç gecikme de giderilince sayfada "Geciken iş yok.", sayı 0, menüde sayaç yok | PASS | `ekran/TC-F07_*.jpg`, `3_…/test_gecikme.txt` | – |
| TC-F08 | BR-16 | Negatif (yetki) | Müşteri 403; teknisyen yalnızca kendi işini görür | Müşteri 403 aldı; Elif Demir 3 gecikmeden yalnızca kendisine ait 2 tanesini gördü | PASS | `ekran/TC-F08_*.jpg`, `3_…/test_gecikme.txt` | – |
| TC-F09 | FR-14, FR-15, NFR-02 | Performans | 10.000 talepte her çalışma < 1 sn | En yavaş çalışma: uyarılar 21,6 ms; açık işler 0,9 ms; bekleyen teklifler 5,3 ms | PASS | `3_…/test_gecikme.txt` | – |
| TC-R01 | FR-01…07, FR-12 | Entegrasyon, regresyon | Talep açılışından teslime akış tamamlanır | Önce PASS, sonra PASS: `DELIVERED`, 7 geçmiş kaydı, 1250,50 TL | PASS | `1_…` ve `3_…/test_ana_akis.txt` | – |
| TC-R02 | FR-03, BR-04 | Negatif, sınır, regresyon | Tutar 0 ve −50 reddedilir | Önce PASS, sonra PASS: 422, "Tutar 0'dan büyük olmalıdır (BR-04)" | PASS | `ekran/TC-R02_*.jpg`, `1_…` ve `3_…/test_ana_akis.txt` | – |
| TC-R03 | FR-12, BR-13 | Negatif, regresyon | Ödemesiz teslim reddedilir | Önce PASS, sonra PASS: durum `REPAIRED` kaldı | PASS | `1_…` ve `3_…/test_ana_akis.txt` | – |
| TC-R04 | FR-10, BR-14 | Sınır, regresyon | 4. sürüm reddedilir | Önce PASS, sonra PASS: sürüm 2 ve 3 kabul, 4 ret | PASS | `1_…` ve `3_…/test_takip.txt` | – |
| TC-R05 | FR-08 | Uç durum, regresyon | Boş liste iletisi, hata yok | Önce PASS, sonra PASS: "Burak Şahin üzerinde açık iş yok." | PASS | `ekran/TC-R05_*.jpg`, `1_…` ve `3_…/test_takip.txt` | – |
| TC-R06 | Giriş | Negatif, regresyon | Giriş reddedilir (401) | Önce PASS, sonra PASS: "E-posta veya şifre hatalı.", 401 | PASS | `ekran/TC-R06_*.jpg`, `1_…` ve `3_…/test_giris_yetki.txt` | – |
| TC-D01 | NFR-04 | Normal | Kendi penceresinde açılır, yanlış şifre reddedilir | Giriş ekranı açıldı; yanlış şifrede "E-posta veya şifre hatalı.", doğru şifreyle girildi | PASS | `5_masaustu/TC-D01_*.jpg`, `5_masaustu/uctan_uca.txt` | – |
| TC-D02 | FR-01…FR-13, NFR-04 | Sistem, uçtan uca | Akış `DELIVERED`, ikinci talep `CLOSED_REJECTED`; 0 TL ret; bütün ekranlar açılır | Bütün adımlar tamamlandı; 0 TL reddedildi; 7 durum geçmişi kaydı; raporlar açıldı | PASS | `5_masaustu/TC-D02_*.jpg`, `5_masaustu/uctan_uca.txt` | – |
| TC-D03 | FR-14, FR-15, BR-16 | Sistem | Sayaç 3 → 2 → 1 → 0; müşteri göremez | Sayaç 3, 2, 1, 0; müşteri "yetkiniz yok" gördü | PASS | `5_masaustu/TC-D03_*.jpg`, `5_masaustu/uctan_uca.txt` | – |
| TC-D04 | NFR-04 | Negatif | Anlaşılır hata ve "Yeniden dene"; pencere çökmez | "Uygulama açılamadı" ekranı çıktı; "Yeniden dene" çalıştı | PASS | `5_masaustu/TC-D04_*.jpg`, `5_masaustu/uctan_uca.txt` | – |
| TC-D05 | NFR-04 | Uç durum | Sunucu kapanır, veri durur, yeniden giriş istenir | Üçü de gerçekleşti | PASS | `5_masaustu/uctan_uca.txt` | – |
| TC-D06 | NFR-04 | Negatif (güvenlik) | Dış site ve yeni pencere engellenir; Node.js erişimi yok | Üçü de doğrulandı | PASS | `5_masaustu/uctan_uca.txt` | – |
| TC-F10 | FR-15 K1, S-03 | Sınır, bakım | Süre 5 gün yapılınca kural ve yazı birlikte değişir | İlk çalıştırma kaldı: sayfa eski süreyi kullandı. Düzeltmeden sonra 4 günlük teklif görünmedi, 6 günlük "5 günden uzun" yazısıyla göründü | PASS (2. çalıştırma) | `7_es_zamanli/test_gecikme_ilk.txt`, `test_gecikme.txt` | SVATMP-162 |
| TC-E01 | FR-04, FR-10, BR-14 | Eş zamanlılık | Kabul ve revizyondan yalnızca önce gelen başarılı | İki sırada da önce gelen 302, diğeri 422; teklif ve talep durumu tutarlı | PASS | `7_es_zamanli/test_es_zamanli.txt` | – |
| TC-E02 | FR-12, BR-13 | Eş zamanlılık | Tek ödeme kaydı | Tek kayıt; diğer görevli "Bu talebin ödemesi zaten alınmış" gördü | PASS | `7_es_zamanli/test_es_zamanli.txt` | – |
| TC-E03 | FR-02, BR-02 | Eş zamanlılık | Önce gelenin ataması kalır; tek geçmiş kaydı | Önce gelenin teknisyeni kaldı; tek `ASSIGNED` kaydı; diğeri 422 | PASS | `7_es_zamanli/test_es_zamanli.txt` | – |
| TC-E04 | FR-04, FR-05, BR-10 | Eş zamanlılık | Kabul ve retten yalnızca önce gelen geçerli | Önce gelen karar kaldı; tek karar kaydı; diğeri 422 | PASS | `7_es_zamanli/test_es_zamanli.txt` | – |
| TC-E05 | FR-01, NFR-01 | Eş zamanlılık | Aynı seri numarasıyla tek cihaz ve tek talep | Tek cihaz, tek talep; diğeri "zaten kayıtlı" gördü. İlk çalıştırma kaldı; neden test betiğiydi (Bölüm 3) | PASS (2. çalıştırma) | `7_es_zamanli/test_es_zamanli_ilk.txt`, `test_es_zamanli.txt` | – |
| TC-E06 | FR-07, FR-08, FR-14 | Yük | 20 oturum, 200 istek, hepsi 200 | 200 isteğin hepsi 200 döndü; en yavaşı 218 ms | PASS | `7_es_zamanli/test_es_zamanli.txt` | – |

TC-F01'in elle yapılan adımında örnek verideki talep 4 kullanıldı (tahmini 2 gün, son tarih 04.12.2026); bu yüzden gecikme 3 değil 25 gündür. TC-R01, TC-R03 ve TC-R04 yalnızca otomatik çalıştırıldı.

### Statik bulguların doğrulama testleri ve bulunan hatalar

| Test | Beklenen | Düzeltmeden önce | Düzeltmeden sonra | Jira hata |
|---|---|---|---|---|
| S-01: sayaç veritabanına ulaşamıyor | Sayfa 200 ile açılır | **FAIL** – 500 (`2_…`) | PASS (`3_…`) | SVATMP-150 |
| S-02: modül kurulu veritabanına ekleniyor | Modül eklenir, veri korunur | **FAIL** – `UndefinedFunction` (`2_…`) | PASS (`3_…`) | SVATMP-151 |
| Aynı dakikada ödeme ve teslim | Teslim kaydedilir | **FAIL** (`4_teslim_hatasi/duzeltmeden_once.txt`) | PASS (`duzeltmeden_sonra.txt`) | SVATMP-152 |
| TC-F10: karar süresi değişince uygulama yeni süreyi kullanıyor | Yeni süre hemen geçerli olur | **FAIL** – eski süre (`7_…/test_gecikme_ilk.txt`) | PASS (`7_…/test_gecikme.txt`) | SVATMP-162 |

Üçüncü hata modülden önce, 28.12.2026 21:14'teki test çalıştırmasında bulunup düzeltildi. O çalıştırmanın çıktısı dosyaya kaydedilmemişti; hata 29.12'de, düzeltme satırı çıkarılmış ayrı bir kopyada yeniden üretilerek belgelendi.

## 3. Ürün hatası olmayan başarısızlık

**TC-F05** ilk çalıştırmada kaldı. Uygulama doğru sonucu gösteriyordu; test betiğindeki tarih silme ifadesi bir boşluğu da sildiği için karşılaştırma tutmadı. Test beklentisi değil, betikteki karşılaştırma düzeltildi. Ürün hatası olmadığı için Jira'da hata kaydı açılmadı.

**TC-E05** ilk çalıştırmada kaldı. Uygulama beklendiği gibi tek cihaz ve tek talep oluşturmuştu; betik ise planda olmayan bir koşulu, ilk gelen isteğin kazanmasını da arıyordu. PostgreSQL benzersizlik denetiminde sıra garantisi vermez. Fazla koşul betikten çıkarıldı; plandaki beklenti değişmedi.

**Karşı deney:** Testlerin çakışmayı gerçekten yakaladığını görmek için satır kilidi (`FOR UPDATE`) ayrı bir kopyada kaldırıldı. 11 testin 7'si kaldı (`7_es_zamanli/kilitsiz_kopya.txt`). Bu 7 durumda da ikinci işlem reddedildi; kalan nokta, kullanıcının gördüğü iletinin genel ya da farklı olmasıydı.

## 4. Değerlendirme

| | Toplam | PASS | FAIL | BLOCKED |
|---|:--:|:--:|:--:|:--:|
| Test case (son durum) | 28 | 28 | 0 | 0 |
| – ilk çalıştırma | 28 | 25 | 3 (TC-F10 ürün hatası; TC-F05 ve TC-E05 test betiği) | 0 |
| Otomatik test (son durum) | 126 | 126 | 0 | 0 |

**Karşılanan gereksinimler:** FR-01…FR-13 masaüstü uygulamasında uçtan uca çalıştırıldı (TC-D02). FR-14 ve FR-15'in bütün kabul kriterleri, BR-15, BR-16, NFR-04 ve FR-08 ile yeni uyarı için NFR-02. Aynı anda gelen işlemlerde FR-01, FR-02, FR-04, FR-05, FR-10 ve FR-12 (TC-E01…E05). Mevcut işlevlerde modül öncesi geçen 99 testin 99'u modülden sonra da geçti; bu testlerin kapsadığı işlevlerde regresyon görülmedi.

**Kapsamın sınırları:**

- Eş zamanlılık aynı kayda gelen ikişer istekle, yük ise tek bilgisayarda 20 oturumla denendi. İnceleme, onarım, teslim ve yeniden atama işlemleri aynı anda denenmedi; daha yüksek veya uzun süreli yük de sınanmadı.
- Sorgu süreleri tek kullanıcıyla, geliştirme bilgisayarında ölçüldü.
- Masaüstü sürümü yalnızca Windows 11'de denendi. Kurulum paketi (setup.exe) yoktur; Python ve PostgreSQL kurulu olmalıdır.
- Tarayıcı testleri yalnızca Chromium tabanlı tarayıcıda yapıldı; ekran okuyucuyla erişilebilirlik denenmedi.
- Gecikme gerçek zaman beklenerek değil, kayıtların tarihi geriye alınarak veya hesaplama zamanı parametreyle verilerek sınandı.

**Kalan riskler:**

- Gecikme takvim günüyle hesaplanır; hafta sonu ve tatiller düşülmez.
- Uyarı yalnızca uygulama içinde görünür; e-posta veya SMS gönderilmez.

Testler yalnızca denenen durumların beklendiği gibi çalıştığını gösterir; sistemin hatasız olduğunu kanıtlamaz.
