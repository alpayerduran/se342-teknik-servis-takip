# Final – yeni modül gereksinimleri ve test tasarımı

**Alpay Erduran · 230706002** · SE 342 Final · 29.12.2026
Bu belge modülün kodu yazılmadan ve testler çalıştırılmadan önce hazırlandı. Gerçek sonuçlar `test_sonuclari.md` dosyasındadır.

## 1. Yeni modül: Gecikme uyarısı (Seçenek 3 – Kurallı uyarı)

### FR-14 · Onarım gecikmesi uyarısı
Sistem, `IN_REPAIR` durumundaki bir talepte onarım başlangıcından itibaren kabul edilen teklifteki tahmini gün sayısı (`quote.estimated_days`) aşıldığında uyarı göstermelidir.

| Kabul kriteri | Beklenen |
|---|---|
| K1 | Şimdi > onarım başlangıcı + tahmini gün ise uyarı görünür; talep, müşteri, teknisyen, son tarih ve gecikme gösterilir |
| K2 | Şimdi ≤ onarım başlangıcı + tahmini gün ise uyarı görünmez (tam son tarihte henüz gecikme yoktur) |
| K3 | Onarım tamamlanınca (`REPAIRED`) uyarı kalkar |

### FR-15 · Karar bekleyen teklif uyarısı
Sistem, müşteri kararı bekleyen (`PENDING`) bir teklif verilişinden itibaren 3 günü aştığında uyarı göstermelidir.

| Kabul kriteri | Beklenen |
|---|---|
| K1 | Şimdi > teklif zamanı + 3 gün ise uyarı görünür; tam 3 günde görünmez |
| K2 | Müşteri karar verince uyarı kalkar |
| K3 | Teklif revize edilince süre yeni sürümün verilişinden yeniden başlar |

**BR-15:** Uyarı saklanmaz; her görüntülemede güncel veriden hesaplanır. Geciken iş yoksa sayı 0'dır ve "geciken iş yok" yazılır.
**BR-16:** Görevli ve yönetici tüm uyarıları, teknisyen yalnızca kendisine atanmış taleplerinkini görür; müşteri uyarıları görmez.

## 2. Test case'ler

Ortak ön koşul: `schema.sql` + `seed.sql` + `uygulama/sql/*.sql` ile sıfırdan kurulan veritabanı. Teknisyen 3 = Mert Kaya, 4 = Elif Demir; müşteri 6 = Ayşe Yılmaz.

### Yeni modül

| Test ID | Gereksinim | Tür | Ön koşul ve test verisi | Adımlar | Beklenen sonuç |
|---|---|---|---|---|---|
| TC-F01 | FR-14 K1 | Normal | Onarımı 5 gün önce başlamış, tahmini 2 gün olan talep | Görevli Gecikmeler sayfasını ve talebi açar | Talep listede "3 gün" gecikmeyle görünür; talep sayfasında uyarı vardır |
| TC-F02 | FR-14 K2 | Sınır değer | Tahmini 2 gün; zaman = son tarih − 1 sn, son tarih, son tarih + 1 sn | Uyarı üç zaman için hesaplanır | Yok, yok, var |
| TC-F03 | FR-15 K1 | Sınır değer | Bekleyen teklif; zaman = 3 gün − 1 sn, tam 3 gün, 3 gün + 1 sn | Uyarı üç zaman için hesaplanır | Yok, yok, var |
| TC-F04 | FR-14 K3, BR-15 | Entegrasyon | TC-F01'deki geciken talep | Teknisyen "Onarımı tamamla"ya basar; görevli sayfayı yeniler | Uyarı ve sayaçtaki 1 kalkar; durum `REPAIRED` |
| TC-F05 | FR-15 K2 | Entegrasyon | 4 gündür bekleyen teklif | Müşteri teklifi kabul eder; görevli sayfayı yeniler | Teklif uyarısı kalkar; onarım yeni başladığı için onarım uyarısı da yoktur |
| TC-F06 | FR-15 K3 | Entegrasyon | 4 gündür bekleyen teklif | Teknisyen teklifi revize eder | Uyarı kalkar; yeni sürüm 3 günü aşınca yeniden çıkar |
| TC-F07 | BR-15 | Uç durum (boş) | Hiçbir talep gecikmemiş | Görevli Gecikmeler sayfasını açar | "Geciken iş yok", sayı 0, menüde sayaç yok; hata yok |
| TC-F08 | BR-16 | Negatif (yetki) | Teknisyen 3'ün geciken işi | Müşteri sayfayı açmayı dener; teknisyen 3 ve 4 sayfayı açar | Müşteri 403 alır, kendi talebinde uyarı görmez; teknisyen 3 görür, 4 görmez |
| TC-F09 | FR-14, FR-15, NFR-02 | Performans | 10.000 talep, 50 teknisyen | Uyarı sorgusu ve iş takibi sorguları 5'er kez çalıştırılır | Her çalışma 1 saniyenin altında |

