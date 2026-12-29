# Teknik Servis ve Tamir Takip Sistemi
## Yazılım Gereksinim Belirtimi (SRS) – v1.2

| | |
|---|---|
| **Ders** | SE 342 Yazılım Testi ve Doğrulama – Vize projesi, final sürümü |
| **Hazırlayan** | Vize (v1.0, v1.1): Alpay Erduran (230706002), Cengiz Derin (230706011) · Final (v1.2): Alpay Erduran (230706002) |
| **Tarih** | 29 Aralık 2026 (vize sürümü: 9 Aralık 2026) |
| **Jira projesi** | https://alpayerduran.atlassian.net/jira/software/projects/SVATMP/boards/35/backlog |
| **Belge durumu** | Gözden geçirmeye hazır (statik inceleme: bkz. `statik_inceleme.md`) |

**Sürüm geçmişi**

| Sürüm | Tarih | Değişiklik | Yapan |
|------|-------|-----------|-------|
| 0.1 | 09.12.2026 | İlk taslak | |
| 1.0 | 09.12.2026 | Statik inceleme bulgularına göre düzeltildi | |
| 1.1 | 09.12.2026 | FR-09…FR-13 eklendi (yeniden atama, teklif revizyonu, bildirim, ödeme, yönetici raporları); BR-12…BR-14, V-10, V-11, Q-06, Q-07 eklendi; V-02, V-03, BR-02, BR-04, BR-08 ve kapsam güncellendi; sequence diyagramına FR-09…FR-11 adımları eklendi (mesaj 01–50); v1.1 statik incelemesi (B-07: TRUNCATE koruması) | |
| 1.2 | 29.12.2026 | Final: gecikme uyarısı modülü (FR-14, FR-15, BR-15, BR-16, UC-18); web uygulaması ve giriş kapsama alındı; ERD'ye `user_credential` eklendi; masaüstü sürümü (NFR-04); NFR-02, V-05, V-11, Q-02 ve izlenebilirlik matrisi güncellendi | Alpay Erduran |

---

## 1. Giriş

### 1.1 Amaç
Bu belge, arızalı cihazlar için açılan servis taleplerinin; teknisyene atanması, incelenmesi, fiyat teklifi verilmesi, müşteri kararı, onarım ve teslim adımlarını uçtan uca takip eden sistemin gereksinimlerini tanımlar. Her gereksinim **benzersiz kimlikli, tek bir ihtiyacı anlatan ve test edilebilir** biçimde yazılmıştır; her birinin nasıl doğrulanacağı yanında belirtilmiştir.

### 1.2 Problem
Servis süreçlerinde talepler, teklifler ve müşteri onayları telefon, kâğıt form ve mesaj gibi farklı kanallara dağılır. Bu durum şunlara yol açar:
- Hangi cihazın hangi teknisyende ve hangi aşamada olduğu bilinmez.
- Müşteri onayı alınmadan onarıma başlanabilir ve ücret anlaşmazlığı çıkar.
- Bir talebin geçmişi (kim, ne zaman, neyi değiştirdi) sonradan kanıtlanamaz.

### 1.3 Tanımlar ve kısaltmalar

| Terim | Tanım |
|-------|-------|
| Servis talebi | Müşterinin tek bir arızalı cihaz için açtığı onarım kaydı |
| Fiyat teklifi | Teknisyenin inceleme sonrası onarım için önerdiği ücret ve süre |
| Açık talep | Durumu `DELIVERED` veya `CLOSED_REJECTED` olmayan talep (bkz. BR-11) |
| Durum geçmişi | Bir talebin tüm durum değişikliklerinin değiştirilemez kaydı |
| FR / NFR / BR | İşlevsel gereksinim / İşlevsel olmayan gereksinim / İş kuralı |
| UC / TC | Kullanım senaryosu (use case) / Test durumu (test case) |
| MoSCoW | Öncelik: **M**ust, **S**hould, **C**ould, **W**on't |

### 1.4 Paydaşlar

| Paydaş | İlgi alanı |
|--------|-----------|
| Müşteri | Cihazının durumunu görmek, ücreti onaylamadan onarım yapılmamasını güvenceye almak |
| Servis Görevlisi | Talepleri teknisyenlere dengeli dağıtmak, teslimleri yönetmek |
| Teknisyen | Kendi iş listesini görmek, teklif ve onarım bilgisini girmek |
| Servis Yöneticisi (dolaylı) | Bekleyen teklifleri ve iş yükünü raporlamak |

---

## 2. Genel tanım

### 2.1 Kullanıcı rolleri ve yetki matrisi

Tüm kullanıcılar tek bir kullanıcı tablosunda (`app_user`) rol alanıyla tutulur: `CUSTOMER`, `SERVICE_AGENT`, `TECHNICIAN`, `MANAGER`.

| İşlem | Müşteri | Servis Görevlisi | Teknisyen | Servis Yöneticisi |
|-------|:------:|:----------------:|:---------:|:-----------------:|
| Servis talebi açma | ✔ (kendi adına) | – | – | – |
| Talebi teknisyene atama | – | ✔ | – | – |
| Talebi başka teknisyene yeniden atama (FR-09) | – | ✔ (teklif verilmeden önce) | – | – |
| İnceleme başlatma / not girme | – | – | ✔ (yalnızca kendisine atanan) | – |
| Fiyat teklifi hazırlama ve revize etme (FR-10) | – | – | ✔ (yalnızca kendisine atanan) | – |
| Teklifi kabul / ret etme | ✔ (yalnızca kendi talebi) | – | – | – |
| Onarımı tamamlandı olarak işaretleme | – | – | ✔ (yalnızca kendisine atanan) | – |
| Ödemeyi kaydetme (FR-12) | – | ✔ | – | – |
| Cihazı teslim etme | – | ✔ | – | – |
| Talep ve durum geçmişini görüntüleme | ✔ (kendi talepleri) | ✔ (tümü) | – | ✔ (tümü) |
| Kendi bildirimlerini görüntüleme (FR-11) | ✔ | ✔ | ✔ | ✔ |
| Teknisyene göre açık talepleri listeleme | – | ✔ | ✔ (yalnızca kendisi) | ✔ |
| Karar bekleyen teklifleri listeleme | – | ✔ | – | ✔ |
| Yönetici raporlarını görüntüleme (FR-13) | – | – | – | ✔ |
| Gecikme uyarılarını görüntüleme (FR-14, FR-15) | – | ✔ (tümü) | ✔ (yalnızca kendi talepleri) | ✔ (tümü) |

### 2.2 Talep yaşam döngüsü (durum modeli)

| Durum | Anlamı | Açık mı? |
|-------|--------|:-------:|
| `OPENED` | Müşteri talebi açtı, henüz atanmadı | Evet |
| `ASSIGNED` | Talep bir teknisyene atandı | Evet |
| `IN_INSPECTION` | Teknisyen cihazı inceliyor | Evet |
| `QUOTED` | Teklif hazırlandı, müşteri kararı bekleniyor | Evet |
| `IN_REPAIR` | Teklif kabul edildi, onarım sürüyor | Evet |
| `REPAIRED` | Onarım bitti, teslim bekleniyor | Evet |
| `DELIVERED` | Cihaz müşteriye teslim edildi | Hayır |
| `CLOSED_REJECTED` | Teklif reddedildi, talep kapandı | Hayır |

**Durum geçiş tablosu** – tabloda olmayan her geçiş geçersizdir (BR-09).

