# LLM Kullanım Kaydı (SVATMP-29)

Teknik Servis ve Tamir Takip Sistemi – SE 342 Vize Projesi ve Final

| | |
|---|---|
| **Kullanılan araç** | Claude (Anthropic), Claude masaüstü uygulaması (Code) |
| **Kullanan** | Vize: Cengiz Derin · Final: Alpay Erduran (Bölüm 2) |
| **Tarih** | Vize: 09.12.2026 · Final: 28–29.12.2026 |
| **İlke** | LLM'in her çıktısı çalıştırılarak, dosyalarla karşılaştırılarak veya gözle incelenerek kontrol edildi. Kontrol edilmeyen çıktı teslime girmedi. |

---

## 1. Kayıtlar

### L-01 · Veritabanını çalıştırma
| | |
|---|---|
| **İstenen** | Projenin bilgisayarda nasıl çalıştırılacağı. |
| **LLM çıktısı** | `veritabani/calistir.py` betiğini okuyup yalnızca yerel PostgreSQL'e bağlandığını açıkladı. PostgreSQL 18 ve Python'un kurulu olduğunu kontrol etti. `py calistir.py` komutunu önerdi. |
| **Doğrulama** | Betik çalıştırıldı (12:02). 30/30 negatif test geçti, NFR-03 kontrolünde 10/10 talep UYGUN çıktı, 2/2 sorgu 1 saniyenin altında kaldı. Testlerden sonra veri seed ile aynıydı (10 talep, 44 geçmiş kaydı). Sonuçlar README'deki beklenen sonuçlarla karşılaştırıldı. |
| **Düzeltme** | Yok. |

### L-02 · Ödev yönergesiyle karşılaştırma
| | |
|---|---|
| **İstenen** | Blackboard'daki vize yönergesinin projeyle karşılaştırılması. |
| **LLM çıktısı** | Her bölümün (gereksinimler, Jira, UML, ERD/SQL, statik test, sunum) karşılığını gösteren bir tablo. Tespit edilen eksikler: sunum dosyası, README'deki öğrenci numaraları ve Jira'nın hoca tarafından açılabilmesi. |
| **Doğrulama** | Yönerge PDF'i ile klasördeki dosyalar ekip tarafından tek tek eşleştirildi. |
| **Düzeltme** | Yok. Eksikler ekip tarafından takip ediliyor. |

### L-03 · Jira planının incelenmesi
| | |
|---|---|
| **İstenen** | SVATMP projesinin incelenmesi. |
| **LLM çıktısı** | 114 kaydın özeti (9 epik, 11 hikâye, 21 görev, 73 alt görev) ve öneriler: sprintlerin başlatılması, görevlere gereksinim kimliği eklenmesi, Jira'da sunum kaydı açılması, README'deki sayının düzeltilmesi. |
| **Doğrulama** | Öneriler ekip tarafından değerlendirildi. |
| **Düzeltme / ekip kararı** | Sprintlerin başlatılıp kapatılması önerisi **reddedildi**. Jira'ya sunum kaydı açılması **reddedildi**, çünkü Jira'da yalnızca proje işleri yer alacak. Hocanın Jira'ya eklenmesini ekip kendisi yapacak. |

### L-04 · Görevlere gereksinim kimliklerinin eklenmesi
| | |
|---|---|
| **İstenen** | Gereksinim kimliği olmayan görevlere FR/NFR etiketlerinin eklenmesi. |
| **LLM çıktısı** | SVATMP-22, 25, 26, 28, 33, 34, 39, 40 ve 41'e etiket eklendi. Eşleştirme SRS'teki izlenebilirlik matrisine, iş kuralı, varsayım ve belirsizlik tablolarına ve statik incelemedeki B-01…B-05 bulgularına göre yapıldı. SVATMP-29 ve SVATMP-38 süreç görevi olduğu için bunlara etiket **eklenmedi**. |
| **Doğrulama** | Etiketler Jira'dan tekrar okundu. Var olan etiketlerin korunduğu kontrol edildi. |
| **Düzeltme** | Yok. |

### L-05 · README ile Jira'nın uyumu
| | |
|---|---|
| **İstenen** | README'deki sayıların Jira'ya göre düzeltilmesi. |
| **LLM çıktısı** | "59 alt görev" ifadesi "73 alt görev" olarak değiştirildi. |
| **Doğrulama** | Sayı, Jira'daki kayıt türü sayımıyla karşılaştırıldı. |
| **Düzeltme** | Yok. |