### Mevcut işlevler (regresyon)

Bu testlerin modül öncesi sonuçları `uygulama/kanit/1_modul_oncesi` klasöründedir (29.12.2026, 13:03). Modülden sonra aynı testler aynı kurulumla tekrarlanır.

| Test ID | Gereksinim | Tür | Ön koşul ve test verisi | Adımlar | Beklenen sonuç |
|---|---|---|---|---|---|
| TC-R01 | FR-01…FR-07, FR-12 | Entegrasyon, regresyon | Yeni cihaz; tutar 1250,50 TL; 3 gün; kart | Talep aç → ata → incele → teklif → kabul → onar → öde → teslim | Durum `DELIVERED`; 7 geçmiş kaydı doğru kişilerle; ödeme 1250,50 TL |
| TC-R02 | FR-03, BR-04 | Negatif, sınır, regresyon | Tutar 0 ve −50 | Teknisyen teklif göndermeye çalışır | Reddedilir (422); teklif oluşmaz; durum `IN_INSPECTION` kalır |
| TC-R03 | FR-12, BR-13 | Negatif, regresyon | Onarılmış, ödemesi alınmamış talep | Görevli teslim etmeye çalışır | Reddedilir ("Ödeme alınmadan"); durum `REPAIRED` kalır |
| TC-R04 | FR-10, BR-14 | Sınır, regresyon | Teklif sürüm 1 | Üç kez revize edilmeye çalışılır | Sürüm 2 ve 3 kabul, 4. sürüm reddedilir |
| TC-R05 | FR-08 | Uç durum, regresyon | Teknisyen 5'in açık işi yok | Görevli teknisyen 5'i süzer | Boş liste iletisi; hata yok |
| TC-R06 | Giriş | Negatif, regresyon | Yanlış şifre; `' OR 1=1 --` | Giriş denenir | Reddedilir (401); oturum açılmaz |

### Masaüstü sürümü (NFR-04)

29.12.2026'da, masaüstü testleri çalıştırılmadan önce eklendi. **NFR-04:** Uygulama Windows'ta kendi penceresinde açılmalı; sunucuyu kendisi başlatıp kapatmalı ve web sürümüyle aynı kuralları uygulamalıdır.

Ön koşul: örnek veriyle sıfırdan kurulan ayrı veritabanı. Testler gerçek Electron penceresinde çalışır.

