-- =====================================================================
--  Teknik Servis ve Tamir Takip Sistemi — tests/negative_tests.sql
--  Veritabanı : PostgreSQL
--  Amaç       : NFR-01 (veri bütünlüğü), NFR-03 (denetlenebilirlik) ve
--               FR-09 … FR-13 ek işlevlerinin kurallarını doğrular. Her geçersiz
--               deneme veritabanı tarafından REDDEDİLMELİ; geçerli işlemler
--               KABUL edilmelidir.
--  Ön koşul   : schema.sql ve seed.sql yüklü.
--  Çalıştırma : psql -U postgres -d servis_takip -f tests/negative_tests.sql
--  Yalıtım    : Tüm betik tek bir transaction içinde çalışır ve sonunda
--               ROLLBACK edilir; her test ayrıca kendi alt işleminde geri
--               alınır. Betik sonunda veritabanı seed.sql sonrasındaki hâlindedir.
--  Yöntem     : pg_temp.dene(test_no, açıklama, beklenen, hazırlık[], ifade)
--               * hazırlık ifadeleri başarılı olmalıdır (testin ön koşulu),
--               * ardından denenen ifade çalıştırılır ve ertelenmiş (COMMIT
--                 anı) kısıtlar da SET CONSTRAINTS ALL IMMEDIATE ile denetlenir,
--               * sonuç (KABUL / RED ve hata mesajı) beklenenle karşılaştırılır.
-- =====================================================================

BEGIN;

CREATE TEMP TABLE test_sonuclari (
    sira       SERIAL,
    test_no    TEXT,
    aciklama   TEXT,
    beklenen   TEXT,
    gerceklesen TEXT,
    mesaj      TEXT,
    sonuc      TEXT
) ON COMMIT DROP;

CREATE FUNCTION pg_temp.dene(p_test_no TEXT, p_aciklama TEXT, p_beklenen TEXT,
                             p_hazirlik TEXT[], p_ifade TEXT)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    v_ifade       TEXT;
    v_gerceklesen TEXT;
    v_mesaj       TEXT;
BEGIN
    BEGIN
        -- Hazırlık: başarısız olursa test geçersizdir.
        BEGIN
            FOREACH v_ifade IN ARRAY p_hazirlik LOOP
                EXECUTE v_ifade;
            END LOOP;
        EXCEPTION WHEN OTHERS THEN
            v_gerceklesen := 'HAZIRLIK HATASI';
            v_mesaj := SQLERRM;
        END;

        IF v_gerceklesen IS NULL THEN
            BEGIN
                EXECUTE p_ifade;
                SET CONSTRAINTS ALL IMMEDIATE;   -- ertelenmiş kısıtları da şimdi denetle
                v_gerceklesen := 'KABUL';
                v_mesaj := 'başarılı';
            EXCEPTION WHEN OTHERS THEN
                v_gerceklesen := 'RED';
                v_mesaj := SQLERRM;
            END;
        END IF;

        -- Testin yaptığı her değişikliği geri al.
        RAISE EXCEPTION USING ERRCODE = 'P0099', MESSAGE = 'test geri alındı';
    EXCEPTION WHEN SQLSTATE 'P0099' THEN
        NULL;
    END;
    SET CONSTRAINTS ALL DEFERRED;

    INSERT INTO test_sonuclari (test_no, aciklama, beklenen, gerceklesen, mesaj, sonuc)
    VALUES (p_test_no, p_aciklama, p_beklenen, v_gerceklesen, v_mesaj,
            CASE WHEN v_gerceklesen = p_beklenen THEN 'GEÇTİ' ELSE 'KALDI' END);
END;
$$;

-- Tüm denemeler tek bir blokta çalışır (PERFORM: ara çıktı üretmez).
DO $testler$
BEGIN

-- ---------------------------------------------------------------------
-- A. NFR-01 · 12 geçersiz veri denemesi
-- ---------------------------------------------------------------------
PERFORM pg_temp.dene('TC-N1-01', 'Tanımsız durum değeri ile talep açma (BR-01, CHECK status)', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO service_request (device_id, fault_description, status)
      VALUES (8, 'Deneme arızası', 'WAITING')$$);