### L-06 · Use Case diyagramına «extend» eklenmesi
| | |
|---|---|
| **İstenen** | Use Case diyagramında «extend» ilişkisinin kullanılması. |
| **LLM çıktısı** | Yeni senaryo UC-12 Cihazı kaydet; «extend» → UC-01 Servis talebi aç, koşul [cihaz sistemde kayıtlı değil]. Güncellenen dosyalar: `uml/use_case.py`, `uml/use_case.puml`, diyagram PNG/SVG, `gereksinimler.md` (FR-01, izlenebilirlik matrisi, UC listesi) ve README. |
| **Doğrulama** | (1) Diyagramın yerleşim denetleyicisi çalıştırıldı: `sorun sayısı: 0`. (2) Çıktı gözle incelendi: ok yönü genişletenden temel senaryoya doğru, kesikli çizgi var, koşul yazılı. (3) Sequence diyagramındaki `opt` mesaj 02 (`INSERT device`) ve statik inceleme bulgusu B-01 ile tutarlılığı kontrol edildi. |
| **Düzeltme (LLM hatası)** | LLM diyagramı, SRS'i ve README'yi güncelledi ama Jira'daki **SVATMP-30** açıklamasını güncellemeyi **unuttu**. Açıklamada hâlâ "UC-01…UC-11" yazıyor ve «extend»den hiç söz edilmiyordu. Ekip bunu fark etti. Ardından SVATMP-30 açıklaması, SVATMP-87 başlığı ve SVATMP-11'in use case satırı düzeltildi. Diğer kayıtlarda "UC-11", "include" ve "Use Case" ifadeleri tarandı, başka eksik bulunmadı. |

### L-07 · Jira eklerinin güncellenmesi
| | |
|---|---|
| **İstenen** | Değişen dosyaların Jira'daki eski kopyalarının yenileriyle değiştirilmesi. |
| **LLM çıktısı** | `use_case.png` (SVATMP-30), `gereksinimler.md` (SVATMP-1, 22–28, 41), `README.md` (SVATMP-43) ve sorgu/test çıktıları (SVATMP-35, 37, 65) yüklendi, eski kopyaları silindi. |
| **Doğrulama** | Jira'daki dosya boyutları yerel dosyalarla birebir karşılaştırıldı. |
| **Düzeltme** | Yeni performans çıktısı README'deki sürelerle çelişiyordu (≈1,4 / 4,7 ms yerine ≈0,9 / 3,0 ms). README yeni çıktıya göre düzeltildi ve yeniden yüklendi. |

### L-08 · Kapsam dışı özelliklerin yazdırılması ve elenmesi
| | |
|---|---|
| **Tarih / araç** | 09.12.2026, aynı çalışma oturumu içinde · Claude (Anthropic) |
| **İstenen** | Ekip, LLM'den sisteme beş özellik yazmasını istedi: (1) teknisyenin yeniden atanması, (2) birden fazla teklif ve teklif revizesi, (3) müşteriye bildirim, (4) ödeme takibi, (5) yöneticiye iş yükü ve süre raporları. |
| **Doğrulama** | LLM'in yazdıkları vize senaryosu ve SRS ile karşılaştırıldı. Senaryo bu özelliklerden hiçbirini istemiyor. |
| **Düzeltme** | Beş özelliğin hiçbiri teslim edilen sürüme alınmadı. SRS'te bunlar açıkça dışarıda bırakıldı: (1) V-02 "vize kapsamında yeniden atama yoktur"; (2) V-03 ve BR-04 "bir talep için tek teklif"; (3) Kapsam dışı: "SMS / e-posta bildirimleri"; (4) Kapsam dışı: "Online ödeme, faturalama ve muhasebe"; (5) Sistemde yönetici rolü yok, roller yalnızca Müşteri, Servis Görevlisi ve Teknisyen. Şemada bunlara ait tablo ya da alan yok. |

> **L-09…L-16:** Aynı araç (Claude, Claude masaüstü uygulaması – Code), 09.12.2026. Kullanan: **Alpay Erduran**. Bu kayıtlar ayrı bir çalışma oturumunda tutuldu; L-01…L-08 değiştirilmedi.

