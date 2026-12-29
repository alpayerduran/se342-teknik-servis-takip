# Teknik Servis ve Tamir Takip Sistemi

SE 342 Yazılım Testi ve Doğrulama – Vize projesi ve final çalışması

Müşterilerin arızalı cihazları için servis talebi açtığı, talebin teknisyene atanıp incelendiği, fiyat teklifinin müşteri onayına sunulduğu ve onarım ile teslimin takip edildiği sistemin gereksinim, tasarım, veritabanı ve statik test çalışması.

**Sürüm 1.1:** teknisyen değişikliği (yeniden atama), teklif revizyonu, bildirimler, ödeme takibi ve yönetici raporları gereksinim, tasarım, veritabanı ve test düzeyinde eklendi (FR-09…13).

## Final (Alpay Erduran, 230706002)

- **Dal:** bu bireysel final `final-alpay` dalındadır. Ortak vize teslimi `main` dalında ve `vize` etiketindedir.
- **Web uygulaması:** FR-01…FR-13, giriş ve rol bazlı yetki (`uygulama/`, Flask + PostgreSQL).
- **Yeni modül:** gecikme uyarısı (FR-14 onarım gecikmesi, FR-15 karar bekleyen teklif).
- **Masaüstü uygulaması:** Electron penceresi, sunucuyu kendisi başlatır (`masaustu/`, NFR-04).
- **Testler:** 28 test case (28 PASS), 126 otomatik test (126 geçti; eş zamanlı işlemler dahil), masaüstünde 35 uçtan uca kontrol; modülden önceki 99 test modülden sonra tekrarlandı.
- **Video:** https://youtu.be/FTbo_4qLQuw
- **Jira:** SVATMP-142 epiği ve altındaki SVATMP-143…153, 162, 163; 30 alt görev: SVATMP-166…195 (etiket: `final-alpay`).

Çalıştırmak için (PostgreSQL ve Python 3 gerekir; ayrıntı `uygulama/README.md`):

```powershell
cd uygulama
python -m venv .venv
.venv\Scripts\python -m pip install -r requirements.txt
.venv\Scripts\python kur.py
.venv\Scripts\python uygulama.py
```