PERFORM pg_temp.dene('TC-N1-02', 'Var olmayan müşteriye cihaz kaydı (FK customer_id + rol trigger''ı)', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO device (customer_id, device_type, brand, model, serial_no)
      VALUES (999, 'Tablet', 'Lenovo', 'Tab M10', 'LNV-TM10-00001')$$);

PERFORM pg_temp.dene('TC-N1-03', 'Var olmayan cihaz için talep açma (FK device_id)', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO service_request (device_id, fault_description)
      VALUES (999, 'Cihaz açılmıyor.')$$);

PERFORM pg_temp.dene('TC-N1-04', 'Var olmayan teknisyene atama (BR-02, FK technician_id + rol trigger''ı) — talep 8', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE service_request SET technician_id = 999, status = 'ASSIGNED' WHERE request_id = 8$$);

PERFORM pg_temp.dene('TC-N1-05', 'Var olmayan talep için teklif (FK request_id + teklif trigger''ı)', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO quote (request_id, created_by, amount, description, estimated_days)
      VALUES (999, 3, 500.00, 'Deneme', 1)$$);

PERFORM pg_temp.dene('TC-N1-06', 'Tutarı 0 olan teklif (BR-04, CHECK amount > 0) — talep 6 IN_INSPECTION', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO quote (request_id, created_by, amount, description, estimated_days)
      VALUES (6, 4, 0, 'Hoparlör değişimi', 1)$$);

PERFORM pg_temp.dene('TC-N1-07', 'Negatif tutarlı teklif (BR-04, CHECK amount > 0) — talep 6', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO quote (request_id, created_by, amount, description, estimated_days)
      VALUES (6, 4, -150.00, 'Hoparlör değişimi', 1)$$);

PERFORM pg_temp.dene('TC-N1-08', 'Geçerli teklifi olan talebe ikinci teklif (BR-04, uq_quote_active + teklif trigger''ı) — talep 5', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO quote (request_id, created_by, amount, description, estimated_days)
      VALUES (5, 3, 900.00, 'İkinci teklif denemesi', 1)$$);

PERFORM pg_temp.dene('TC-N1-09', 'Kabul edilmiş teklif olmadan onarıma geçiş (BR-05) — talep 5, teklif PENDING', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE service_request SET status = 'IN_REPAIR' WHERE request_id = 5$$);

PERFORM pg_temp.dene('TC-N1-10', 'Durum atlama: OPENED → QUOTED (BR-09) — talep 8', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE service_request SET status = 'QUOTED' WHERE request_id = 8$$);

PERFORM pg_temp.dene('TC-N1-11', 'Geri yönde geçiş: IN_REPAIR → QUOTED (BR-09) — talep 4', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE service_request SET status = 'QUOTED' WHERE request_id = 4$$);

PERFORM pg_temp.dene('TC-N1-12', 'Reddedilen talebi yeniden açma: CLOSED_REJECTED → OPENED (BR-07) — talep 2', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE service_request SET status = 'OPENED' WHERE request_id = 2$$);

-- ---------------------------------------------------------------------
-- B. Ek iş kuralı denemeleri
-- ---------------------------------------------------------------------
PERFORM pg_temp.dene('TC-BR-01', 'Müşteri rolündeki kullanıcıya teknisyen ataması (BR-02) — talep 8', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE service_request SET technician_id = 6, status = 'ASSIGNED' WHERE request_id = 8$$);

PERFORM pg_temp.dene('TC-BR-02', 'Karara bağlanmış teklifin kararını değiştirme (BR-06) — talep 2, REJECTED', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE quote SET status = 'ACCEPTED' WHERE request_id = 2$$);

PERFORM pg_temp.dene('TC-BR-03', 'Teslim tarihi girilmeden teslim (BR-08) — talep 3, REPAIRED, ödeme alınmış', 'RED',
    ARRAY[$$INSERT INTO payment (request_id, amount, method, received_by, paid_at) VALUES (3, 1350.00, 'CASH', 1, '2026-12-09 09:50:00')$$],
    $$UPDATE service_request SET status = 'DELIVERED' WHERE request_id = 3$$);