### L-09 · Statik inceleme raporunun hazırlanması
| | |
|---|---|
| **İstenen** | Gereksinim, UML ve SQL belgelerinin statik test yöntemleriyle incelenmesi. |
| **LLM çıktısı** | `statik_inceleme.md`: 4 yöntem, kontrol listesi, 6 bulgu (B-01…B-06) ve `statik_inceleme/` klasöründe önce/sonra görüntüleri. |
| **Doğrulama** | Her bulgu ilgili dosyayla karşılaştırıldı. Düzeltmelerden sonra `calistir.py` çalıştırıldı, sonuçlar raporla karşılaştırıldı. |
| **Düzeltme** | Sequence diyagramının PNG çıktısı 4096 piksel sınırında kesiliyordu; görsel kontrolde fark edildi ve PlantUML boyut sınırı yükseltilerek (`-DPLANTUML_LIMIT_SIZE=16384`) yeniden üretildi. |

### L-10 · Jira zaman çizelgesinin düzeltilmesi
| | |
|---|---|
| **İstenen** | Görev tarihleri güncellendiği hâlde Jira zaman çizelgesinin değişmemesinin nedeni. |
| **LLM çıktısı** | Zaman çizelgesinin epik tarihlerini kullandığı tespit edildi; epiklere başlangıç ve bitiş tarihleri tanımlandı. |
| **Doğrulama** | Zaman çizelgesi Jira'da açılıp çubukların görev tarihleriyle örtüştüğü kontrol edildi. |
| **Düzeltme** | Yok. Sprintler başlatılmadı veya kapatılmadı (ekip kuralı). |

