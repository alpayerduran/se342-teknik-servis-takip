# Statik İnceleme Raporu
## Teknik Servis ve Tamir Takip Sistemi – SE 342 Vize Projesi

| | |
|---|---|
| **Ekip** | Alpay Erduran · Bıra Cengiz Derin |
| **Tarih** | 9 Aralık 2026 |
| **İncelenen belgeler** | `gereksinimler.md` v0.1, `uml/use_case.png`, `uml/sequence.puml/.png`, `uml/erd.puml/.png`, `veritabani/schema.sql` |
| **Jira** | SVATMP-9 (epic) · SVATMP-38, 39, 40, 41 |
| **Kaynak** | SE 342-02, slayt 19 "Verification Activities & Testing": doğrulama etkinlikleri, programı çalıştırmadan yapılan *reviews, walkthroughs, inspections* ve bazı *analiz* türleridir ("static testing / static analysis"). |

> Statik test, yazılımı **çalıştırmadan** belgelerin ve kodun incelenmesidir. Bu inceleme sırasında uygulama ve SQL betikleri çalıştırılmamıştır; düzeltmelerden sonraki doğrulama ayrıca belirtilmiştir.
>
> **Not (v1.1):** Bölüm 1–4 v1.1 öncesi belgeler üzerinde yapılmıştır. Sonradan eklenen FR-09…13 (yeniden atama, teklif revizyonu, bildirim, ödeme, yönetici raporları) aynı kontrol listesiyle ayrıca incelenmiş, bulgular **Bölüm 5**'te B-07…B-09 olarak kaydedilmiştir.

---

## 1. Dört statik test yöntemi ve projede kullanımı (SVATMP-38)