PERFORM pg_temp.dene('TC-BR-04', 'İnceleme yapılmamış talebe teklif (FR-03) — talep 7, ASSIGNED', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO quote (request_id, created_by, amount, description, estimated_days)
      VALUES (7, 3, 1100.00, 'Optik okuyucu değişimi', 2)$$);

PERFORM pg_temp.dene('TC-BR-05', 'Aynı e-posta ile ikinci kullanıcı (UNIQUE email)', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO app_user (full_name, email, role)
      VALUES ('Ayşe Yılmaz 2', 'ayse.yilmaz@mail.example', 'CUSTOMER')$$);

PERFORM pg_temp.dene('TC-BR-06', 'Talebe atanmamış teknisyenin incelemeyi başlatması (BR-03) — talep 7, teknisyeni 3', 'RED',
    ARRAY[$$UPDATE service_request SET status = 'IN_INSPECTION' WHERE request_id = 7$$],
    $$INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
      VALUES (7, 'ASSIGNED', 'IN_INSPECTION', 4, '2026-12-09 10:00:00')$$);

PERFORM pg_temp.dene('TC-BR-07', 'Talep sahibi olmayan müşterinin teklifi kabul etmesi (BR-06) — talep 5, sahibi 10', 'RED',
    ARRAY[$$UPDATE quote SET status = 'ACCEPTED', decided_at = '2026-12-09 10:00:00' WHERE request_id = 5$$,
          $$UPDATE service_request SET status = 'IN_REPAIR' WHERE request_id = 5$$],
    $$INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
      VALUES (5, 'QUOTED', 'IN_REPAIR', 7, '2026-12-09 10:00:00')$$);

-- ---------------------------------------------------------------------
-- C. NFR-03 · Durum geçmişinin korunması
-- ---------------------------------------------------------------------
PERFORM pg_temp.dene('TC-N3-01', 'Geçmiş kaydını güncelleme (BR-10)', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE status_history SET changed_by = 2 WHERE history_id = 1$$);

PERFORM pg_temp.dene('TC-N3-02', 'Geçmiş kaydını silme (BR-10)', 'RED',
    ARRAY[]::TEXT[],
    $$DELETE FROM status_history WHERE request_id = 1$$);

PERFORM pg_temp.dene('TC-N3-03', 'Gerçek durumla uyuşmayan geçmiş kaydı ekleme (BR-10) — talep 8 OPENED', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
      VALUES (8, 'OPENED', 'ASSIGNED', 1, '2026-12-09 10:00:00')$$);

PERFORM pg_temp.dene('TC-N3-04', 'Önceki değişiklik geçmişe yazılmadan yeni geçiş (BR-10) — talep 4 IN_REPAIR', 'RED',
    ARRAY[$$UPDATE service_request SET status = 'REPAIRED' WHERE request_id = 4$$],
    $$UPDATE service_request SET status = 'DELIVERED', delivered_at = '2026-12-09 10:00:00' WHERE request_id = 4$$);

PERFORM pg_temp.dene('TC-N3-05', 'Geçmiş kaydı yazılmadan durum değişikliğini tamamlama — COMMIT denetimi (BR-10) — talep 7', 'RED',
    ARRAY[$$UPDATE service_request SET status = 'IN_INSPECTION' WHERE request_id = 7$$],
    $$SET CONSTRAINTS ALL IMMEDIATE$$);

PERFORM pg_temp.dene('TC-N3-06', 'Geçmiş tablosunu tamamen boşaltma: TRUNCATE (BR-10)', 'RED',
    ARRAY[]::TEXT[],
    $$TRUNCATE status_history CASCADE$$);

-- ---------------------------------------------------------------------
-- D. NFR-01 S2 · Geçerli işlemler engellenmemeli
-- ---------------------------------------------------------------------
PERFORM pg_temp.dene('TC-N1-S2-01', 'Talep 8''in teknisyen 5''e atanması (T1) ve geçmiş kaydı', 'KABUL',
    ARRAY[$$UPDATE service_request SET technician_id = 5, status = 'ASSIGNED' WHERE request_id = 8$$],
    $$INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
      VALUES (8, 'OPENED', 'ASSIGNED', 1, '2026-12-09 10:00:00')$$);