| # | Önceki durum | Yeni durum | Yapan | Koşul (guard) | Gereksinim |
|---|-------------|-----------|-------|---------------|-----------|
| T0 | – | `OPENED` | Müşteri | Zorunlu alanlar dolu | FR-01 |
| T1 | `OPENED` | `ASSIGNED` | Servis Görevlisi | Atanan kullanıcı `TECHNICIAN` rolünde | FR-02 |
| T2 | `ASSIGNED` | `IN_INSPECTION` | Teknisyen | Talep bu teknisyene atanmış | FR-03 |
| T3 | `IN_INSPECTION` | `QUOTED` | Teknisyen | Geçerli bir teklif (sürüm 1) oluşturuldu | FR-03 |
| T4 | `QUOTED` | `IN_REPAIR` | Müşteri | Teklif `ACCEPTED` | FR-04 |
| T5 | `QUOTED` | `CLOSED_REJECTED` | Müşteri | Teklif `REJECTED` | FR-05 |
| T6 | `IN_REPAIR` | `REPAIRED` | Teknisyen | Talep bu teknisyene atanmış | FR-06 |
| T7 | `REPAIRED` | `DELIVERED` | Servis Görevlisi | Teslim tarihi girildi ve ödeme alındı (BR-13) | FR-06, FR-12 |

**Teklif durumları:** `PENDING` → `ACCEPTED`, `PENDING` → `REJECTED` (müşteri kararı) veya `PENDING` → `SUPERSEDED` (teknisyen revizyonu; yerine bir sonraki sürüm `PENDING` olarak verilir, FR-10). Karar verilen veya revize edilen teklif değişmez.

**Durum değiştirmeyen işlemler:** Yeniden atama (FR-09), teklif revizyonu (FR-10) ve ödeme kaydı (FR-12) talebin durumunu değiştirmez; kendi tablolarına (`assignment_history`, `quote`, `payment`) kaydedilir.

### 2.3 Kısıtlar
- **K-01:** Vize kapsamında web arayüzü veya çalışan uygulama geliştirilmez; gereksinimler veritabanı kısıtları, SQL sorguları ve tasarım belgeleri üzerinden doğrulanır. (v1.2: finalde web uygulaması geliştirildi; bkz. Bölüm 6.)
- **K-02:** Veritabanı ilişkisel olmalı; `schema.sql` boş bir veritabanında hatasız çalışmalıdır.
- **K-03:** Proje planı ve takibi Jira'da yapılır; her Jira kaydı ilgili gereksinim kimliğini taşır.

---

## 3. İş kuralları (BR)