| # | Yöntem | Hangi belge | Kim | Nasıl |
|---|--------|-------------|-----|-------|
| 1 | **Gözden geçirme (Review)** | `gereksinimler.md` (SRS) | Yazar dışındaki ekip üyesi | Belge önceden paylaşılır, gözden geçiren kendi hızında okur ve anlaşılmayan veya çelişen ifadeleri yorum olarak yazar; yazar yorumları tek tek kapatır. |
| 2 | **Walkthrough (Adım adım üzerinden geçme)** | `uml/sequence.png` (talep açılışı → teklif kararı) | Yazar sunar, diğer üye dinleyip soru sorar | Yazar diyagramı mesaj 01'den sona kadar bir senaryo örneğiyle (ör. R1 talebi) anlatır; dinleyen her adımda "bu veri nereden geliyor, kim yetkili?" diye sorar ve eksikler not alınır. |
| 3 | **Inspection (Denetim)** | `uml/erd.png` + `veritabani/schema.sql`, gereksinim ve UML belgeleri | Moderatör + yazar + denetçi rolleri, iki kişilik çapraz ekip | Bölüm 2'deki kontrol listesiyle resmî, satır satır inceleme yapılır; her bulgu kimlik, konum, etki ve öneriyle kayda geçer, düzeltme yazarca yapılıp denetçi tarafından kapatılır. |
| 4 | **Statik analiz** | `schema.sql`, `sequence.puml`, `erd.puml` | Araç (PlantUML ayrıştırıcısı, PostgreSQL ayrıştırıcısı) + ekip | Kod ve diyagram kaynakları çalıştırılmadan araçla sözdizimi/tutarlılık bakımından taranır (ör. PlantUML'in `Syntax Error` vermesi, `psql` ile yalnızca şemanın derlenmesi); uyarılar kayda alınır. |

**Uygulanan yöntem:** **Inspection.** En çok hata yakalayan ve kayıt üreten yöntem olduğu için seçildi. Çapraz ekip kuruldu, böylece hiçbir belgeyi kendi yazarı denetlemedi:

| Denetçi | İncelediği belgeler | Yazar | Jira |
|---------|---------------------|-------|------|
| Bıra Cengiz Derin | Gereksinimler (`gereksinimler.md`), Use Case ve Sequence diyagramları | Alpay Erduran | SVATMP-39 |
| Alpay Erduran | ERD ve `schema.sql` (eksik FK, CHECK, trigger, adlandırma) | Bıra Cengiz Derin | SVATMP-40 |

**Süreç:** (1) Planlama: belgeler ve kontrol listesi dağıtıldı → (2) Bireysel hazırlık: her denetçi listeyi tek başına uyguladı → (3) Toplantı: bulgular okunup sınıflandırıldı (tartışma çözümde değil, bulguda) → (4) Yeniden çalışma: yazar düzeltti → (5) Takip: denetçi önce/sonra kanıtına bakıp bulguyu kapattı (SVATMP-41).

---

## 2. Inspection kontrol listesi

| Kod | Kontrol sorusu | Uygulandığı belge |
|-----|----------------|-------------------|
| K-01 | Her gereksinimin benzersiz kimliği var mı ve tek bir ihtiyacı mı anlatıyor? | SRS |
| K-02 | Her gereksinim test edilebilir mi (kabul kriteri, ölçüt)? | SRS |
| K-03 | Belgeler kendi içinde ve birbirleriyle çelişiyor mu (yetki matrisi ↔ FR, SRS ↔ ERD)? | SRS, UML, ERD |
| K-04 | İzlenebilirlik matrisindeki her referans (UC, mesaj no, tablo, test) gerçekten var mı? | SRS §9 |
| K-05 | Sequence diyagramı, FR'nin kabul kriterlerindeki tüm veri yazımlarını gösteriyor mu? | Sequence |
| K-06 | Her iş kuralının "Uygulandığı yer" sütunu şemadaki gerçek bir kısıt/trigger'a karşılık geliyor mu? | SRS §3, `schema.sql` |
| K-07 | ERD'deki her ilişki şemada FK ile, her zorunlu alan `NOT NULL` ile tanımlı mı? | ERD, `schema.sql` |
| K-08 | Alan değer kuralları (`amount > 0`, durum listesi, tarih sırası) `CHECK` ile korunuyor mu? | `schema.sql` |
| K-09 | Durum geçişleri, yetki ve değiştirilemezlik kuralları (BR-05, BR-09, BR-10) veritabanında zorlanıyor mu, atlanabilecek bir yol var mı? | `schema.sql` |
| K-10 | Adlandırma tutarlı mı (tablo/sütun `snake_case`, kısıt öneki `chk_`, indeks `idx_`, trigger `trg_`)? | ERD, `schema.sql` |

**Sonuç özeti:** 10 kontrol × 5 belge uygulandı, **6 bulgu** kaydedildi (4 gereksinim/UML, 2 ERD/SQL). Hepsi düzeltildi ve kapatıldı. K-01, K-02, K-07, K-08, K-10 için bulgu çıkmadı.

| Bulgu | Denetçi | Kontrol | Önem | Durum |
|-------|---------|---------|------|-------|
| B-01 | Bıra | K-05 | Yüksek | Kapatıldı |
| B-02 | Bıra | K-03 | Yüksek | Kapatıldı |
| B-03 | Bıra | K-03, K-04 | Orta | Kapatıldı |
| B-04 | Bıra | K-04 | Düşük | Kapatıldı |
| B-05 | Alpay | K-09 | Yüksek | Kapatıldı |
| B-06 | Alpay | K-06 | Orta | Kapatıldı |

---

## 3. Bulgular ve düzeltmeler (SVATMP-41)

### B-01 · Sequence diyagramı cihaz kaydını göstermiyor

| Alan | İçerik |
|------|--------|
| **Belge ve konum** | `uml/sequence.puml` / `sequence.png`, bölüm 1 "Servis talebinin açılması (FR-01)", mesaj 01–02 |
| **Bulgu** | FR-01'e göre müşteri cihaz türü, marka, model ve seri numarasını girer; ERD'de talep `device_id` ile `device` tablosuna bağlıdır. Diyagramda ise doğrudan `INSERT service_request` yapılıyor, cihaz kaydı hiç yok ve gönderilen `device_id`'nin nereden geldiği belirsiz. |
| **Olası etki** | Geliştirici cihazı oluşturmadan talep yazmaya çalışır; FK hatası verir ya da cihaz bilgisi talebe kopyalanarak ERD bozulur. Aynı cihazın tekrar gelmesi (V-01) modellenmemiş olur. |
| **Önerilen düzeltme** | `opt [cihaz sistemde kayıtlı değil]` parçasıyla `INSERT device (customer_id, tür, marka, model, seri no)` eklensin; talep mesajı `device_id` ile yazılsın. Mesaj numaraları ve SRS'deki tüm mesaj referansları güncellensin. |
| **Uygulanan düzeltme** | Öneri uygulandı. Mesajlar 01–42 oldu; SRS §4 (FR-04, FR-05 doğrulama satırları) ve §9 izlenebilirlik matrisindeki referanslar +1 kaydırıldı. |

**Önce** ([statik_inceleme/B-01_once_sequence.png](statik_inceleme/B-01_once_sequence.png)):

![B-01 önce](statik_inceleme/B-01_once_sequence.png)

**Sonra** ([statik_inceleme/B-01_sonra_sequence.png](statik_inceleme/B-01_sonra_sequence.png)):

![B-01 sonra](statik_inceleme/B-01_sonra_sequence.png)

| Konum | Önce | Sonra |
|-------|------|-------|
| SRS §9, FR-01 | `Mesaj 01–04` | `Mesaj 01–05 (opt: 02 INSERT device)` |
| SRS §9, FR-07 | `Mesaj 03, 09, 14, 20, 31, 38` | `Mesaj 04, 10, 15, 21, 32, 39` |
| SRS §4, FR-04 | `mesaj 28–34` | `mesaj 29–35` |

---

### B-02 · Yetki matrisi FR-07 ile çelişiyor

| Alan | İçerik |
|------|--------|
| **Belge ve konum** | `gereksinimler.md` §2.1 yetki matrisi, "Talep ve durum geçmişini görüntüleme" satırı, Teknisyen sütunu |
| **Bulgu** | Matris teknisyene geçmiş görüntüleme yetkisi veriyor, ancak FR-07 ve UC-08'de bu işlem yalnızca müşteri ve servis görevlisi için tanımlı; Use Case diyagramında teknisyen–UC-08 ilişkisi yok. |
| **Olası etki** | Testçi hangi belgeye göre test yazacağını bilemez; yetki testinde (teknisyenin geçmişi görememesi) beklenen sonuç belirsizleşir, uygulama fazla yetkiyle yazılabilir. |
| **Önerilen düzeltme** | Use Case ve FR-07 esas alınarak matristeki hücre "–" yapılsın. |
| **Uygulanan düzeltme** | Uygulandı. |

| Önce | Sonra |
|------|-------|
| `\| Talep ve durum geçmişini görüntüleme \| ✔ (kendi talepleri) \| ✔ (tümü) \| ✔ (kendisine atananlar) \|` | `\| Talep ve durum geçmişini görüntüleme \| ✔ (kendi talepleri) \| ✔ (tümü) \| – \|` |

---

### B-03 · Müşteri–talep ilişkisi SRS ile ERD arasında farklı

| Alan | İçerik |
|------|--------|
| **Belge ve konum** | `gereksinimler.md` §9 FR-01 satırı (Veritabanı sütunu), §7 V-01, §4 FR-01 senaryo S3 |
| **Bulgu** | SRS talebin müşteriye doğrudan bağlı olduğunu söylüyor (`FK customer_id`, `customer 1—N service_request`). ERD ve şemada ise ilişki `app_user 1—N device 1—N service_request`; `service_request` tablosunda `customer_id` yok. |
| **Olası etki** | Negatif test (S3: kayıtsız müşteri) yanlış tabloya yazılır ve var olmayan bir FK'yı bekler; izlenebilirlik matrisi gerçek şemaya işaret etmez. |
| **Önerilen düzeltme** | SRS, ERD'ye uydurulsun: müşteri cihaz üzerinden bulunur; S3'ün beklenen sonucu `device.customer_id` FK'sına bağlansın. |
| **Uygulanan düzeltme** | Uygulandı (üç konumda). |

| Konum | Önce | Sonra |
|-------|------|-------|
| §9 FR-01 | `service_request`, FK `customer_id` | `service_request`, `device` (FK `device.customer_id`) |
| §7 V-01 | ERD'de `customer 1—N service_request` | ERD'de `app_user (müşteri) 1—N device 1—N service_request`: talebin müşterisi cihaz üzerinden bulunur |
| §4 FR-01 S3 | Talep oluşturmaya çalışır → FK kısıtı nedeniyle talep reddedilir | Cihaz kaydederek talep oluşturmaya çalışır → `device.customer_id` FK kısıtı ve rol kontrolü nedeniyle cihaz, dolayısıyla talep kaydedilmez |

---

### B-04 · NFR doğrulama ve izlenebilirlik satırları güncel değil

| Alan | İçerik |
|------|--------|
| **Belge ve konum** | `gereksinimler.md` §5 NFR-02 "Doğrulama" satırı; §9 NFR-02 ve NFR-03 satırları |
| **Bulgu** | NFR-02 vizede yalnızca "indekslerin statik kontrolü" yapılacağını söylüyor, ancak S1 senaryosu (10.000 talepte 5'er çalıştırma) ölçüm istiyor; ölçümü yapan `tests/performance_test.sql` matriste yok. NFR-03 satırı yalnızca TC-N3-01…02'yi gösteriyor, oysa testler TC-N3-01…06. |
| **Olası etki** | Kabul kriteri karşılanmış olsa bile kanıtı belgede izlenemez; test kapsamı eksik görünür. |
| **Önerilen düzeltme** | Doğrulama satırı ve matris, gerçekte var olan test dosyalarına ve test kimliklerine göre güncellensin. |
| **Uygulanan düzeltme** | Uygulandı. |

| Konum | Önce | Sonra |
|-------|------|-------|
| §5 NFR-02 | Vize: indekslerin `schema.sql` içinde varlığının statik kontrolü | Vize: indekslerin `schema.sql` içinde statik kontrolü ve `tests/performance_test.sql` ile 10.000 talepte ölçüm (`EXPLAIN ANALYZE` + 5'er çalıştırma) |
| §9 NFR-02 | SQL: `EXPLAIN` | SQL: `tests/performance_test.sql` (`EXPLAIN ANALYZE`, süre ölçümü) |
| §9 NFR-03 | kontrol sorgusu · TC-N3-01…02 | kontrol sorgusu + negatif testler · TC-N3-01…06 |

---

### B-05 · Son durum değişikliğinin geçmiş kaydı atlanabiliyor (BR-10)

| Alan | İçerik |
|------|--------|
| **Belge ve konum** | `veritabani/schema.sql`, `status_history` trigger'ları; ERD açıklama notu (BR-10) |
| **Bulgu** | Trigger, yeni bir geçmiş kaydının önceki duruma uyduğunu kontrol ediyordu (bir sonraki değişiklikte eksik kayıt yakalanır). Ancak bir talebin **son** durum değişikliği için hiç `status_history` kaydı yazılmazsa, hiçbir kontrol tetiklenmiyordu. Örneğin talep `DELIVERED` yapılıp geçmişe yazılmadan işlem tamamlanabiliyordu. |
| **Olası etki** | BR-10 ve NFR-03 ("her durum değişikliği kaydedilir") ihlal edilir; teslimin kim tarafından ve ne zaman yapıldığı kanıtlanamaz. Bu, problemin (§1.2) tam olarak çözmeyi hedeflediği durumdur. |
| **Önerilen düzeltme** | `service_request.status` değiştiğinde, transaction sonunda son geçmiş kaydının yeni durumla eşleştiğini kontrol eden **ertelenmiş (DEFERRABLE INITIALLY DEFERRED) constraint trigger** eklensin; ERD notu ve negatif test güncellensin. |
| **Uygulanan düzeltme** | `CREATE CONSTRAINT TRIGGER trg_request_history_complete … DEFERRABLE INITIALLY DEFERRED` eklendi (`fn_request_history_complete`). ERD notuna "kaydı eksik değişiklik COMMIT edilemez (ertelenmiş trigger)" yazıldı. Yeni negatif test **TC-N3-05**: geçmiş kaydı yazılmadan yapılan durum değişikliğinin COMMIT'i reddedilir. |

| Önce | Sonra |
|------|-------|
| `UPDATE service_request SET status='DELIVERED' …; COMMIT;` → **başarılı**, geçmişte kayıt yok | Aynı işlem → `COMMIT` sırasında hata: talebin durum değişikliğine ait `status_history` kaydı yok; işlem geri alınır |

Doğrulama (düzeltmeden sonra, dinamik): `tests/negative_tests.sql` → 30/30 GEÇTİ, TC-N3-05 dahil (`sorgu_ciktilari/negatif_test_ciktilari.txt`).

---

### B-06 · İş kurallarının "Uygulandığı yer" sütunu şemayla eşleşmiyor

| Alan | İçerik |
|------|--------|
| **Belge ve konum** | `gereksinimler.md` §3 İş kuralları tablosu, "Uygulandığı yer" sütunu (BR-01, 02, 03, 06, 07, 08, 09, 10) |
| **Bulgu** | Sütun genel ifadeler içeriyor ("Yetki kuralı + sorgu filtresi", "Geçiş tablosu", "Trigger"). Şemayla karşılaştırıldığında BR-03 bir sorgu filtresiyle değil `trg_history_insert` ile zorlanıyor; BR-07 bir "geçiş tablosu" nesnesiyle değil `trg_request_update` ile zorlanıyor. Hiçbir satır gerçek kısıt veya trigger adını vermiyor. |
| **Olası etki** | Bir kuralın veritabanında gerçekten zorlanıp zorlanmadığı belgeden doğrulanamaz; test yazarı hangi nesneyi test edeceğini bilemez (K-06 kontrolü yapılamaz). |
| **Önerilen düzeltme** | Her satıra şemadaki nesne adı yazılsın (`chk_…`, `trg_…`). |
| **Uygulanan düzeltme** | Uygulandı. Örnekler: |

| BR | Önce | Sonra |
|----|------|-------|
| BR-03 | Yetki kuralı + sorgu filtresi | Trigger `trg_history_insert`: T2, T3, T6 yalnızca talebe atanmış teknisyen tarafından kaydedilebilir |
| BR-07 | Geçiş tablosu | Trigger `trg_request_update`: T5 yalnızca `REJECTED` teklifle; kapanmış talep değiştirilemez |
| BR-08 | Geçiş tablosu + `CHECK` | T7 geçişi (trigger) + `CHECK chk_request_delivered_at` |
| BR-10 | `status_history` + trigger | `status_history` + trigger'lar: `trg_history_insert`, `trg_history_no_update_delete` / `trg_history_no_truncate`, ertelenmiş `trg_request_history_complete` |

---

## 4. Kapanış

- 6 bulgunun 6'sı düzeltildi; SRS sürüm geçmişine "1.0 – Statik inceleme bulgularına göre düzeltildi" satırı eklendi.
- Güncellenen dosyalar: `gereksinimler.md`, `uml/sequence.puml/.png/.svg`, `uml/erd.puml/.png/.svg`, `veritabani/schema.sql`, `veritabani/tests/negative_tests.sql`.
- Statik inceleme sırasında hiçbir şey çalıştırılmadı. Düzeltmelerden sonra `veritabani/calistir.py` ile şema, seed, sorgular ve testler yeniden çalıştırılarak düzeltmelerin bir şeyi bozmadığı ayrıca doğrulandı.

---

## 5. v1.1 ek incelemesi (FR-09…FR-13)

| | |
|---|---|
| **Tarih** | 9 Aralık 2026 |
| **İncelenen belgeler** | `gereksinimler.md` v1.1 (FR-09…13, BR-12…14, §9), `uml/sequence.puml`, `veritabani/schema.sql` (v1.1 tabloları ve trigger'ları), `veritabani/tests/negative_tests.sql` |
| **Yöntem** | Inspection, Bölüm 2'deki K-01…K-10 kontrol listesiyle |
| **Denetçi** | Alpay Erduran (LLM desteğiyle; `llm_kullanim_kaydi.md`, L-15) |

**Sonuç özeti:** 3 bulgu kaydedildi ve kapatıldı. K-01, K-02, K-03, K-06, K-07, K-08, K-10 için bulgu çıkmadı: BR-12…14'ün "Uygulandığı yer" sütunundaki her trigger şemada var; yeni tabloların ilişkileri FK, zorunlu alanları `NOT NULL`, değer kuralları `CHECK` ile korunuyor; yetki matrisi FR-09…13 ile uyumlu.

| Bulgu | Kontrol | Önem | Durum |
|-------|---------|------|-------|
| B-07 | K-09 | Yüksek | Kapatıldı |
| B-08 | K-05 | Orta | Kapatıldı |
| B-09 | K-04 | Düşük | Kapatıldı |

### B-07 · Atama geçmişi ve ödeme kayıtları TRUNCATE ile silinebiliyor (BR-12, BR-13)

| Alan | İçerik |
|------|--------|
| **Belge ve konum** | `veritabani/schema.sql`, 3.12 "Atama geçmişi ve ödeme kayıtları değiştirilemez ve silinemez" |
| **Bulgu** | `assignment_history` ve `payment` yalnızca satır düzeyindeki `BEFORE UPDATE OR DELETE … FOR EACH ROW` trigger'larıyla korunuyordu. Satır trigger'ları `TRUNCATE` komutunda çalışmaz. `status_history` için bu yol `trg_history_no_truncate` ile kapatılmıştı, v1.1 tablolarında ise açık kalmıştı. |
| **Olası etki** | `TRUNCATE payment` ile tüm ödeme kayıtları tek komutla silinebilir; BR-12 ve BR-13'teki "değiştirilemez ve silinemez" kuralı ve denetim izi (NFR-03) atlanır. |
| **Önerilen düzeltme** | İki tabloya da `BEFORE TRUNCATE … FOR EACH STATEMENT` trigger'ı eklensin; negatif testlerle doğrulansın. |
| **Uygulanan düzeltme** | `trg_assignment_no_truncate` ve `trg_payment_no_truncate` eklendi (`fn_audit_readonly`). Yeni negatif testler **TC-09-06** ve **TC-12-07**. SRS'te BR-12, BR-13 ve §9 güncellendi. |

| Önce | Sonra |
|------|-------|
| `TRUNCATE payment CASCADE;` → **başarılı**, ödeme kayıtları silinir | Aynı komut → hata: `payment: kayıt değiştirilemez veya silinemez (TRUNCATE)` |

### B-08 · Sequence diyagramı v1.1 adımlarını göstermiyor

| Alan | İçerik |
|------|--------|
| **Belge ve konum** | `uml/sequence.puml`, bölüm 2–3; SRS §9 FR-09…11 satırlarının "Sequence" sütunu (`–`) |
| **Bulgu** | Diyagramın kapsadığı aralıkta (talep açılışı → teklif kararı) v1.1 ile iki yeni akış oluştu: teklif verilmeden önce yeniden atama (FR-09) ve müşteri kararından önce teklif revizyonu (FR-10). Bildirimler (FR-11) de bu adımlarda üretiliyor. Diyagram bunları göstermiyordu; `INSERT quote` mesajında yeni `version` alanı yoktu. |
| **Olası etki** | Geliştirici yeniden atamada `assignment_history` kaydını ya da revizyonda eski sürümü `SUPERSEDED` yapmayı atlayabilir; ertelenmiş trigger'lar bu işlemleri COMMIT'te reddeder. |
| **Önerilen düzeltme** | Tek sequence diyagramına iki `opt` parçası eklensin (yeniden atama, revizyon), bildirimler notlarla gösterilsin; SRS'teki tüm mesaj numaraları yeniden hesaplansın. |
| **Uygulanan düzeltme** | Öneri uygulandı. Mesajlar 01–50 oldu: FR-09 `opt` 12–15, FR-10 `opt` 27–30; bildirim notları 10, 14 ve 29 numaralı mesajlardan sonra. SRS §4 (FR-04, FR-05 doğrulama satırları) ve §9 (FR-03, FR-04, FR-05, FR-07, FR-09…11) referansları güncellendi. |

| Konum | Önce | Sonra |
|-------|------|-------|
| SRS §9, FR-03 | `Mesaj 12–22` | `Mesaj 16–26` |
| SRS §9, FR-04 | `Mesaj 23–28, alt [KABUL] 29–35` | `Mesaj 31–36, alt [KABUL] 37–43` |
| SRS §9, FR-05 | `alt [RET] 36–42` | `alt [RET] 44–50` |
| SRS §9, FR-07 | `Mesaj 04, 10, 15, 21, 32, 39` | `Mesaj 04, 10, 19, 25, 40, 47` |
| SRS §9, FR-09 / FR-10 | `–` | `Mesaj 12–15 (opt)` / `Mesaj 27–30 (opt)` |

### B-09 · İzlenebilirlik matrisinde 12 test karşılıksız

| Alan | İçerik |
|------|--------|
| **Belge ve konum** | `gereksinimler.md` §9, NFR-01 satırı; §5 NFR-01 "İlgili" satırı |
| **Bulgu** | Test betiğindeki TC-BR-01…07 (iş kuralı testleri) ve TC-N1-S2-01…05 (geçerli işlemlerin kabulü, NFR-01 S2) SRS'te hiçbir gereksinime bağlanmamıştı; NFR-01 satırında yalnızca TC-N1-01…12 vardı. |
| **Olası etki** | Bir testin hangi gereksinimi doğruladığı belgeden izlenemez; NFR-01 S2 senaryosunun doğrulandığı görünmez. |
| **Uygulanan düzeltme** | NFR-01 satırına iki test grubu ve ilgili kurallar (BR-02, BR-03, BR-06, BR-08) eklendi; NFR-01 "İlgili" satırına açıklama yazıldı. |

**Doğrulama (düzeltmeden sonra, dinamik):** `veritabani/calistir.py` → **53/53** negatif test geçti (TC-09-06 ve TC-12-07 dahil), NFR-03 kontrolünde 10/10 talep uygun, 2/2 sorgu 1 saniyenin altında. PlantUML diyagramı hatasız üretti ve gözle kontrol edildi.