PERFORM pg_temp.dene('TC-N1-S2-02', 'Talep 6 için geçerli teklif ve QUOTED geçişi (T3)', 'KABUL',
    ARRAY[$$INSERT INTO quote (request_id, created_by, amount, description, estimated_days, created_at)
            VALUES (6, 4, 850.00, 'Hoparlör modülü değişimi', 1, '2026-12-09 10:00:00')$$,
          $$UPDATE service_request SET status = 'QUOTED' WHERE request_id = 6$$],
    $$INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
      VALUES (6, 'IN_INSPECTION', 'QUOTED', 4, '2026-12-09 10:00:00')$$);

PERFORM pg_temp.dene('TC-N1-S2-03', 'Talep 5 sahibinin teklifi kabul etmesi ve onarıma geçiş (T4, BR-05)', 'KABUL',
    ARRAY[$$UPDATE quote SET status = 'ACCEPTED', decided_at = '2026-12-09 10:00:00' WHERE request_id = 5$$,
          $$UPDATE service_request SET status = 'IN_REPAIR' WHERE request_id = 5$$],
    $$INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
      VALUES (5, 'QUOTED', 'IN_REPAIR', 10, '2026-12-09 10:00:00')$$);

PERFORM pg_temp.dene('TC-N1-S2-04', 'Talep 3''ün ödemesi alınıp teslim tarihiyle teslimi (T7, BR-08, BR-13)', 'KABUL',
    ARRAY[$$INSERT INTO payment (request_id, amount, method, received_by, paid_at) VALUES (3, 1350.00, 'CASH', 1, '2026-12-09 09:50:00')$$,
          $$UPDATE service_request SET status = 'DELIVERED', delivered_at = '2026-12-09 10:00:00' WHERE request_id = 3$$],
    $$INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
      VALUES (3, 'REPAIRED', 'DELIVERED', 1, '2026-12-09 10:00:00')$$);

PERFORM pg_temp.dene('TC-N1-S2-05', 'Yeni müşterinin talep açması ve açılış kaydı (T0, BR-01)', 'KABUL',
    ARRAY[$$INSERT INTO service_request (device_id, fault_description, created_at)
            VALUES (10, 'Ekran titriyor.', '2026-12-09 10:00:00')$$],
    $$INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
      VALUES (currval(pg_get_serial_sequence('service_request', 'request_id')),
              NULL, 'OPENED', 10, '2026-12-09 10:00:00')$$);

-- ---------------------------------------------------------------------
-- E. Ek işlevler (FR-09 … FR-13)
-- ---------------------------------------------------------------------
-- FR-09 · Teknisyen yeniden atama (BR-12)
PERFORM pg_temp.dene('TC-09-01', 'Talep 7''nin teknisyen 3''ten 5''e gerekçeyle yeniden atanması', 'KABUL',
    ARRAY[$$UPDATE service_request SET technician_id = 5 WHERE request_id = 7$$],
    $$INSERT INTO assignment_history (request_id, old_technician_id, new_technician_id, changed_by, changed_at, reason)
      VALUES (7, 3, 5, 1, '2026-12-09 10:00:00', 'İş yükü dengeleme')$$);

PERFORM pg_temp.dene('TC-09-02', 'Atama kaydı yazılmadan yeniden atama — COMMIT denetimi (BR-12) — talep 7', 'RED',
    ARRAY[$$UPDATE service_request SET technician_id = 5 WHERE request_id = 7$$],
    $$SET CONSTRAINTS ALL IMMEDIATE$$);

PERFORM pg_temp.dene('TC-09-03', 'Teklif verilmiş talebi yeniden atama (BR-12) — talep 5 QUOTED', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE service_request SET technician_id = 4 WHERE request_id = 5$$);

PERFORM pg_temp.dene('TC-09-04', 'Yeniden atamayı teknisyenin kaydetmesi (BR-12, yalnızca servis görevlisi) — talep 7', 'RED',
    ARRAY[$$UPDATE service_request SET technician_id = 5 WHERE request_id = 7$$],
    $$INSERT INTO assignment_history (request_id, old_technician_id, new_technician_id, changed_by, changed_at, reason)
      VALUES (7, 3, 5, 3, '2026-12-09 10:00:00', 'Devir')$$);