| ID | İş kuralı | Uygulandığı yer |
|----|-----------|----------------|
| **BR-01** | Yeni açılan her talep `OPENED` durumunda başlar. | `DEFAULT 'OPENED'` + trigger `trg_request_insert` (başka durumla açılışı reddeder) |
| **BR-02** | Bir talep aynı anda yalnızca bir teknisyene atanır ve atanan kullanıcı `TECHNICIAN` rolünde olmalıdır. | FK `technician_id` + `CHECK chk_request_technician` + trigger `trg_request_update` (rol; ilk atama yalnızca T1'de, sonrası BR-12) |
| **BR-03** | İnceleme, teklif ve onarım işlemlerini yalnızca talebe atanmış teknisyen yapabilir. | Trigger `trg_history_insert`: T2, T3, T6 yalnızca talebe atanmış teknisyen tarafından kaydedilebilir |
| **BR-04** | Bir talebin aynı anda en fazla bir geçerli (`SUPERSEDED` olmayan) teklifi olur ve en fazla 3 teklif sürümü verilir; teklif tutarı 0'dan büyük olmalıdır. | `uq_quote_active` (kısmi benzersiz indeks), `UNIQUE(request_id, version)`, `CHECK(version BETWEEN 1 AND 3)`, `CHECK(amount > 0)` |
| **BR-05** | **Teklif kabul edilmeden onarım başlayamaz.** | Trigger `trg_request_update`: `IN_REPAIR` için `ACCEPTED` teklif şartı |
| **BR-06** | Teklif yalnızca talebin sahibi olan müşteri tarafından ve yalnızca `PENDING` durumundayken karara bağlanabilir; verilen karar geri alınamaz. | `CHECK chk_quote_decided_at` + trigger `trg_quote_update` (yalnızca `PENDING`, karar geri alınamaz) + `trg_history_insert` (yalnızca talebin sahibi müşteri) |
| **BR-07** | Teklifi reddedilen talep `CLOSED_REJECTED` olur ve yeniden açılamaz; müşteri isterse yeni talep açar. | Trigger `trg_request_update`: T5 yalnızca `REJECTED` teklifle; kapanmış talep değiştirilemez |
| **BR-08** | Cihaz yalnızca `REPAIRED` durumundaki talep için teslim edilebilir ve teslim tarihi zorunludur; ödemesi alınmamış cihaz teslim edilemez (BR-13). | T7 geçişi (trigger) + `CHECK chk_request_delivered_at` |
| **BR-09** | Yalnızca 2.2'deki geçiş tablosunda tanımlı durum geçişleri yapılabilir; durum atlanamaz. | Trigger `trg_request_update` (T1–T7 dışındaki geçişleri reddeder) |
| **BR-10** | Her durum değişikliği; talep, önceki durum, yeni durum, değişikliği yapan kullanıcı ve zaman ile kaydedilir. Bu kayıtlar değiştirilemez ve silinemez. | `status_history` + trigger'lar: `trg_history_insert` (tutarlılık, yetki), `trg_history_no_update_delete` / `trg_history_no_truncate`, ertelenmiş `trg_request_history_complete` (kaydı eksik değişiklik COMMIT edilemez) |
| **BR-11** | "Açık talep", durumu `DELIVERED` veya `CLOSED_REJECTED` olmayan taleptir. | `queries.sql`, `v_technician_workload`, README |
| **BR-12** | Talep yalnızca `ASSIGNED` veya `IN_INSPECTION` durumundayken, yalnızca servis görevlisi tarafından ve gerekçe yazılarak başka bir teknisyene yeniden atanabilir; her yeniden atama değiştirilemez biçimde kaydedilir. | Trigger `trg_request_update` + `trg_assignment_insert`, ertelenmiş `trg_request_assignment_complete` (kaydı eksik yeniden atama COMMIT edilemez), `CHECK reason`, `trg_assignment_readonly`, `trg_assignment_no_truncate` |
| **BR-13** | Ödeme yalnızca `REPAIRED` durumundaki talep için, kabul edilen teklif tutarının tamamı olarak ve servis görevlisi tarafından alınır; ödeme alınmadan teslim yapılamaz. Ödeme kaydı değiştirilemez ve silinemez. | `payment` (`UNIQUE request_id`, `CHECK method`) + trigger `trg_payment_insert`, `trg_payment_readonly`, `trg_payment_no_truncate`, `trg_request_update` (T7 koşulu) |
| **BR-14** | Teklif yalnızca talep `QUOTED` ve teklif `PENDING` iken, talebe atanmış teknisyen tarafından revize edilir: eski sürüm `SUPERSEDED` olur, yeni sürüm aynı işlemde `PENDING` olarak verilir. Teklifin içeriği yerinde değiştirilemez. | Trigger `trg_quote_insert`, `trg_quote_update`, ertelenmiş `trg_quote_revision_complete` |
| **BR-15** | Gecikme uyarısı saklanmaz; her görüntülemede güncel veriden hesaplanır. Geciken iş yoksa sayı 0'dır. | `fn_gecikmeler()` (`uygulama/sql/02_gecikme.sql`) |
| **BR-16** | Görevli ve yönetici tüm uyarıları, teknisyen yalnızca kendisine atanmış taleplerinkini görür; müşteri uyarıları görmez. | `uygulama/servis/gecikme.py` |

---

## 4. İşlevsel gereksinimler (FR)

> Her FR şu yapıdadır: kullanıcı hikâyesi → gereksinim cümlesi → kabul kriterleri (pozitif, negatif ve sınır senaryoları) → ilgili kurallar → doğrulama yöntemi → izlenebilirlik.
> **Doğrulama:** Vizede statik inceleme ve SQL ile; finalde birim, entegrasyon ve sistem testleriyle.

---

### FR-01 · Servis talebi oluşturma
**Öncelik:** Must · **Jira:** SVATMP-11 · **Use case:** UC-01, UC-12 («extend»: cihaz sistemde kayıtlı değilse)

**Kullanıcı hikâyesi:** Bir müşteri olarak, arızalı cihazımın bilgilerini ve arızayı girerek servis talebi açmak istiyorum, böylece cihazımın onarım sürecini başlatıp takip edebilirim.

**Gereksinim:** Sistem, müşterinin cihaz türü, marka, model, seri numarası ve arıza açıklaması girerek servis talebi oluşturmasına izin vermeli; talebi `OPENED` durumunda kaydetmeli ve benzersiz bir talep numarası vermelidir.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – Başarılı talep (pozitif) | Müşteri sistemde kayıtlı | Tüm zorunlu alanları doldurup talebi gönderir | Talep oluşur, durumu `OPENED`, oluşturma zamanı kayıtlı; durum geçmişine `NULL → OPENED` kaydı düşer |
| S2 – Eksik arıza açıklaması (negatif) | Müşteri sistemde kayıtlı | Arıza açıklamasını boş bırakır | Talep kaydedilmez |
| S3 – Kayıtsız müşteri (negatif) | Müşteri kimliği sistemde yok | Cihaz kaydederek talep oluşturmaya çalışır | `device.customer_id` FK kısıtı ve rol kontrolü nedeniyle cihaz, dolayısıyla talep kaydedilmez |
| S4 – Aynı müşterinin ikinci talebi (sınır) | Müşterinin açık bir talebi var | Başka bir cihaz için yeni talep açar | İkinci talep ayrı numarayla oluşur |

**İlgili kurallar:** BR-01, BR-10 · NFR-01, NFR-03
**Doğrulama:** Statik inceleme (UC-01, ERD), SQL: geçerli ve geçersiz `INSERT` denemeleri · Final: entegrasyon testi
**Test durumları:** TC-01-01 … TC-01-04

---

### FR-02 · Talebi teknisyene atama
**Öncelik:** Must · **Jira:** SVATMP-12 · **Use case:** UC-02

**Kullanıcı hikâyesi:** Bir servis görevlisi olarak, yeni açılan talepleri uygun bir teknisyene atamak istiyorum, böylece her cihazın sorumlusu belli olur.

**Gereksinim:** Sistem, servis görevlisinin `OPENED` durumundaki bir talebi `TECHNICIAN` rolündeki tek bir kullanıcıya atamasına izin vermeli ve talebi `ASSIGNED` durumuna geçirmelidir.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – Başarılı atama | Talep `OPENED` | Görevli talebi bir teknisyene atar | Talepte teknisyen kayıtlı, durum `ASSIGNED`; geçmişe `OPENED → ASSIGNED` kaydı düşer |
| S2 – Teknisyen olmayan kullanıcı (negatif) | Talep `OPENED` | Talebi `CUSTOMER` rolündeki bir kullanıcıya atamaya çalışır | Atama reddedilir |
| S3 – Uygun olmayan durum (negatif) | Talep `IN_REPAIR` | Yeniden atama yapmaya çalışır | Geçiş reddedilir (BR-09) |

**İlgili kurallar:** BR-02, BR-09, BR-10
**Doğrulama:** Statik inceleme (Sequence: atama adımı), SQL: rol kontrolü ve geçiş denemeleri · Final: birim testi (atama servisi)
**Test durumları:** TC-02-01 … TC-02-03

---

### FR-03 · İnceleme ve fiyat teklifi hazırlama
**Öncelik:** Must · **Jira:** SVATMP-13 · **Use case:** UC-03, UC-04

**Kullanıcı hikâyesi:** Bir teknisyen olarak, bana atanan cihazı inceleyip bulduğum arızaya göre fiyat teklifi hazırlamak istiyorum, böylece müşteri onarım ücretini önceden görüp karar verebilir.

**Gereksinim:** Sistem, talebe atanmış teknisyenin incelemeyi başlatmasına (`IN_INSPECTION`) ve ardından tutar (> 0 TL), açıklama ve tahmini onarım süresi (gün) içeren tek bir fiyat teklifi oluşturmasına izin vermelidir. Teklif `PENDING`, talep `QUOTED` durumuna geçmelidir.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – Başarılı teklif | Talep `ASSIGNED`, teknisyen talebin sahibi | İncelemeyi başlatır, sonra teklif girer (ör. 1.250 TL, 3 gün) | Teklif `PENDING`; talep sırasıyla `IN_INSPECTION` ve `QUOTED` olur; geçmişe iki kayıt düşer |
| S2 – Başka teknisyen (negatif) | Talep başka teknisyene atanmış | İnceleme başlatmaya çalışır | İşlem reddedilir (BR-03) |
| S3 – Geçersiz tutar (sınır) | Talep `IN_INSPECTION` | Tutarı `0` veya `-50` girer | Teklif kaydedilmez (`CHECK amount > 0`) |
| S4 – İkinci teklif (negatif) | Talebin teklifi zaten var | Yeni bir teklif oluşturmaya çalışır | Teklif reddedilir (`UNIQUE request_id`) |

**İlgili kurallar:** BR-03, BR-04, BR-09, BR-10 · NFR-01
**Doğrulama:** Statik inceleme (Sequence: teklif adımı), SQL: kısıt testleri · Final: birim testi
**Test durumları:** TC-03-01 … TC-03-04

---

### FR-04 · Teklifin kabul edilmesi ve onarımın başlaması
**Öncelik:** Must · **Jira:** SVATMP-14 · **Use case:** UC-05

**Kullanıcı hikâyesi:** Bir müşteri olarak, cihazım için hazırlanan teklifi uygun bulursam kabul etmek istiyorum, böylece onarım ancak benim onayımla başlar.

**Gereksinim:** Sistem, müşterinin kendi talebine ait `PENDING` teklifi kabul etmesine izin vermeli; teklifi `ACCEPTED`, talebi `IN_REPAIR` durumuna **aynı işlem (transaction) içinde** geçirmelidir. Kabul edilmiş teklifi olmayan bir talep hiçbir koşulda `IN_REPAIR` durumuna geçememelidir.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – Kabul | Talep `QUOTED`, teklif `PENDING`, müşteri talebin sahibi | Teklifi kabul eder | Teklif `ACCEPTED` ve karar zamanı kayıtlı; talep `IN_REPAIR`; geçmişe `QUOTED → IN_REPAIR` kaydı düşer |
| S2 – Onaysız onarım (negatif, kritik) | Teklif `PENDING` | Talebin durumu doğrudan `IN_REPAIR` yapılmaya çalışılır | İşlem reddedilir, durum `QUOTED` kalır (BR-05) |
| S3 – Başkasının teklifi (negatif) | Teklif başka müşteriye ait | Teklifi kabul etmeye çalışır | İşlem reddedilir (BR-06) |
| S4 – Kararı değiştirme (negatif) | Teklif `REJECTED` | Teklifi kabul etmeye çalışır | İşlem reddedilir; karar geri alınamaz |

**İlgili kurallar:** BR-05, BR-06, BR-09, BR-10 · NFR-01, NFR-03
**Doğrulama:** Statik inceleme (Sequence: `alt [karar = KABUL]` dalı, mesaj 37–43), SQL: trigger testi · Final: entegrasyon testi
**Test durumları:** TC-04-01 … TC-04-04

---

### FR-05 · Teklifin reddedilmesi ve talebin kapanması
**Öncelik:** Must · **Jira:** SVATMP-15 · **Use case:** UC-05

**Kullanıcı hikâyesi:** Bir müşteri olarak, teklifi uygun bulmazsam reddetmek istiyorum, böylece onarım yapılmaz ve benden ücret alınmaz.

**Gereksinim:** Sistem, müşterinin kendi talebine ait `PENDING` teklifi reddetmesine izin vermeli; teklifi `REJECTED`, talebi `CLOSED_REJECTED` durumuna aynı işlem içinde geçirmelidir. Kapanan talep için onarım başlatılamamalı ve talep yeniden açılamamalıdır.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – Ret | Talep `QUOTED`, teklif `PENDING` | Müşteri teklifi reddeder | Teklif `REJECTED`, talep `CLOSED_REJECTED`; geçmişe `QUOTED → CLOSED_REJECTED` kaydı düşer |
| S2 – Retten sonra onarım (negatif) | Talep `CLOSED_REJECTED` | Durum `IN_REPAIR` yapılmaya çalışılır | İşlem reddedilir (BR-05, BR-07) |
| S3 – Kapalı talebi açma (negatif) | Talep `CLOSED_REJECTED` | Durum `OPENED` yapılmaya çalışılır | İşlem reddedilir (BR-07) |

**İlgili kurallar:** BR-06, BR-07, BR-09, BR-10
**Doğrulama:** Statik inceleme (Sequence: `alt [karar = RET]` dalı, mesaj 44–50), SQL: geçiş testleri · Final: entegrasyon testi
**Test durumları:** TC-05-01 … TC-05-03

---

### FR-06 · Onarımın tamamlanması ve cihazın teslimi
**Öncelik:** Must · **Jira:** SVATMP-16 · **Use case:** UC-06, UC-07

**Kullanıcı hikâyesi:** Bir teknisyen olarak onarımı bitirdiğimde bunu sisteme işlemek; bir servis görevlisi olarak da cihazı müşteriye teslim ettiğimde teslimi kaydetmek istiyorum, böylece cihazın nerede olduğu her an bilinir.

**Gereksinim:** Sistem, atanan teknisyenin `IN_REPAIR` durumundaki talebi `REPAIRED` yapmasına; servis görevlisinin de `REPAIRED` durumundaki talebi teslim tarihiyle birlikte `DELIVERED` yapmasına izin vermelidir.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – Onarım tamam | Talep `IN_REPAIR` | Teknisyen onarımı tamamlar | Talep `REPAIRED` |
| S2 – Teslim | Talep `REPAIRED` | Görevli teslimi kaydeder | Talep `DELIVERED`, teslim tarihi dolu |
| S3 – Erken teslim (negatif) | Talep `IN_REPAIR` | Doğrudan `DELIVERED` yapılmaya çalışılır | İşlem reddedilir (BR-08, BR-09) |
| S4 – Teslim tarihi yok (negatif) | Talep `REPAIRED` | Teslim tarihi girilmeden teslim edilmeye çalışılır | İşlem reddedilir (BR-08) |

**İlgili kurallar:** BR-03, BR-08, BR-09, BR-10
**Doğrulama:** Statik inceleme (UC-06, UC-07), SQL: `CHECK` ve geçiş testleri · Final: sistem testi
**Test durumları:** TC-06-01 … TC-06-04

---

### FR-07 · Durum geçmişinin kaydedilmesi ve görüntülenmesi *(2 kişilik ekip zorunlu kapsamı)*
**Öncelik:** Must · **Jira:** SVATMP-17 · **Use case:** UC-08, UC-11

**Kullanıcı hikâyesi:** Bir servis görevlisi (veya talep sahibi müşteri) olarak, bir talebin hangi aşamalardan, kim tarafından ve ne zaman geçtiğini kronolojik olarak görmek istiyorum, böylece gecikme ve anlaşmazlıklarda kanıta dayalı bilgi verebilirim.

**Gereksinim:** Sistem, bir talebin her durum değişikliğinde talep kimliğini, önceki durumu, yeni durumu, değişikliği yapan kullanıcıyı ve zamanı `status_history` tablosuna kaydetmeli; bir talebin geçmişini zamana göre eskiden yeniye sıralı listeleyebilmelidir.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – Kayıt oluşumu | Talep `OPENED` | Talep atanır | Geçmişte `OPENED → ASSIGNED`, yapan kişi ve zaman bilgisiyle tek yeni kayıt bulunur |
| S2 – İlk kayıt (sınır) | – | Yeni talep açılır | İlk geçmiş kaydında önceki durum `NULL`, yeni durum `OPENED` |
| S3 – Kronolojik liste | Talep 5 kez durum değiştirmiş | Talebin geçmişi sorgulanır | 6 kayıt (açılış dahil) `changed_at` artan sırada listelenir |
| S4 – Geçmişi değiştirme (negatif) | Geçmiş kaydı var | Kayıt güncellenmeye veya silinmeye çalışılır | İşlem reddedilir (BR-10) |

**İlgili kurallar:** BR-10 · NFR-03
**Doğrulama:** Statik inceleme (ERD: `status_history`), SQL: Sorgu 3 çıktısı · Final: entegrasyon testi
**Test durumları:** TC-07-01 … TC-07-04

---

### FR-08 · İş takibi listeleri (açık talepler ve karar bekleyen teklifler)
**Öncelik:** Must · **Jira:** SVATMP-18 · **Use case:** UC-09, UC-10

**Kullanıcı hikâyesi:** Bir servis görevlisi olarak, seçtiğim teknisyenin üzerindeki açık işleri ve müşteri kararı bekleyen teklifleri görmek istiyorum, böylece iş yükünü dengeleyip bekleyen müşterileri arayabilirim.

**Gereksinim:** Sistem iki liste sunmalıdır:
(a) Seçilen teknisyene atanmış **açık** talepler (BR-11) – talep no, müşteri, cihaz, durum, açılış tarihi; açılış tarihine göre eskiden yeniye.
(b) Müşteri kararı bekleyen (`PENDING`) teklifler – talep no, müşteri, teknisyen, tutar, teklif tarihi; en eski teklif önce.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – Açık talepler | Teknisyenin her durumdan talebi var | (a) listesi alınır | Yalnızca o teknisyenin `DELIVERED` / `CLOSED_REJECTED` olmayan talepleri gelir |
| S2 – Teknisyenin işi yok (sınır) | Teknisyenin açık talebi yok | (a) listesi alınır | Boş sonuç döner, hata oluşmaz |
| S3 – Bekleyen teklifler | Hem `PENDING` hem karar verilmiş teklifler var | (b) listesi alınır | Yalnızca `PENDING` teklifler gelir |

**İlgili kurallar:** BR-11 · NFR-02
**Doğrulama:** SQL: Sorgu 1 ve Sorgu 2 çıktıları (`queries.sql`) · Final: sistem testi
**Test durumları:** TC-08-01 … TC-08-03

---

### FR-09 · Teknisyenin yeniden atanması
**Öncelik:** Should · **Jira:** SVATMP-127 · **Use case:** UC-13

**Kullanıcı hikâyesi:** Bir servis görevlisi olarak, teklif verilmeden önce bir talebi gerekçesiyle başka bir teknisyene devredebilmek istiyorum, böylece izin veya yoğunluk durumunda işler beklemez.

**Gereksinim:** Sistem, `ASSIGNED` veya `IN_INSPECTION` durumundaki talebin teknisyenini servis görevlisinin değiştirmesine izin vermeli; talebin durumunu değiştirmemeli ve her yeniden atamayı önceki ve yeni teknisyen, yapan kişi, zaman ve zorunlu gerekçeyle değiştirilemez biçimde kaydetmelidir.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – Geçerli yeniden atama (pozitif) | Talep `ASSIGNED` | Görevli talebi gerekçeyle başka teknisyene atar | Teknisyen değişir, durum aynı kalır, atama kaydı oluşur, yeni teknisyene bildirim gider |
| S2 – Kayıtsız değişiklik (negatif) | Talep `ASSIGNED` | Teknisyen değiştirilir ama atama kaydı yazılmaz | İşlem COMMIT edilemez (BR-12) |
| S3 – Teklif sonrası (negatif) | Talep `QUOTED` | Teknisyen değiştirilmeye çalışılır | İşlem reddedilir (BR-12) |
| S4 – Yetkisiz veya gerekçesiz (negatif) | Talep `ASSIGNED` | Kaydı teknisyen girer veya gerekçe boş bırakılır | İşlem reddedilir |

**İlgili kurallar:** BR-02, BR-12 · NFR-01, NFR-03
**Doğrulama:** Statik inceleme (UC-13, ERD: `assignment_history`), SQL: Sorgu 4, negatif testler · Final: entegrasyon testi
**Test durumları:** TC-09-01 … TC-09-06

---

### FR-10 · Fiyat teklifinin revize edilmesi
**Öncelik:** Should · **Jira:** SVATMP-128 · **Use case:** UC-14

**Kullanıcı hikâyesi:** Bir teknisyen olarak, müşteri karar vermeden önce teklifimi düzeltebilmek istiyorum, böylece yanlış veya pahalı bir teklif yüzünden talep kapanmaz.

**Gereksinim:** Sistem, talep `QUOTED` ve teklif `PENDING` iken talebe atanmış teknisyenin teklifin yeni sürümünü vermesine izin vermelidir. Eski sürüm `SUPERSEDED`, yeni sürüm `PENDING` olmalı; talep `QUOTED` kalmalı ve müşteriye revize teklif bildirimi gitmelidir. Bir talep için en fazla 3 sürüm verilebilir.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – Geçerli revizyon (pozitif) | Talep `QUOTED`, sürüm 1 `PENDING` | Teknisyen sürüm 2'yi verir | Sürüm 1 `SUPERSEDED`, sürüm 2 `PENDING`; müşteri yalnızca sürüm 2'ye karar verebilir |
| S2 – Yeni sürümsüz kapatma (negatif) | Aynı | Sürüm 1 `SUPERSEDED` yapılır, yeni sürüm verilmez | İşlem COMMIT edilemez (BR-14) |
| S3 – Yetkisiz revizyon (negatif) | Aynı | Talebe atanmamış teknisyen yeni sürüm verir | İşlem reddedilir (BR-03) |
| S4 – Yerinde değişiklik (negatif) | Teklif `PENDING` | Tutar doğrudan güncellenir | İşlem reddedilir (BR-14) |
| S5 – Sürüm sınırı (sınır) | Sürüm 3 `PENDING` | Yeniden revize edilmeye çalışılır | İşlem reddedilir (BR-04, BR-14) |

**İlgili kurallar:** BR-03, BR-04, BR-06, BR-14 · NFR-01
**Doğrulama:** Statik inceleme (UC-14, ERD: `quote.version`), SQL: Sorgu 5, negatif testler · Final: entegrasyon testi
**Test durumları:** TC-10-01 … TC-10-05

---

### FR-11 · Bildirimler
**Öncelik:** Should · **Jira:** SVATMP-129 · **Use case:** UC-15

**Kullanıcı hikâyesi:** Bir müşteri olarak, talebimin durumu değiştiğinde veya teklif geldiğinde bildirim almak istiyorum, böylece servisi aramadan süreci takip edebilirim.

**Gereksinim:** Sistem şu olaylarda ilgili kullanıcı için bir bildirim kaydı oluşturmalıdır: her durum değişikliği (talep sahibine; `QUOTED` olduğunda "teklif hazır"), ilk atama (teknisyene), yeniden atama (yeni teknisyene), revize teklif ve alınan ödeme (müşteriye). Kullanıcı okunmamış bildirimlerini listeleyebilmeli ve okundu olarak işaretleyebilmeli; bildirimin içeriği değiştirilememelidir.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – Atama bildirimi (pozitif) | Talep `OPENED` | Talep teknisyene atanır | Müşteriye `STATUS_CHANGED`, teknisyene `ASSIGNED` bildirimi oluşur |
| S2 – Okundu işaretleme (pozitif) | Okunmamış bildirim var | Kullanıcı bildirimi okur | `read_at` dolar |
| S3 – İçerik değiştirme (negatif) | Bildirim var | Mesaj metni güncellenmeye çalışılır | İşlem reddedilir |

**İlgili kurallar:** BR-10 · FR-07, FR-09, FR-10, FR-12
**Doğrulama:** SQL: Sorgu 6, negatif testler · Final: e-posta / SMS gönderiminin entegrasyon testi
**Test durumları:** TC-11-01 … TC-11-03

---

### FR-12 · Ödemenin kaydedilmesi
**Öncelik:** Must · **Jira:** SVATMP-130 · **Use case:** UC-16

**Kullanıcı hikâyesi:** Bir servis görevlisi olarak, cihazı teslim etmeden önce ödemeyi kaydetmek istiyorum, böylece ödemesi alınmamış cihaz teslim edilmez ve tahsilat izlenebilir.

**Gereksinim:** Sistem, servis görevlisinin `REPAIRED` durumundaki talep için kabul edilen teklif tutarında ve `CASH`, `CARD` veya `TRANSFER` yöntemiyle ödeme kaydetmesine izin vermelidir. Talep başına tek ödeme olmalı; ödeme kaydı değiştirilememeli ve silinememeli; ödemesi alınmamış talep `DELIVERED` yapılamamalıdır.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – Ödeme ve teslim (pozitif) | Talep `REPAIRED` | Görevli ödemeyi kaydeder, sonra teslim eder | Ödeme kaydı oluşur, talep `DELIVERED`, müşteriye bildirim gider |
| S2 – Ödemesiz teslim (negatif) | Talep `REPAIRED`, ödeme yok | Teslim edilmeye çalışılır | İşlem reddedilir (BR-13) |
| S3 – Yanlış tutar veya erken ödeme (negatif) | Talep `REPAIRED` / `IN_REPAIR` | Farklı tutarda ya da onarım bitmeden ödeme girilir | İşlem reddedilir (BR-13) |
| S4 – Yetkisiz kayıt veya tanımsız yöntem (negatif) | Talep `REPAIRED` | Ödemeyi müşteri girer veya yöntem tanımsızdır | İşlem reddedilir |
| S5 – Ödeme silme (negatif) | Ödeme var | Kayıt silinmeye çalışılır | İşlem reddedilir |

**İlgili kurallar:** BR-08, BR-13 · NFR-01, NFR-03
**Doğrulama:** Statik inceleme (UC-16, ERD: `payment`), SQL: Sorgu 7, negatif testler · Final: entegrasyon testi
**Test durumları:** TC-12-01 … TC-12-07

---

### FR-13 · Yönetici raporları
**Öncelik:** Could · **Jira:** SVATMP-131 · **Use case:** UC-17

**Kullanıcı hikâyesi:** Bir servis yöneticisi olarak, teknisyen iş yükünü, onarım sürelerini, teklif kabul oranını ve tahsilatı görmek istiyorum, böylece kapasite ve fiyatlandırma kararları verebilirim.

**Gereksinim:** Sistem, `MANAGER` rolündeki kullanıcıya dört rapor sunmalıdır: (a) teknisyen başına açık talep sayısı ve duruma göre dağılım; (b) teknisyen başına açılıştan teslime ve onarım başlangıcından bitişine ortalama süre (saat); (c) teklif sayıları (bekleyen, kabul, ret, revize) ve kabul oranı; (d) aya ve ödeme yöntemine göre tahsilat. Açık talep tanımı BR-11 ile aynı olmalıdır.

**Kabul kriterleri:**

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 – İş yükü (pozitif) | Seed verisi yüklü | Rapor (a) alınır | Teknisyen 3 için 3 açık talep; Sorgu 1 ile aynı sonuç |
| S2 – Diğer raporlar (pozitif) | Aynı | Rapor (b), (c), (d) alınır | Değerler seed verisiyle tutarlıdır |
| S3 – Yöneticiye iş atama (negatif) | Talep `OPENED` | Talep `MANAGER` rolündeki kullanıcıya atanmaya çalışılır | İşlem reddedilir (BR-02) |

**İlgili kurallar:** BR-02, BR-11 · NFR-02
**Doğrulama:** SQL: Sorgu 8–11 (`v_technician_workload`, `v_repair_duration`, `v_quote_statistics`, `v_payment_summary`) · Final: sistem testi
**Test durumları:** TC-13-01 … TC-13-02

---

### FR-14 · Onarım gecikmesi uyarısı
**Öncelik:** Should · **Jira:** SVATMP-143 · **Use case:** UC-18

**Kullanıcı hikâyesi:** Bir servis görevlisi olarak, tahmini süresi aşılan onarımları görmek istiyorum, böylece teknisyeni ve müşteriyi zamanında bilgilendirebilirim.

**Gereksinim:** Sistem, `IN_REPAIR` durumundaki bir talepte onarım başlangıcından itibaren kabul edilen teklifteki tahmini gün sayısı (`quote.estimated_days`) aşıldığında uyarı göstermelidir.

**Kabul kriterleri:**

| Kriter | Koşul | Beklenen sonuç |
|--------|-------|----------------|
| K1 | Şimdi > onarım başlangıcı + tahmini gün | Uyarı görünür: talep, müşteri, teknisyen, son tarih ve gecikme |
| K2 – Sınır | Şimdi ≤ onarım başlangıcı + tahmini gün | Uyarı görünmez (tam son tarihte gecikme yoktur) |
| K3 | Onarım tamamlanır (`REPAIRED`) | Uyarı kalkar |

**İlgili kurallar:** BR-15, BR-16 · NFR-02
**Doğrulama:** Statik inceleme (`final/statik_inceleme.md`) · otomatik ve elle test
**Test durumları:** TC-F01, TC-F02, TC-F04, TC-F07, TC-F08, TC-F09

---

### FR-15 · Karar bekleyen teklif uyarısı
**Öncelik:** Should · **Jira:** SVATMP-144 · **Use case:** UC-18

**Kullanıcı hikâyesi:** Bir servis görevlisi olarak, uzun süredir karar bekleyen teklifleri görmek istiyorum, böylece müşteriyi arayıp sürecin ilerlemesini sağlayabilirim.

**Gereksinim:** Sistem, müşteri kararı bekleyen (`PENDING`) bir teklif verilişinden itibaren 3 günü aştığında uyarı göstermelidir.

**Kabul kriterleri:**

| Kriter | Koşul | Beklenen sonuç |
|--------|-------|----------------|
| K1 – Sınır | Şimdi > teklif zamanı + 3 gün | Uyarı görünür; tam 3 günde görünmez |
| K2 | Müşteri kabul veya ret kararı verir | Uyarı kalkar |
| K3 | Teklif revize edilir (FR-10) | Süre yeni sürümün verilişinden yeniden başlar |

**İlgili kurallar:** BR-15, BR-16 · NFR-02
**Doğrulama:** Statik inceleme (`final/statik_inceleme.md`) · otomatik ve elle test
**Test durumları:** TC-F03, TC-F05, TC-F06, TC-F08, TC-F09

---

## 5. İşlevsel olmayan gereksinimler (NFR) – ölçülebilir

### NFR-01 · Veri bütünlüğü *(ISO/IEC 25010: Güvenilirlik – Bütünlük)*
**Öncelik:** Must · **Jira:** SVATMP-19

**Gereksinim:** Veritabanı, iş kurallarını ihlal eden kayıtları uygulama katmanına güvenmeden kendisi reddetmelidir.

**Ölçüt:** Hazırlanan **12 geçersiz veri denemesinin %100'ü** veritabanı tarafından reddedilmelidir. Bu denemeler şunları kapsar: tanımsız durum değeri, var olmayan müşteri / teknisyen / talep kimliği, 0 veya negatif teklif tutarı, aynı talebe ikinci teklif, kabul edilmiş teklif olmadan `IN_REPAIR` geçişi, tanımsız durum geçişi.

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 | `schema.sql` ve `seed.sql` yüklü | Geçersiz `INSERT` / `UPDATE` denemeleri çalıştırılır | Her deneme hata verir, tabloda değişiklik olmaz |
| S2 | Aynı ortam | Geçerli veriyle aynı işlemler denenir | Başarılı olur (kısıtlar gereksiz yere engellemez) |

**İlgili:** FR-01…FR-06, BR-04, BR-05, BR-09. FR-09…FR-13'ün kuralları (BR-12…BR-14) aynı betikte TC-09…TC-13 testleriyle ayrıca doğrulanır. İş kuralı testleri TC-BR-01…07, S2 senaryosu (geçerli işlemlerin kabulü) TC-N1-S2-01…05 ile doğrulanır.
**Doğrulama:** SQL negatif test betiği + ERD statik incelemesi

### NFR-02 · Sorgu performansı *(ISO/IEC 25010: Performans verimliliği – Zaman davranışı)*
**Öncelik:** Should · **Jira:** SVATMP-20

**Gereksinim:** İş takibi sorguları, servis büyüdüğünde de hızlı yanıt vermelidir.

**Ölçüt:** 10.000 servis talebi ve 50 teknisyen içeren veritabanında FR-08 (a) ve (b) sorgularının her biri **1 saniyenin altında** tamamlanmalıdır. `service_request(technician_id, status)` ve `quote(status)` sütunları üzerinde indeks bulunmalı ve sorgu planı (`EXPLAIN`) bu indeksleri kullanmalıdır.

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 | 10.000 talep üretildi | Sorgu 1 ve 2, 5'er kez çalıştırılır | Her çalışma < 1 sn |
| S2 | Aynı ortam | `EXPLAIN` çalıştırılır | Plan tam tablo taraması değil, indeks kullanımı gösterir |

**İlgili:** FR-08
**Doğrulama:** Vize: indekslerin `schema.sql` içinde statik kontrolü ve `tests/performance_test.sql` ile 10.000 talepte ölçüm (`EXPLAIN ANALYZE` + 5'er çalıştırma) · Final: 10.000 talepte FR-08 ve gecikme uyarısı sorguları (TC-F09; en yavaş çalışma 21,6 ms)

### NFR-03 · Denetlenebilirlik ve izlenebilirlik *(ISO/IEC 25010: Güvenlik – Hesap verebilirlik)*
**Öncelik:** Must · **Jira:** SVATMP-21

**Gereksinim:** Talep durumlarındaki her değişiklik, kimin ve ne zaman yaptığıyla birlikte eksiksiz ve değiştirilemez biçimde kaydedilmelidir.

**Ölçüt:**
- Durum değişikliklerinin **%100'ü** `status_history` tablosuna yansımalıdır. Kontrol: her talep için `geçmiş kayıt sayısı = yapılan geçiş sayısı + 1` (açılış kaydı).
- `status_history` üzerinde yapılan `UPDATE` / `DELETE` denemelerinin **%100'ü** reddedilmelidir.
- Her kayıtta `changed_by` ve `changed_at` alanları **boş olamaz** (`NOT NULL`).
- Yeniden atama (`assignment_history`) ve ödeme (`payment`) kayıtları da değiştirilemez ve silinemez; teklif sürümleri silinmez.

| Senaryo | Ön koşul | Eylem | Beklenen sonuç |
|---------|----------|-------|----------------|
| S1 | Seed verisi yüklü | Talep başına geçiş sayısı ile geçmiş kayıt sayısı karşılaştırılır | Tüm talepler için eşitlik sağlanır |
| S2 | Geçmiş kaydı var | Kayıt silinmeye çalışılır | Hata verir, kayıt korunur |

**İlgili:** FR-07, BR-10
**Doğrulama:** SQL kontrol sorgusu + ERD statik incelemesi

### NFR-04 · Masaüstünde çalışma *(ISO/IEC 25010: Taşınabilirlik – Kurulabilirlik)*
**Öncelik:** Should · **Jira:** SVATMP-153

**Gereksinim:** Uygulama Windows'ta kendi penceresinde açılmalı; sunucuyu kendisi başlatıp kapatmalı ve web sürümüyle aynı kuralları uygulamalıdır.

**Ölçüt:** Pencere kapanınca sunucu süreci kalmamalı ve veri korunmalıdır. Veritabanına ulaşılamazsa pencere çökmeden Türkçe bir hata iletisi ve "Yeniden dene" göstermelidir. Pencere dış sitelere gidememelidir.

**Doğrulama:** `masaustu/test/uctan_uca.js` (TC-D01…TC-D06)

---

## 6. Kapsam

**Kapsam içinde (vize):**
- Bu belgedeki FR-01…FR-13 ve NFR-01…NFR-03 (FR-09…FR-13 veritabanı düzeyinde: tablo, kural, sorgu ve test)
- Jira proje planı (Epic → Story → Task / Alt görev, gereksinim bağlantılarıyla)
- UML Use Case ve Sequence diyagramları
- ERD ve ilişkisel veritabanı: `schema.sql`, `seed.sql`, `queries.sql` ve sorgu çıktıları
- Durum geçmişi (2 kişilik ekip zorunlu kapsamı)
- Gereksinim, UML ve ERD'nin statik incelemesi

**Kapsam içinde (final):**
- FR-01…FR-13'ün web uygulaması, e-posta ve şifreyle giriş, rol bazlı yetki (`uygulama/`)
- Yeni modül: gecikme uyarısı (FR-14, FR-15)
- Masaüstü uygulaması (NFR-04, `masaustu/`)
- Statik inceleme, dinamik testler ve regresyon (`final/`)

**Kapsam dışında:**
- Mobil uygulama
- Yeni kullanıcı kaydı ve şifre sıfırlama (kullanıcılar seed verisiyle hazır)
- Online ödeme (sanal POS), fatura kesme ve muhasebe (ödeme kaydı FR-12 ile kapsam içinde)
- Yedek parça stok yönetimi
- SMS / e-posta gönderimi (bildirim kayıtları FR-11 ile kapsam içinde; uygulama içinde gösterilir)
- Garanti takibi ve birden çok şube yönetimi

## 7. Varsayımlar

| ID | Varsayım | Gerekçe / etkisi |
|----|----------|------------------|
| V-01 | Bir talep tek bir cihaz içindir; bir müşterinin birden çok talebi olabilir. | Senaryo cihaz bazlı; ERD'de `app_user (müşteri) 1—N device 1—N service_request`: talebin müşterisi cihaz üzerinden bulunur |
| V-02 | Bir talep aynı anda tek teknisyene atanır; teklif verilene kadar gerekçeyle başka teknisyene devredilebilir (FR-09). | Teklif teknisyene aittir; teklif sonrası devir, teklifin sahipliğini belirsizleştirir |
| V-03 | Bir talebin aynı anda tek geçerli teklifi olur; müşteri karar verene kadar teklif en fazla 3 sürüme revize edilebilir (FR-10); reddedilirse talep kapanır. | Senaryo: "reddederse talep kapanır"; revizyon reddi önler |
| V-04 | Teklif tutarı Türk lirasıdır ve KDV dahildir. | Para birimi belirtilmemiş |
| V-05 | Teklifin geçerlilik süresi yoktur; karar verilene kadar `PENDING` kalır. | Süre aşımı kuralı senaryoda yok. FR-15 yalnızca uyarır; teklifi geçersiz kılmaz |
| V-06 | Tüm kullanıcılar tek `app_user` tablosunda rolle ayrılır. | Durum geçmişinde "değiştiren kişi" için tek FK yeterli olur |
| V-07 | Reddedilen talepte cihaz müşteriye iade edilir; iade ayrı bir durum olarak izlenmez. | Senaryo yalnızca "talep kapanır" diyor |
| V-08 | Müşteri kararı (kabul / ret) sistem üzerinden müşteri hesabıyla verilir. | Durum geçmişinde değiştiren kişi müşteri olur |
| V-09 | Teslim alan kişinin kimlik doğrulaması kapsam dışıdır; yalnızca teslim tarihi kaydedilir. | Vize kapsamı sınırlı |
| V-10 | Ödeme tek seferde ve kabul edilen teklif tutarının tamamı olarak alınır; kısmi ödeme ve iade yoktur. | Ödeme kuralını test edilebilir tutar |
| V-11 | Bildirimler veritabanında kayıt olarak üretilir; e-posta / SMS gönderimi uygulama katmanının işidir. | Final uygulaması bildirimleri ekranda gösterir; e-posta / SMS göndermez |

## 8. Belirsizlikler ve verilen kararlar

| # | Soru | Karar | Bağlı kayıt |
|---|------|-------|-------------|
| Q-01 | Müşteri teklifi kabul ettikten sonra vazgeçebilir mi? | Hayır; karar geri alınamaz. | BR-06 |
| Q-02 | Teknisyen inceleme sırasında onarılamaz derse ne olur? | Vize kapsamında yok; teklif verilir ve müşteri reddederse talep kapanır. Finalde de aynı bırakıldı. | V-03 |
| Q-03 | Reddedilen talep yeniden açılabilir mi? | Hayır; müşteri yeni talep açar. | BR-07 |
| Q-04 | "Açık talep" hangi durumları kapsar? | `DELIVERED` ve `CLOSED_REJECTED` dışındaki tüm durumlar. | BR-11 |
| Q-05 | Teklif kabul edildiği anda mı onarım başlar? | Evet; kabulle talep aynı işlemde `IN_REPAIR` olur. | FR-04 |
| Q-06 | Teklif verildikten sonra teknisyen değişebilir mi? | Hayır; yeniden atama yalnızca `ASSIGNED` ve `IN_INSPECTION` durumlarında yapılır. | BR-12 |
| Q-07 | Teklif kaç kez revize edilebilir? | En fazla 3 sürüm; müşteri karar verdikten sonra revizyon yapılamaz. | BR-14 |

---

## 9. İzlenebilirlik matrisi

| Gereksinim | İş kuralı | Jira | Use Case | Sequence | Veritabanı (tablo / kısıt) | SQL | Test durumları |
|-----------|-----------|------|----------|----------|---------------------------|-----|----------------|
| FR-01 | BR-01, BR-10 | SVATMP-11 | UC-01 Talep aç, UC-12 Cihazı kaydet («extend») | Mesaj 01–05 (`opt`: 02 `INSERT device`) | `service_request`, `device` (FK `device.customer_id`) | seed | TC-01-01…04 |
| FR-02 | BR-02, BR-09 | SVATMP-12 | UC-02 Teknisyen ata | Mesaj 06–11 | FK `technician_id`, rol trigger | seed | TC-02-01…03 |
| FR-03 | BR-03, BR-04 | SVATMP-13 | UC-03 İncele, UC-04 Teklif hazırla | Mesaj 16–26 | `quote`, `CHECK amount>0`, `uq_quote_active` | seed | TC-03-01…04 |
| FR-04 | BR-05, BR-06 | SVATMP-14 | UC-05 Teklife karar ver | Mesaj 31–36, `alt [karar = KABUL]` 37–43 | trigger `IN_REPAIR` | – | TC-04-01…04 |
| FR-05 | BR-06, BR-07 | SVATMP-15 | UC-05 Teklife karar ver | `alt [karar = RET]` 44–50 | geçiş trigger | – | TC-05-01…03 |
| FR-06 | BR-08 | SVATMP-16 | UC-06 Onarımı tamamla, UC-07 Teslim et | – | `delivered_at`, `CHECK` | – | TC-06-01…04 |
| FR-07 | BR-10 | SVATMP-17 | UC-08 Durum geçmişini görüntüle, UC-11 Durum değişikliğini kaydet | Mesaj 04, 10, 19, 25, 40, 47 | `status_history` | Sorgu 3 | TC-07-01…04 |
| FR-08 | BR-11 | SVATMP-18 | UC-09, UC-10 Listeler | – | indeksler | Sorgu 1, Sorgu 2 | TC-08-01…03 |
| FR-09 | BR-02, BR-12 | SVATMP-127 | UC-13 Yeniden ata | Mesaj 12–15 (`opt`) | `assignment_history`, ertelenmiş trigger, TRUNCATE koruması | Sorgu 4 | TC-09-01…06 |
| FR-10 | BR-03, BR-04, BR-14 | SVATMP-128 | UC-14 Teklifi revize et | Mesaj 27–30 (`opt`) | `quote.version`, `uq_quote_active`, ertelenmiş trigger | Sorgu 5 | TC-10-01…05 |
| FR-11 | BR-10 | SVATMP-129 | UC-15 Bildirimleri görüntüle | Notlar: mesaj 10, 14, 29 sonrası | `notification`, bildirim trigger'ları | Sorgu 6 | TC-11-01…03 |
| FR-12 | BR-08, BR-13 | SVATMP-130 | UC-16 Ödemeyi kaydet | – | `payment`, T7 koşulu, TRUNCATE koruması | Sorgu 7 | TC-12-01…07 |
| FR-13 | BR-02, BR-11 | SVATMP-131 | UC-17 Raporları görüntüle | – | 4 görünüm (`v_…`) | Sorgu 8–11 | TC-13-01…02 |
| FR-14 | BR-15, BR-16 | SVATMP-143 | UC-18 Gecikme uyarılarını görüntüle | – | `fn_gecikmeler()`: `status_history`, `quote.estimated_days` | `uygulama/sql/02_gecikme.sql` | TC-F01, F02, F04, F07…F09 |
| FR-15 | BR-15, BR-16 | SVATMP-144 | UC-18 Gecikme uyarılarını görüntüle | – | `fn_gecikmeler()`, `fn_karar_suresi()`: `quote.created_at` | `uygulama/sql/02_gecikme.sql` | TC-F03, F05, F06, F08…F10 |
| NFR-01 | BR-02, BR-03, BR-04, BR-05, BR-06, BR-08, BR-09 | SVATMP-19 | – | – | Tüm CHECK / FK / trigger | negatif test betiği | TC-N1-01…12 (geçersiz veri), TC-BR-01…07 (iş kuralları), TC-N1-S2-01…05 (geçerli işlemlerin kabulü), final: TC-E01…E05 (eş zamanlı işlemler) |
| NFR-02 | – | SVATMP-20 | – | – | indeksler | `tests/performance_test.sql` (`EXPLAIN ANALYZE`, süre ölçümü) | TC-N2-01…02 |
| NFR-03 | BR-10 | SVATMP-21 | UC-08, UC-11 | – | `status_history` NOT NULL + trigger'lar | kontrol sorgusu + negatif testler | TC-N3-01…06 |
| NFR-04 | – | SVATMP-153 | – | – | – | – | TC-D01…06 |

## 10. Tasarım belgeleri

| Belge | Dosya | Kaynak |
|-------|-------|--------|
| Use Case diyagramı (UC-01…UC-18) | `uml/use_case.png`, `uml/use_case.svg` | `uml/use_case.py` |
| Sequence diyagramı (talep açılışı → teklif kararı, kabul / ret; v1.1: yeniden atama, teklif revizyonu, bildirimler) | `uml/sequence.png`, `uml/sequence.svg` | `uml/sequence.puml` |
| ERD (crow's foot) | `uml/erd.png`, `uml/erd.svg` | `uml/erd.puml` |

**Kullanım senaryoları:** UC-01 Servis talebi aç · UC-02 Talebi teknisyene ata · UC-03 Cihazı incele · UC-04 Fiyat teklifi hazırla · UC-05 Fiyat teklifine karar ver (kabul / ret) · UC-06 Onarımı tamamla · UC-07 Cihazı teslim et · UC-08 Durum geçmişini görüntüle · UC-09 Teknisyene atanmış açık talepleri listele · UC-10 Karar bekleyen teklifleri listele · UC-11 Durum değişikliğini kaydet («include»: UC-01…UC-07'deki her durum değişikliğinde zorunlu çalışır) · UC-12 Cihazı kaydet («extend» → UC-01; koşul: cihaz sistemde kayıtlı değil) · UC-13 Talebi yeniden ata · UC-14 Teklifi revize et · UC-15 Bildirimleri görüntüle · UC-16 Ödemeyi kaydet · UC-17 Yönetici raporlarını görüntüle · UC-18 Gecikme uyarılarını görüntüle.

## 11. Gereksinim kalite kontrolü (yazar öz kontrolü)

Belge, statik incelemeye gönderilmeden önce aşağıdaki ölçütlere göre kontrol edilmiştir:

| Ölçüt | Kontrol | Durum |
|-------|---------|:----:|
| Benzersiz kimlik | Her gereksinim ve iş kuralının tekil ID'si var | ✔ |
| Tek ihtiyaç (atomik) | Her FR tek bir kullanıcı ihtiyacına karşılık geliyor | ✔ |
| Test edilebilir | Her FR / NFR'nin ölçülebilir beklenen sonucu ve doğrulama yöntemi var | ✔ |
| Belirsiz ifade yok | "hızlı", "kolay", "uygun" gibi ölçütsüz sözcükler kullanılmadı | ✔ |
| Tutarlı | Durum adları belge, UML, ERD ve SQL'de aynı | İncelemede kontrol edilecek |
| İzlenebilir | Her gereksinim Jira, UML, veritabanı ve test durumlarına bağlı | ✔ |
| Senaryoyla uyumlu | "Teklif kabul edilmeden onarım başlayamaz" kuralı BR-05, FR-04 S2 ve NFR-01'de karşılanıyor | ✔ |