### L-11 · Beş ek özelliğin v1.1 olarak eklenmesi
| | |
|---|---|
| **İstenen** | Final aşamasında yalnızca uygulama yazılacağı için yeniden atama, teklif revizyonu, bildirim, ödeme takibi ve yönetici raporlarının şimdi gereksinim, tasarım, veritabanı ve test düzeyinde eklenmesi. **Not:** Bu karar L-08'deki kararın yerine geçti; L-08 karar geçmişi olarak korunuyor. |
| **LLM çıktısı** | SRS v1.1 (FR-09…13, BR-12…14, Servis Yöneticisi rolü; V-02, V-03 ve kapsam dışı listesi güncellendi), `schema.sql` (3 yeni tablo, teklif sürümleri, trigger'lar, 4 rapor görünümü), `seed.sql`, `queries.sql` (Sorgu 4–11), `negative_tests.sql` (TC-09…13, toplam 51 test), Jira'da SVATMP-127…131. |
| **Doğrulama** | `calistir.py` ile veritabanı sıfırdan kuruldu: 51/51 negatif test geçti, NFR-03 kontrolünde 10/10 talep UYGUN, 2/2 sorgu 1 saniyenin altında. Sorgu sonuçları seed verisinden elle hesaplanan değerlerle karşılaştırıldı. |
| **Düzeltme (LLM hataları)** | (1) Test betiğinde iç içe `$$` bloğu dış bloğu erken kapattı, betik çalışmadı; blok etiketi değiştirildi. (2) Seed üretecinde SQL kesme işareti (`''`) kayboldu; dize düzeltildi. (3) `gereksinimler.md` dosyasının satır sonları (CRLF) bozuldu; geri getirildi. Üçü de çalıştırma sırasında yakalandı. |

### L-12 · Use Case ve ERD diyagramlarının güncellenmesi
| | |
|---|---|
| **İstenen** | Yeni senaryoların ve tabloların diyagramlara eklenmesi. |
| **LLM çıktısı** | Use Case: Servis Yöneticisi aktörü ve yeni senaryolar. ERD: `assignment_history`, `payment`, `notification`, teklif sürüm alanları, yönetici rolü, ilişkiler ve kısıt açıklamaları. |
| **Doğrulama** | Use Case yerleşim denetleyicisi ilk yerleşimde 7 çizgi çakışması buldu; yerleşim yeniden düzenlenerek `sorun sayısı: 0` sağlandı. İki diyagram da gözle incelendi. |
| **Düzeltme (LLM hatası)** | ERD için yazılan otomatik etiket denetimi "çakışma yok" dedi, ama görsel kontrolde "yeniden atama" etiketinin bir çizginin altında kaldığı görüldü. Denetimdeki yazı yüksekliği hesabı hatalıydı; düzeltildi ve tablo sırası yeniden seçilerek hiçbir etiketin üstünden çizgi geçmeyen yerleşim bulundu. |

### L-13 · Jira eklerinin yenilenmesi ve iki kopyanın çakışması
| | |
|---|---|
| **İstenen** | Değişen dosyaların Jira'daki eklerinin yenilenmesi. |
| **LLM çıktısı** | 26 kayıtta değişen dosyalar yüklendi, eski kopyaları silindi; SVATMP-127…131'e SRS, şema ve test çıktıları eklendi. Dosya boyutları yerel dosyalarla birebir eşleşti. |
| **Doğrulama** | Ekip bu LLM kaydını (L-06) okurken bir çakışma fark etti. |
| **Düzeltme (LLM hatası)** | LLM, aynı gün ayrı bir kopyada yapılan değişiklikleri (L-04…L-07) kontrol etmeden ekleri değiştirdi. Bu yüzden «extend» içeren Use Case diyagramının yerine eski düzendeki diyagram yüklendi ve yeni senaryolardan biri UC-12 numarasını aldı. Ekip kararıyla L-06'daki değişiklikler korundu: UC-12 Cihazı kaydet («extend» → UC-01) diyagrama ve SRS'e geri eklendi, v1.1 senaryoları UC-13 Talebi yeniden ata, UC-14 Teklifi revize et, UC-15 Bildirimleri görüntüle, UC-16 Ödemeyi kaydet, UC-17 Yönetici raporlarını görüntüle olarak yeniden numaralandı, ekler yeniden yüklendi. |

### L-14 · Jira'nın eksik taraması
| | |
|---|---|
| **İstenen** | Jira'da eksiklerin raporlanması, ardından alt görevlerin, tarihlerin ve README'nin tamamlanması. |
| **LLM çıktısı** | 4 eksik raporlandı. Yeni hikâyelere 10 alt görev açıldı (SVATMP-132…141), tarihi olmayan 73 alt göreve üst kaydın tarihleri verildi, SVATMP-2…5 epiklerinin bitişi 09.12.2026'ya uzatıldı, README'deki alt görev sayısı 83 yapıldı. |
| **Doğrulama** | Jira yeniden tarandı: 129 kayıt; tarihi olmayan, sprinti olmayan veya üst kaydın tarih aralığı dışında kalan kayıt yok. |
| **Düzeltme** | Tarama SVATMP-35 ve 85'te silinmemiş "Çıktı" satırı buldu; incelemede bunların normal cümlelerdeki "Çıktılar" sözcüğü olduğu görüldü (yanlış pozitif), değiştirilmedi. |

### L-15 · v1.1 ek statik incelemesi ve sequence diyagramının güncellenmesi
| | |
|---|---|
| **İstenen** | Jira ve projenin yeniden gözden geçirilmesi; bulunan eksiklerin düzeltilmesi. Sequence diyagramı tek kalacak. |
| **LLM çıktısı** | v1.1 eklemeleri (FR-09…13) K-01…K-10 kontrol listesiyle incelendi; `statik_inceleme.md` Bölüm 5'e 3 bulgu yazıldı: B-07 `assignment_history` ve `payment` tabloları TRUNCATE ile boşaltılabiliyordu; B-08 sequence diyagramı yeniden atama, teklif revizyonu ve bildirim adımlarını göstermiyordu; B-09 12 test izlenebilirlik matrisinde yoktu. Düzeltmeler: iki TRUNCATE trigger'ı ve TC-09-06, TC-12-07 testleri; mevcut sequence diyagramına iki `opt` parçası ve bildirim notları (mesaj 01–50); SRS'teki mesaj numaraları ve test aralıkları. |
| **Doğrulama** | `calistir.py`: 53/53 negatif test geçti (yeni iki test dahil), NFR-03 10/10, 2/2 sorgu 1 saniyenin altında. Diyagram PlantUML ile hatasız üretildi ve parça parça gözle kontrol edildi. SRS'teki her mesaj numarası yeni diyagramla tek tek karşılaştırıldı. |
| **Düzeltme** | LLM ilk raporunda v1.1 için ikinci bir sequence diyagramı önerdi; ekip diyagramın tek kalmasını istedi, bu yüzden yeni adımlar mevcut diyagrama eklendi. Bölüm 1–4'teki B-01…B-06 ve "30/30" gibi değerler o anın kaydı olduğu için değiştirilmedi. |

### L-16 · GitHub reposu, veritabanı dökümü ve test ekran görüntüleri
| | |
|---|---|
| **İstenen** | Projenin hocayla paylaşılacak bir GitHub reposuna konması; hocanın istediği veritabanı dosyasının eklenmesi; test çıktılarının ekran görüntüsü olarak eklenmesi. |
| **LLM çıktısı** | Yerel git deposu kuruldu (iç planlama notu `YOL_HARITASI.md` `.gitignore` ile dışarıda bırakıldı), private GitHub reposu açılıp proje gönderildi. `pg_dump` ile `veritabani/servis_takip_dump.sql` alındı ve README'ye geri yükleme komutu yazıldı. `calistir.py` gerçek bir PowerShell penceresinde çalıştırıldı; pencerelerin ekran görüntüleri `veritabani/test_ekran_goruntuleri/` klasörüne kondu (5 görsel). Değişen dosyalar Jira'daki ilgili görevlere yüklendi. |
| **Doğrulama** | Döküm boş bir veritabanına geri yüklendi: 10 talep, 44 geçmiş kaydı, 8 tablo, 23 trigger (asıl veritabanıyla aynı). Yerel dal ile GitHub'daki dal aynı commit'te. Her ekran görüntüsü açılıp çıktı dosyasıyla karşılaştırıldı: 53/53 negatif test, NFR-02 ortalamaları ≈1,6 ms ve ≈4,7 ms. |
| **Düzeltme** | LLM ilk denemede ekran görüntüsü almak yerine çıktı metinlerini terminal görünümünde çizdi ve görsellere gerçekte yazılmamış bir PowerShell komut satırı ile pencere başlığı ekledi. Ekip çıktıların nereden alındığını sorunca bu ortaya çıktı. Görseller, testler gerçek konsol penceresinde yeniden çalıştırılarak alınan ekran görüntüleriyle değiştirildi; çıktı dosyaları da bu çalıştırmaya (09.12.2026 15:18) ait olanlarla güncellendi. README ve sunumdaki performans değerleri yeni ölçüme göre düzeltildi. |

---

## 2. Final kayıtları

**Kullanan:** Alpay Erduran · **Tarih:** 28–29.12.2026 · **Araç:** Claude (Anthropic), Claude masaüstü uygulaması (Code)

### L-17 · Web uygulaması (FR-01…FR-13)
| | |
|---|---|
| **İstenen** | Vize gereksinimlerinin çalışan uygulamaya dönüştürülmesi: önce giriş, yetki ve ana akış, sonra kalan ekranlar. |
| **LLM çıktısı** | Flask uygulaması, giriş için `user_credential` tablosu ve 99 otomatik test. |
| **Doğrulama** | 99/99 test geçti (`uygulama/kanit/1_modul_oncesi`); ekranlar tarayıcıda denendi. |
| **Düzeltme** | Testler, ödemeyle aynı dakikada yapılan teslimin reddedildiğini gösterdi; düzeltildi (SVATMP-152). Karara bağlanmış teklifin bildiriminde "kararınız bekleniyor" yazması görsel kontrolde bulundu ve düzeltildi. |

### L-18 · Gecikme uyarısı: gereksinim, tasarım ve kod
| | |
|---|---|
| **İstenen** | Final yönergesindeki seçeneklerden kurallı uyarı modülü (seçimi Alpay yaptı). |
| **LLM çıktısı** | FR-14, FR-15, BR-15, BR-16 ve test tasarımı; ardından `fn_gecikmeler()`, Gecikmeler sayfası ve menü sayacı. |
| **Doğrulama** | Beklenen sonuçlar koddan önce commit edildi (`49f3206`). Sınır değerler son tarihten 1 saniye önce, tam o anda ve 1 saniye sonra denendi. |
| **Düzeltme** | Kontrol listesiyle statik inceleme, LLM'in kendi kodunda iki kusur buldu: S-01 (SVATMP-150) ve S-02 (SVATMP-151). İkisi de testle doğrulandıktan sonra düzeltildi. |

### L-19 · Testlerin çalıştırılması ve kanıtlar
| | |
|---|---|
| **İstenen** | Yönergedeki en az 8 test case, modül öncesi ve sonrası regresyon, kanıt. |
| **LLM çıktısı** | 15 test case, 114 otomatik test; çıktılar ve 11 tarayıcı ekran görüntüsü. |
| **Doğrulama** | Eski 99 test aynı dosya ve veriyle modülden önce ve sonra çalıştırıldı (SHA-256 özetleri `ortam.txt` dosyalarında). |
| **Düzeltme** | TC-F05 ilk çalıştırmada LLM'in yazdığı test betiğindeki hata yüzünden kaldı; uygulama doğruydu, betik düzeltildi. Sonuç gizlenmedi, `final/test_sonuclari.md` Bölüm 3'te yazılı. |

### L-20 · Belgeler, diyagramlar ve Jira
| | |
|---|---|
| **İstenen** | SRS, UML, ERD, README, Jira kayıtları ve final raporunun güncellenmesi. |
| **LLM çıktısı** | SRS v1.2, UC-18, `user_credential`; Jira'da SVATMP-142…153; PDF rapor. İşler bittikten sonra 10 kaydın açıklaması genişletildi ve 30 alt görev eklendi (SVATMP-166…195). |
| **Doğrulama** | Use case betiğinin yerleşim denetimi 0 sorun verdi, diyagramlara gözle bakıldı. |
| **Düzeltme** | İlk yerleşimde iki ilişki çizgisi başka elipslere değiyordu; elipsler kaydırıldı. Jira'daki iki hata kaydının adımları testin yaptığından farklı yazılmıştı; testle karşılaştırılıp düzeltildi. |

### L-21 · Masaüstü uygulaması (Electron)
| | |
|---|---|
| **İstenen** | Uygulamanın masaüstü programı olması ve baştan sona test edilmesi. |
| **LLM çıktısı** | `masaustu/`: sunucuyu başlatıp kapatan Electron penceresi ve dört rolü gerçek pencerede deneyen uçtan uca test. |
| **Doğrulama** | Beklenen sonuçlar testten önce commit edildi (`2adb947`). 35 kontrol geçti; ardından 114 otomatik test yeniden geçti. |
| **Düzeltme** | Ekran görüntüsüne bakınca, veritabanı hatası ekranında İngilizce teknik bir satır olduğu görüldü; kaldırılıp test yinelendi. Alpay'ın isteğiyle Jira kayıtları "Tamamlandı"dan "Yapılacaklar"a geri alındı ve başlatılmamış bir sprint'e kondu. |

### L-22 · Eş zamanlı kullanım testleri ve S-03
| | |
|---|---|
| **İstenen** | Projenin geliştirilebilecek noktaları; seçilen ikisi: karar süresini tek yerde toplamak ve aynı anda gelen işlemleri sınamak. |
| **LLM çıktısı** | `fn_karar_suresi()`, 7 test case ve 12 otomatik test (`tests/test_es_zamanli.py`, TC-F10). |
| **Doğrulama** | Beklenen sonuçlar koddan önce commit edildi (`fcb83e4`). Bütün testler yinelendi: 126 geçti. Kilit kaldırılmış bir kopyada testlerin kaldığı görüldü. |
| **Düzeltme** | LLM'in S-03 düzeltmesi hatalıydı: açık bağlantılar eski süreyi kullanıyordu. TC-F10 yakaladı, düzeltildi (SVATMP-162). TC-E05 betiği de planda olmayan bir koşul arıyordu; koşul çıkarıldı. |

---

## 3. Sunum için örnek (vize, 5. slayt)

**L-06:** LLM «extend» ilişkisini diyagrama ve belgelere doğru ekledi, ama Jira kaydını güncellemeyi atladı. Ekip, Jira açıklamasını diyagramla karşılaştırırken bu tutarsızlığı yakaladı ve düzeltti. Bu örnek, LLM çıktısının teslimden önce belgeler arası tutarlılık açısından kontrol edildiğini gösteriyor.

**L-12:** LLM'in yazdığı ERD etiket denetimi "çakışma yok" dedi, ama görsel kontrolde bir etiketin çizginin altında kaldığı görüldü. Denetimdeki yazı yüksekliği hesabı düzeltildi ve yerleşim yeniden seçildi. Bu örnek, LLM'in yazdığı otomatik denetimin sonucuna da gözle kontrol etmeden güvenilmediğini gösteriyor.

**L-08 (alternatif):** LLM'e beş ek özellik yazdırıldı. Ekip bunları senaryoyla karşılaştırınca kapsam dışında kaldığını gördü ve teslime almadı. Bu kararlar SRS'teki varsayımlarda (V-02, V-03) ve kapsam dışı listesinde kayıtlı.