PERFORM pg_temp.dene('TC-09-05', 'Gerekçesiz yeniden atama kaydı (CHECK reason) — talep 7', 'RED',
    ARRAY[$$UPDATE service_request SET technician_id = 5 WHERE request_id = 7$$],
    $$INSERT INTO assignment_history (request_id, old_technician_id, new_technician_id, changed_by, changed_at, reason)
      VALUES (7, 3, 5, 1, '2026-12-09 10:00:00', '  ')$$);

PERFORM pg_temp.dene('TC-09-06', 'Atama geçmişini tamamen boşaltma: TRUNCATE (BR-12, B-07)', 'RED',
    ARRAY[]::TEXT[],
    $$TRUNCATE assignment_history CASCADE$$);

-- FR-10 · Teklif revizyonu (BR-14)
PERFORM pg_temp.dene('TC-10-01', 'Talep 5 teklifinin revize edilmesi: sürüm 1 SUPERSEDED, sürüm 2 PENDING', 'KABUL',
    ARRAY[$$UPDATE quote SET status = 'SUPERSEDED', decided_at = '2026-12-09 10:00:00' WHERE request_id = 5 AND version = 1$$],
    $$INSERT INTO quote (request_id, version, created_by, amount, description, estimated_days, created_at)
      VALUES (5, 2, 3, 1500.00, 'Yalnızca batarya değişimi', 1, '2026-12-09 10:00:00')$$);

PERFORM pg_temp.dene('TC-10-02', 'Yeni sürüm verilmeden teklifi SUPERSEDED yapma — COMMIT denetimi (BR-14) — talep 5', 'RED',
    ARRAY[$$UPDATE quote SET status = 'SUPERSEDED', decided_at = '2026-12-09 10:00:00' WHERE request_id = 5 AND version = 1$$],
    $$SET CONSTRAINTS ALL IMMEDIATE$$);

PERFORM pg_temp.dene('TC-10-03', 'Talebe atanmamış teknisyenin revize teklif vermesi (BR-03) — talep 5, teknisyeni 3', 'RED',
    ARRAY[$$UPDATE quote SET status = 'SUPERSEDED', decided_at = '2026-12-09 10:00:00' WHERE request_id = 5 AND version = 1$$],
    $$INSERT INTO quote (request_id, version, created_by, amount, description, estimated_days, created_at)
      VALUES (5, 2, 4, 1500.00, 'Batarya değişimi', 1, '2026-12-09 10:00:00')$$);

PERFORM pg_temp.dene('TC-10-04', 'Bekleyen teklifin tutarını yerinde değiştirme (BR-14) — talep 5', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE quote SET amount = 1000.00 WHERE request_id = 5$$);

PERFORM pg_temp.dene('TC-10-05', 'Üçüncü sürümden sonra yeniden revizyon (BR-14, en fazla 3 sürüm) — talep 9', 'RED',
    ARRAY[$$UPDATE quote SET status = 'SUPERSEDED', decided_at = '2026-12-09 10:00:00' WHERE request_id = 9 AND version = 2$$,
          $$INSERT INTO quote (request_id, version, created_by, amount, description, estimated_days, created_at)
            VALUES (9, 3, 4, 1100.00, 'Panel değişimi, indirimli', 3, '2026-12-09 10:00:00')$$],
    $$UPDATE quote SET status = 'SUPERSEDED', decided_at = '2026-12-09 11:00:00' WHERE request_id = 9 AND version = 3$$);

-- FR-11 · Bildirimler
PERFORM pg_temp.dene('TC-11-01', 'T1 sonrası müşteriye ve teknisyene bildirim oluşması — talep 8', 'KABUL',
    ARRAY[$$UPDATE service_request SET technician_id = 5, status = 'ASSIGNED' WHERE request_id = 8$$,
          $$INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
            VALUES (8, 'OPENED', 'ASSIGNED', 1, '2026-12-09 10:00:00')$$],
    $$DO $n$ BEGIN
        IF (SELECT COUNT(*) FROM notification
             WHERE request_id = 8 AND created_at = '2026-12-09 10:00:00'
               AND ((user_id = 8 AND event = 'STATUS_CHANGED') OR (user_id = 5 AND event = 'ASSIGNED'))) <> 2 THEN
            RAISE EXCEPTION 'beklenen iki bildirim oluşmadı';
        END IF;
      END $n$
    $$);