Son komut uygulamayı tarayıcı için açar (http://localhost:5000). Masaüstü penceresi için onun yerine (Node.js gerekir):

```powershell
cd ..\masaustu
npm install
npm start
```

| Yol | İçerik |
|-----|--------|
| `uygulama/` | Uygulama kodu, ek veritabanı betikleri (`sql/`), testler (`tests/`) ve test kanıtları (`kanit/`) |
| `masaustu/` | Electron masaüstü uygulaması ve uçtan uca testi (`npm test`) |
| `final/test_plani.md` | FR-14, FR-15 ve 28 test case (çalıştırılmadan önce) |
| `final/statik_inceleme.md` | Modülün statik incelemesi (S-01…S-07) |
| `final/test_sonuclari.md` | Gerçek sonuçlar, hatalar, tekrar testler ve değerlendirme |

Aşağıdaki bölümler iki kişilik vize çalışmasını anlatır.

## Ekip ve katkılar

| Üye | Öğrenci no | Sorumlu olduğu işler (Jira epikleri) |
|-----|-----------|--------------------------------------|
| Alpay Erduran | 230706002 | Gereksinim analizi ve SRS (SVATMP-1): kapsam ve varsayımlar, roller ve yetki matrisi, iş kuralları, belirsizlikler, SRS belgesi, izlenebilirlik matrisi · FR-01…05, NFR-01, NFR-03 · v1.1: FR-09 yeniden atama (SVATMP-127), FR-10 teklif revizyonu (SVATMP-128) · Use Case ve Sequence diyagramları (SVATMP-30, 31) · Negatif testler (SVATMP-37) · Statik test yöntemleri (SVATMP-38) ve ERD/SQL incelemesi (SVATMP-40) |
| Cengiz Derin | 230706011 | Durum modeli ve geçiş tablosu (SVATMP-24) · FR-06…08, NFR-02 · v1.1: FR-11 bildirimler (SVATMP-129), FR-12 ödeme takibi (SVATMP-130), FR-13 yönetici raporları (SVATMP-131) · ERD (SVATMP-32), `schema.sql`, `seed.sql`, sorgular ve performans testi (SVATMP-33…36, 65) · Gereksinim/UML incelemesi (SVATMP-39), bulguların kaydı ve düzeltmeler (SVATMP-41) · LLM kullanım kaydı (SVATMP-29) · README (SVATMP-43) |

Karar toplantısı (roller, durum modeli, iş kuralları) ve statik incelemenin bulgu toplantısı birlikte yapıldı.

## Jira

- Proje: **SVATMP** – https://alpayerduran.atlassian.net/jira/software/projects/SVATMP/boards/35/backlog
- 9 epik, 16 kullanıcı hikâyesi (her FR ve NFR için bir hikâye; v1.1 hikâyeleri SVATMP-127…131), 21 görev, 83 alt görev; 3 sprint (tüm kayıtların başlangıç ve bitiş tarihi tanımlı):
  - Sprint 1 (19.11–25.11): Gereksinim analizi
  - Sprint 2 (26.11–02.12): UML tasarımı ve veritabanı
  - Sprint 3 (03.12–09.12): Statik test ve teslim
- Her teslim dosyası, ilgili Jira görevine ek olarak yüklenmiştir.

## Klasör yapısı

| Yol | İçerik |
|-----|--------|
| `gereksinimler.md` | SRS v1.2 (final: FR-14, FR-15): roller (Servis Yöneticisi dahil) ve yetki matrisi, durum modeli (T0–T7), iş kuralları BR-01…14, FR-01…13, NFR-01…03, varsayımlar, izlenebilirlik matrisi |
| `uml/use_case.png` (`.svg`, kaynak `use_case.py`) | Use Case diyagramı: 4 aktör, UC-01…UC-18, «include» ve «extend» (UC-12 Cihazı kaydet → UC-01) |
| `uml/sequence.png` (`.svg`, kaynak `.puml`) | Sequence diyagramı: talep açılışından teklif kararına, kabul ve ret yolları; v1.1: yeniden atama, teklif revizyonu ve bildirimler (mesaj 01–50) |
| `uml/erd.png` (`.svg`, kaynak `.puml`) | ERD: 8 vize tablosu ve finalde eklenen `user_credential`; ilişkiler, kısıtlar |
| `veritabani/schema.sql` | Tablolar, `CHECK`/FK kısıtları, indeksler, iş kuralı ve bildirim trigger'ları, 4 rapor görünümü (view) |
| `veritabani/seed.sql` | Örnek veri: 11 kullanıcı (1 yönetici), 10 cihaz, 10 talep, 8 teklif (1 revizyon), 44 durum geçmişi, 1 yeniden atama, 2 ödeme, 57 bildirim (trigger ile) |
| `veritabani/queries.sql` | Sorgu 1–3 (istenen), Sorgu 4–11 (v1.1) + NFR-03 kontrol sorgusu + `EXPLAIN` |
| `veritabani/tests/negative_tests.sql` | 53 test: geçersiz işlemlerin reddedildiğinin ve geçerli işlemlerin çalıştığının kontrolü |
| `veritabani/tests/performance_test.sql` | NFR-02: 10.000 talep ve 50+ teknisyenle süre ölçümü |
| `veritabani/calistir.py` | Hepsini sırayla çalıştırıp çıktıları kaydeden betik |
| `veritabani/servis_takip_dump.sql` | Veritabanının tam dökümü (`pg_dump`, PostgreSQL 18): şema, trigger'lar, görünümler ve örnek veri tek dosyada; tek komutla geri yüklenir |
| `veritabani/sorgu_ciktilari/` | Kaydedilmiş çıktılar (aşağıya bakın) |
| `veritabani/test_ekran_goruntuleri/` | Test çıktılarının ekran görüntüleri (gerçek PowerShell penceresi): `calistir.py` çalıştırması, 53/53 negatif test, NFR-02 performans testi (2 parça), Sorgu 1 ve 2 |
| `statik_inceleme.md`, `statik_inceleme/` | Statik test raporu: 4 yöntem, kontrol listesi, 9 bulgu (B-01…B-06; v1.1 ek incelemesi B-07…B-09) ve önce/sonra kanıtları |
| `llm_kullanim_kaydi.md` | LLM kullanım kaydı (SVATMP-29): her kullanımda istenen, LLM çıktısı, doğrulama ve yapılan düzeltmeler (L-01…L-16 vize, L-17…L-22 final) |
| `tools/plantuml.jar` | Diyagramları yeniden üretmek için PlantUML |

## Veritabanı

- **PostgreSQL** (PostgreSQL 18.6 ile test edildi; 13 ve üstü sürümlerde çalışması beklenir).
- Veritabanı adı: `servis_takip`.
- Tablolar: `app_user` (rol: `CUSTOMER`, `SERVICE_AGENT`, `TECHNICIAN`, `MANAGER`), `device`, `service_request`, `quote` (sürümlü), `status_history`, `assignment_history`, `payment`, `notification`.
- Görünümler (FR-13): `v_technician_workload`, `v_repair_duration`, `v_quote_statistics`, `v_payment_summary`.
- İş kuralları veritabanında zorlanır. Örneğin teklif kabul edilmeden `IN_REPAIR` olunamaz (BR-05). Tanımsız durum geçişi reddedilir (BR-09). Durum geçmişi değiştirilemez ve silinemez; geçmiş kaydı eksik bir durum değişikliği COMMIT edilemez (BR-10). Teknisyen yalnızca `ASSIGNED`/`IN_INSPECTION` durumunda ve gerekçeli kayıtla değiştirilebilir (BR-12). Ödeme alınmadan teslim yapılamaz (BR-13). Teklif en fazla iki kez revize edilir; eski sürüm `SUPERSEDED` olur (BR-14).

## "Açık talep" tanımı (BR-11)

Durumu **`DELIVERED`** veya **`CLOSED_REJECTED`** **olmayan** her talep açıktır.

| Durum | Açık mı? |
|-------|:-------:|
| `OPENED` | Evet |
| `ASSIGNED` | Evet |
| `IN_INSPECTION` | Evet |
| `QUOTED` | Evet |
| `IN_REPAIR` | Evet |
| `REPAIRED` | Evet |
| `DELIVERED` | Hayır |
| `CLOSED_REJECTED` | Hayır |

Sorgu 1'deki filtre bu tanımın aynısıdır: `WHERE r.status NOT IN ('DELIVERED', 'CLOSED_REJECTED')`.

## SQL çalıştırma sırası

```
1. schema.sql                   tablolar, kısıtlar, indeksler, trigger'lar
2. seed.sql                     örnek veri
3. queries.sql                  istenen sorgular
4. tests/negative_tests.sql     negatif testler (BEGIN … ROLLBACK; veriyi değiştirmez)
5. tests/performance_test.sql   performans testi (BEGIN … ROLLBACK; veriyi değiştirmez)
```

### Kolay yol: tek komut

Gerekenler: PostgreSQL ve Python 3. `postgres` şifresini önce oturuma verin. Betik şifre sormaz ve saklamaz; şifre `%APPDATA%\postgresql\pgpass.conf` dosyasında da tutulabilir.

```powershell
$env:PGPASSWORD = "postgres-sifreniz"
cd veritabani
python calistir.py
```

Betik `servis_takip` veritabanını **silip yeniden oluşturur** ve beş dosyayı yukarıdaki sırayla çalıştırır. Çıktıları `veritabani/sorgu_ciktilari/` klasörüne yazar. Testlerden biri başarısız olursa hata koduyla çıkar. `psql` bulunamazsa PostgreSQL'in `bin` klasörünü PATH'e ekleyin veya `PSQL` ortam değişkenine `psql.exe` yolunu verin.

### Hazır döküm dosyasından

`servis_takip_dump.sql`, `schema.sql` + `seed.sql` çalıştırıldıktan sonraki veritabanının birebir kopyasıdır (10 talep, 44 geçmiş kaydı, 8 tablo, 23 trigger). Sorgu ve testleri çalıştırmadan veritabanını incelemek için:

```powershell
cd veritabani
psql -U postgres -c "CREATE DATABASE servis_takip"
psql -U postgres -d servis_takip -v ON_ERROR_STOP=1 -f servis_takip_dump.sql
```

### Elle (psql ile)

```powershell
cd veritabani
psql -U postgres -c "CREATE DATABASE servis_takip"
psql -U postgres -d servis_takip -v ON_ERROR_STOP=1 -f schema.sql
psql -U postgres -d servis_takip -v ON_ERROR_STOP=1 -f seed.sql
psql -U postgres -d servis_takip -f queries.sql
psql -U postgres -d servis_takip -f tests/negative_tests.sql
psql -U postgres -d servis_takip -f tests/performance_test.sql
```

## Sorgular ve sonuçları

Kaydedilmiş çıktı: `veritabani/sorgu_ciktilari/sorgu_ciktilari.txt`

**Sorgu 1 – Seçilen teknisyene atanmış açık talepler** (FR-08 a). Parametre: `technician_id = 3` (Mert Kaya). Sonuç 3 satırdır: talep 3 `REPAIRED`, talep 5 `QUOTED`, talep 7 `ASSIGNED`. Teknisyenin `DELIVERED` durumundaki talep 1'i açık sayılmadığı için listede yoktur. Sınır durumu: açık işi olmayan teknisyen 5 için sonuç boş döner, hata vermez.

**Sorgu 2 – Müşteri kararı bekleyen teklifler** (FR-08 b). `quote.status = 'PENDING'` olan 2 teklif çıkar: talep 9 (revize teklif, 1.200 TL, 04.12) ve talep 5 (1.800 TL, 05.12), en eski teklif önce.

**Sorgu 3 – Bir talebin durum geçmişi** (FR-07). Talep 1'in `NULL → OPENED`'dan `DELIVERED`'a kadar kronolojik kaydını listeler.

**Sorgu 4 – Yeniden atama geçmişi** (FR-09). Talep 6'nın Burak Şahin'den Elif Demir'e devri, gerekçesiyle (1 satır).

**Sorgu 5 – Teklif sürümleri** (FR-10). Talep 9: sürüm 1 (1.500 TL, `SUPERSEDED`) ve sürüm 2 (1.200 TL, `PENDING`).

**Sorgu 6 – Okunmamış bildirimler** (FR-11). Kullanıcı 10 için 12 bildirim.

**Sorgu 7 – Ödeme durumu** (FR-12). Talep 1 ve 10 `ALINDI`, talep 3 (`REPAIRED`) `BEKLİYOR`.

**Sorgu 8–11 – Yönetici raporları** (FR-13). Teknisyen iş yükü (Mert Kaya 3, Elif Demir 3, Burak Şahin 0 açık talep), ortalama teslim ve onarım süreleri, teklif istatistikleri (2 bekleyen, 4 kabul, 1 ret, 1 revize; kabul oranı %80,0; ortalama kabul tutarı 1.362,50 TL), aylık tahsilat özeti.

## Test sonuçları

| Dosya | Sonuç | Çıktı |
|-------|-------|-------|
| `tests/negative_tests.sql` | 53/53 test geçti (NFR-01 yetki/geçerlilik, iş kuralları, NFR-03 geçmiş bütünlüğü, v1.1: TC-09…13) | `sorgu_ciktilari/negatif_test_ciktilari.txt` |
| `queries.sql` NFR-03 kontrolü | 10 talebin 10'u tutarlı (`UYGUN`) | `sorgu_ciktilari/sorgu_ciktilari.txt` |
| `tests/performance_test.sql` | 10.010 talepte Sorgu 1 ortalama ≈1,6 ms, Sorgu 2 ≈4,7 ms (ölçüt: < 1 sn). Plan, `idx_request_technician_status` ve `idx_quote_status_created` indekslerini kullanıyor. | `sorgu_ciktilari/performans_test_ciktisi.txt` |

Süreler bilgisayara göre değişir; ölçüt yalnızca 1 saniyenin altında kalmasıdır.

## Diyagramları yeniden üretmek (isteğe bağlı)

Java ve Python (`matplotlib`) gerekir:

```powershell
cd uml
java -DPLANTUML_LIMIT_SIZE=16384 -jar ../tools/plantuml.jar -tpng -charset UTF-8 sequence.puml erd.puml
python use_case.py
```