| Test ID | Gereksinim | Tür | Ön koşul ve test verisi | Adımlar | Beklenen sonuç |
|---|---|---|---|---|---|
| TC-D01 | NFR-04 | Normal | Sunucu kapalı | Masaüstü uygulaması açılır; yanlış, sonra doğru şifre girilir | Giriş ekranı kendi penceresinde açılır; yanlış şifre reddedilir, doğru şifreyle girilir |
| TC-D02 | FR-01…FR-13, NFR-04 | Sistem, uçtan uca | Yeni cihaz; tutar 0, 1250,50 ve revize 1100 TL | Dört rol sırayla: aç, ata, devret, incele, teklif, revize, kabul, onar, öde, teslim; ikinci talepte ret; bildirim, iş takibi, raporlar | Talep `DELIVERED`, ikinci talep `CLOSED_REJECTED`; 0 TL reddedilir; bütün ekranlar açılır |
| TC-D03 | FR-14, FR-15, BR-16 | Sistem | Örnek verideki 3 gecikme | Onarım biter, teklif kabul edilir, teklif revize edilir; müşteri sayfayı açmayı dener | Sayaç 3 → 2 → 1 → 0; müşteri "yetkiniz yok" görür |
| TC-D04 | NFR-04 | Negatif | Veritabanı portu yanlış | Uygulama açılır | Anlaşılır hata iletisi ve "Yeniden dene" görünür; pencere çökmez |
| TC-D05 | NFR-04 | Uç durum | Tamamlanmış talep | Uygulama kapatılır ve yeniden açılır | Sunucu süreci kapanır; veri durur; yeniden giriş istenir |
| TC-D06 | NFR-04 | Negatif (güvenlik) | – | Pencerede dış siteye gitme ve yeni pencere açma denenir | İkisi de engellenir; sayfa Node.js'e erişemez |

### Eş zamanlı kullanım ve S-03 düzeltmesi

29.12.2026'da, kod ve testler yazılmadan önce eklendi. Eş zamanlı testlerde iki istek aynı kaydın kilidinde bekletilir ve kilit ikisi de beklerken bırakılır; böylece çakışma şansa kalmaz. İki geliş sırası da denenir.

| Test ID | Gereksinim | Tür | Ön koşul ve test verisi | Adımlar | Beklenen sonuç |
|---|---|---|---|---|---|
| TC-F10 | FR-15 K1, S-03 | Sınır, bakım | Karar süresi veritabanında geçici olarak 5 gün yapılır; 4 ve 6 gündür bekleyen iki teklif | Görevli Gecikmeler sayfasını açar | 4 günlük görünmez; 6 günlük "5 günden uzun" yazısıyla ve 1 gün gecikmeyle görünür |
| TC-E01 | FR-04, FR-10, BR-14 | Eş zamanlılık | Bekleyen teklif sürüm 1 | Müşteri kabul ederken teknisyen aynı teklifi revize eder | Yalnızca önce gelen başarılı; diğeri 422 alır. Ya `IN_REPAIR` + sürüm 1 kabul ya da `QUOTED` + sürüm 2 bekliyor |
| TC-E02 | FR-12, BR-13 | Eş zamanlılık | Onarılmış, ödenmemiş talep | İki görevli aynı anda ödeme alır | Tek ödeme kaydı; ikinci görevli "zaten alınmış" iletisini görür |
| TC-E03 | FR-02, BR-02 | Eş zamanlılık | Açık talep | İki görevli aynı anda farklı teknisyen atar | Önce gelenin seçtiği teknisyen kalır; tek `ASSIGNED` geçmiş kaydı; diğeri 422 alır |
| TC-E04 | FR-04, FR-05, BR-10 | Eş zamanlılık | Bekleyen teklif; müşterinin iki sekmesi açık | Bir sekmede kabul, diğerinde ret | Yalnızca önce gelen karar geçerli; tek karar geçmiş kaydı; diğeri 422 alır |
| TC-E05 | FR-01, NFR-01 | Eş zamanlılık | Kayıtlı olmayan bir seri numarası | İki müşteri aynı seri numarasıyla aynı anda talep açar | Tek cihaz ve tek talep oluşur; diğeri "zaten kayıtlı" iletisini görür |
| TC-E06 | FR-07, FR-08, FR-14 | Yük | 20 oturum, 4 rol | Hepsi aynı anda 10'ar sayfa açar | 200 isteğin hepsi 200 döner; sunucu hatası yok |