PERFORM pg_temp.dene('TC-11-02', 'Bildirimin okundu olarak işaretlenmesi', 'KABUL',
    ARRAY[]::TEXT[],
    $$UPDATE notification SET read_at = '2026-12-09 10:00:00' WHERE notification_id = 1$$);

PERFORM pg_temp.dene('TC-11-03', 'Bildirim metnini değiştirme (FR-11)', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE notification SET message = 'Değiştirildi' WHERE notification_id = 1$$);

-- FR-12 · Ödeme (BR-13)
PERFORM pg_temp.dene('TC-12-01', 'Ödeme alınmadan teslim (BR-13) — talep 3 REPAIRED', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE service_request SET status = 'DELIVERED', delivered_at = '2026-12-09 10:00:00' WHERE request_id = 3$$);

PERFORM pg_temp.dene('TC-12-02', 'Kabul edilen tekliften farklı tutarda ödeme (BR-13) — talep 3, teklif 1.350 TL', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO payment (request_id, amount, method, received_by, paid_at)
      VALUES (3, 1000.00, 'CASH', 1, '2026-12-09 10:00:00')$$);

PERFORM pg_temp.dene('TC-12-03', 'Onarımı bitmemiş talep için ödeme (BR-13) — talep 4 IN_REPAIR', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO payment (request_id, amount, method, received_by, paid_at)
      VALUES (4, 950.00, 'CARD', 1, '2026-12-09 10:00:00')$$);

PERFORM pg_temp.dene('TC-12-04', 'Ödemeyi müşterinin kaydetmesi (BR-13, yalnızca servis görevlisi) — talep 3', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO payment (request_id, amount, method, received_by, paid_at)
      VALUES (3, 1350.00, 'CASH', 8, '2026-12-09 10:00:00')$$);

PERFORM pg_temp.dene('TC-12-05', 'Tanımsız ödeme yöntemi (CHECK method) — talep 3', 'RED',
    ARRAY[]::TEXT[],
    $$INSERT INTO payment (request_id, amount, method, received_by, paid_at)
      VALUES (3, 1350.00, 'CRYPTO', 1, '2026-12-09 10:00:00')$$);

PERFORM pg_temp.dene('TC-12-06', 'Ödeme kaydını silme (denetim izi)', 'RED',
    ARRAY[]::TEXT[],
    $$DELETE FROM payment WHERE request_id = 1$$);

PERFORM pg_temp.dene('TC-12-07', 'Ödeme tablosunu tamamen boşaltma: TRUNCATE (BR-13, B-07)', 'RED',
    ARRAY[]::TEXT[],
    $$TRUNCATE payment CASCADE$$);

-- FR-13 · Yönetici raporları
PERFORM pg_temp.dene('TC-13-01', 'İş yükü raporunun Sorgu 1 ile tutarlı olması (teknisyen 3: 3 açık talep)', 'KABUL',
    ARRAY[]::TEXT[],
    $$DO $n$ BEGIN
        IF (SELECT open_requests FROM v_technician_workload WHERE technician_id = 3) <> 3 THEN
            RAISE EXCEPTION 'iş yükü raporu hatalı';
        END IF;
      END $n$
    $$);

PERFORM pg_temp.dene('TC-13-02', 'Yöneticiye talep atanması (BR-02, MANAGER teknisyen değildir) — talep 8', 'RED',
    ARRAY[]::TEXT[],
    $$UPDATE service_request SET technician_id = 11, status = 'ASSIGNED' WHERE request_id = 8$$);

END;
$testler$;

-- ---------------------------------------------------------------------
-- Sonuç raporu
-- ---------------------------------------------------------------------
\pset footer off
SELECT test_no, sonuc, beklenen, gerceklesen, aciklama, mesaj
  FROM test_sonuclari
 ORDER BY sira;

SELECT COUNT(*) FILTER (WHERE sonuc = 'GEÇTİ') AS gecen,
       COUNT(*) FILTER (WHERE sonuc = 'KALDI') AS kalan,
       COUNT(*)                                AS toplam
  FROM test_sonuclari;
\pset footer on

ROLLBACK;
