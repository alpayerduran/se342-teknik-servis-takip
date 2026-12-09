-- =====================================================================
--  Teknik Servis ve Tamir Takip Sistemi — seed.sql
--  Amaç       : Örnek veri. schema.sql'den sonra çalıştırılır.
--               psql -U postgres -d servis_takip -v ON_ERROR_STOP=1 -f seed.sql
--  Kapsam     : * 8 durumun her birinde en az bir talep
--               * 3 teknisyen (biri açık işi olmayan: Sorgu 1 sınır durumu)
--               * PENDING, ACCEPTED ve REJECTED teklifler
--               * Her talep için açılıştan bugüne tam durum geçmişi
--               * Yeniden atama (talep 6: teknisyen 5 → 4, FR-09)
--               * Revize teklif (talep 9: sürüm 1 SUPERSEDED, sürüm 2 PENDING, FR-10)
--               * Teslim edilen taleplerin ödemesi (talep 1 ve 10, FR-12)
--               * Bildirimler trigger'larla kendiliğinden oluşur (FR-11)
--               * Bir servis yöneticisi (raporlar, FR-13)
--  Yöntem     : Veriler, uygulamanın yapacağı gibi geçiş geçiş girilir:
--               her durum değişikliği ve onun status_history kaydı aynı
--               transaction içindedir. Böylece schema.sql'deki tüm trigger'lar
--               seed verisi üzerinde de çalışmış olur.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Kullanıcılar
-- ---------------------------------------------------------------------
INSERT INTO app_user (user_id, full_name, email, phone, role, created_at) VALUES
    ( 1, 'Selin Aydın',   'selin.aydin@servis.example',   '0212 555 0101', 'SERVICE_AGENT', '2026-11-01 08:30:00'),
    ( 2, 'Murat Güneş',   'murat.gunes@servis.example',   '0212 555 0102', 'SERVICE_AGENT', '2026-11-01 08:30:00'),
    ( 3, 'Mert Kaya',     'mert.kaya@servis.example',     '0212 555 0201', 'TECHNICIAN',    '2026-11-01 08:30:00'),
    ( 4, 'Elif Demir',    'elif.demir@servis.example',    '0212 555 0202', 'TECHNICIAN',    '2026-11-01 08:30:00'),
    ( 5, 'Burak Şahin',   'burak.sahin@servis.example',   '0212 555 0203', 'TECHNICIAN',    '2026-11-01 08:30:00'),
    ( 6, 'Ayşe Yılmaz',   'ayse.yilmaz@mail.example',     '0532 111 2201', 'CUSTOMER',      '2026-11-03 10:12:00'),
    ( 7, 'Can Öztürk',    'can.ozturk@mail.example',      '0533 111 2202', 'CUSTOMER',      '2026-11-05 14:40:00'),
    ( 8, 'Zeynep Arslan', 'zeynep.arslan@mail.example',   NULL,            'CUSTOMER',      '2026-11-10 09:05:00'),
    ( 9, 'Emre Koç',      'emre.koc@mail.example',        '0535 111 2204', 'CUSTOMER',      '2026-11-18 16:20:00'),
    (10, 'Deniz Çelik',   'deniz.celik@mail.example',     '0536 111 2205', 'CUSTOMER',      '2026-11-25 11:00:00'),
    (11, 'Hakan Yıldız',  'hakan.yildiz@servis.example',  '0212 555 0001', 'MANAGER',       '2026-11-01 08:30:00');

-- ---------------------------------------------------------------------
-- 2. Cihazlar
-- ---------------------------------------------------------------------
INSERT INTO device (device_id, customer_id, device_type, brand, model, serial_no) VALUES
    ( 1,  6, 'Dizüstü bilgisayar', 'Lenovo',  'ThinkPad E14',     'LNV-E14-88213'),
    ( 2,  7, 'Akıllı telefon',     'Samsung', 'Galaxy S23',       'SMS-S23-40217'),
    ( 3,  8, 'Tablet',             'Apple',   'iPad Air 5',       'APL-IPA-77310'),
    ( 4,  9, 'Dizüstü bilgisayar', 'HP',      'Pavilion 15',      'HP-PAV-15092'),
    ( 5, 10, 'Akıllı telefon',     'Xiaomi',  'Redmi Note 13',    'XMI-RN13-5521'),
    ( 6,  6, 'Akıllı telefon',     'Apple',   'iPhone 13',        'APL-IP13-66104'),
    ( 7,  7, 'Oyun konsolu',       'Sony',    'PlayStation 5',    'SNY-PS5-30118'),
    ( 8,  8, 'Dizüstü bilgisayar', 'Asus',    'VivoBook 15',      'ASU-VB15-90442'),
    ( 9,  9, 'Akıllı saat',        'Huawei',  'Watch GT 4',       'HUA-GT4-12007'),
    (10, 10, 'Tablet',             'Samsung', 'Galaxy Tab S9',    'SMS-TS9-71530');

-- ---------------------------------------------------------------------
-- 3. Talepler ve süreç adımları
--    Her blok bir kullanıcı işlemidir (Sequence diyagramındaki mesajlar).
-- ---------------------------------------------------------------------


-- Talep 1 — hedef durum: DELIVERED
BEGIN;
INSERT INTO service_request (request_id, device_id, fault_description, created_at)
    VALUES (1, 1, 'Açılışta siyah ekran, şarj ışığı yanıyor.', '2026-11-12 09:10:00');
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (1, NULL, 'OPENED', 6, '2026-11-12 09:10:00');
COMMIT;
BEGIN;
UPDATE service_request SET technician_id = 3, status = 'ASSIGNED' WHERE request_id = 1;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (1, 'OPENED', 'ASSIGNED', 1, '2026-11-12 10:00:00');
COMMIT;
BEGIN;
UPDATE service_request SET status = 'IN_INSPECTION' WHERE request_id = 1;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (1, 'ASSIGNED', 'IN_INSPECTION', 3, '2026-11-12 13:30:00');
COMMIT;
BEGIN;
INSERT INTO quote (quote_id, request_id, version, created_by, amount, description, estimated_days, created_at)
    VALUES (1, 1, 1, 3, 2450.00, 'Anakart güç entegresi değişimi', 3, '2026-11-12 16:45:00');
UPDATE service_request SET status = 'QUOTED' WHERE request_id = 1;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (1, 'IN_INSPECTION', 'QUOTED', 3, '2026-11-12 16:45:00');
COMMIT;
BEGIN;
UPDATE quote SET status = 'ACCEPTED', decided_at = '2026-11-13 09:20:00' WHERE request_id = 1 AND status = 'PENDING';
UPDATE service_request SET status = 'IN_REPAIR' WHERE request_id = 1;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (1, 'QUOTED', 'IN_REPAIR', 6, '2026-11-13 09:20:00');
COMMIT;
BEGIN;
UPDATE service_request SET status = 'REPAIRED' WHERE request_id = 1;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (1, 'IN_REPAIR', 'REPAIRED', 3, '2026-11-15 17:00:00');
COMMIT;
-- Ödeme (FR-12): kabul edilen teklif tutarında, teslimden önce
INSERT INTO payment (request_id, amount, method, received_by, paid_at)
    VALUES (1, 2450.00, 'CARD', 1, '2026-11-16 11:00:00');
BEGIN;
UPDATE service_request SET status = 'DELIVERED', delivered_at = '2026-11-16 11:15:00' WHERE request_id = 1;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (1, 'REPAIRED', 'DELIVERED', 1, '2026-11-16 11:15:00');
COMMIT;

-- Talep 2 — hedef durum: CLOSED_REJECTED
BEGIN;
INSERT INTO service_request (request_id, device_id, fault_description, created_at)
    VALUES (2, 2, 'Ekran kırık, dokunmatik çalışmıyor.', '2026-11-14 11:05:00');
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (2, NULL, 'OPENED', 7, '2026-11-14 11:05:00');
COMMIT;
BEGIN;
UPDATE service_request SET technician_id = 4, status = 'ASSIGNED' WHERE request_id = 2;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (2, 'OPENED', 'ASSIGNED', 2, '2026-11-14 11:40:00');
COMMIT;
BEGIN;
UPDATE service_request SET status = 'IN_INSPECTION' WHERE request_id = 2;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (2, 'ASSIGNED', 'IN_INSPECTION', 4, '2026-11-14 15:00:00');
COMMIT;
BEGIN;
INSERT INTO quote (quote_id, request_id, version, created_by, amount, description, estimated_days, created_at)
    VALUES (2, 2, 1, 4, 6800.00, 'Orijinal ekran paneli değişimi', 2, '2026-11-14 16:30:00');
UPDATE service_request SET status = 'QUOTED' WHERE request_id = 2;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (2, 'IN_INSPECTION', 'QUOTED', 4, '2026-11-14 16:30:00');
COMMIT;
BEGIN;
UPDATE quote SET status = 'REJECTED', decided_at = '2026-11-15 10:05:00' WHERE request_id = 2 AND status = 'PENDING';
UPDATE service_request SET status = 'CLOSED_REJECTED' WHERE request_id = 2;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (2, 'QUOTED', 'CLOSED_REJECTED', 7, '2026-11-15 10:05:00');
COMMIT;

-- Talep 3 — hedef durum: REPAIRED
BEGIN;
INSERT INTO service_request (request_id, device_id, fault_description, created_at)
    VALUES (3, 3, 'Şarj olmuyor, şarj soketi gevşek.', '2026-11-26 10:00:00');
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (3, NULL, 'OPENED', 8, '2026-11-26 10:00:00');
COMMIT;
BEGIN;
UPDATE service_request SET technician_id = 3, status = 'ASSIGNED' WHERE request_id = 3;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (3, 'OPENED', 'ASSIGNED', 1, '2026-11-26 10:30:00');
COMMIT;
BEGIN;
UPDATE service_request SET status = 'IN_INSPECTION' WHERE request_id = 3;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (3, 'ASSIGNED', 'IN_INSPECTION', 3, '2026-11-26 14:00:00');
COMMIT;
BEGIN;
INSERT INTO quote (quote_id, request_id, version, created_by, amount, description, estimated_days, created_at)
    VALUES (3, 3, 1, 3, 1350.00, 'USB-C şarj soketi değişimi', 2, '2026-11-26 17:10:00');
UPDATE service_request SET status = 'QUOTED' WHERE request_id = 3;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (3, 'IN_INSPECTION', 'QUOTED', 3, '2026-11-26 17:10:00');
COMMIT;
BEGIN;
UPDATE quote SET status = 'ACCEPTED', decided_at = '2026-11-27 09:00:00' WHERE request_id = 3 AND status = 'PENDING';
UPDATE service_request SET status = 'IN_REPAIR' WHERE request_id = 3;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (3, 'QUOTED', 'IN_REPAIR', 8, '2026-11-27 09:00:00');
COMMIT;
BEGIN;
UPDATE service_request SET status = 'REPAIRED' WHERE request_id = 3;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (3, 'IN_REPAIR', 'REPAIRED', 3, '2026-11-28 16:20:00');
COMMIT;

-- Talep 4 — hedef durum: IN_REPAIR
BEGIN;
INSERT INTO service_request (request_id, device_id, fault_description, created_at)
    VALUES (4, 4, 'Fan çok ses yapıyor, cihaz aşırı ısınıyor.', '2026-12-01 09:45:00');
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (4, NULL, 'OPENED', 9, '2026-12-01 09:45:00');
COMMIT;
BEGIN;
UPDATE service_request SET technician_id = 4, status = 'ASSIGNED' WHERE request_id = 4;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (4, 'OPENED', 'ASSIGNED', 2, '2026-12-01 10:10:00');
COMMIT;
BEGIN;
UPDATE service_request SET status = 'IN_INSPECTION' WHERE request_id = 4;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (4, 'ASSIGNED', 'IN_INSPECTION', 4, '2026-12-01 13:00:00');
COMMIT;
BEGIN;
INSERT INTO quote (quote_id, request_id, version, created_by, amount, description, estimated_days, created_at)
    VALUES (4, 4, 1, 4, 950.00, 'Fan değişimi ve termal macun yenileme', 2, '2026-12-01 15:30:00');
UPDATE service_request SET status = 'QUOTED' WHERE request_id = 4;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (4, 'IN_INSPECTION', 'QUOTED', 4, '2026-12-01 15:30:00');
COMMIT;
BEGIN;
UPDATE quote SET status = 'ACCEPTED', decided_at = '2026-12-02 08:50:00' WHERE request_id = 4 AND status = 'PENDING';
UPDATE service_request SET status = 'IN_REPAIR' WHERE request_id = 4;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (4, 'QUOTED', 'IN_REPAIR', 9, '2026-12-02 08:50:00');
COMMIT;

-- Talep 5 — hedef durum: QUOTED
BEGIN;
INSERT INTO service_request (request_id, device_id, fault_description, created_at)
    VALUES (5, 5, 'Telefon sürekli yeniden başlıyor.', '2026-12-04 14:20:00');
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (5, NULL, 'OPENED', 10, '2026-12-04 14:20:00');
COMMIT;
BEGIN;
UPDATE service_request SET technician_id = 3, status = 'ASSIGNED' WHERE request_id = 5;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (5, 'OPENED', 'ASSIGNED', 1, '2026-12-04 15:00:00');
COMMIT;
BEGIN;
UPDATE service_request SET status = 'IN_INSPECTION' WHERE request_id = 5;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (5, 'ASSIGNED', 'IN_INSPECTION', 3, '2026-12-05 09:30:00');
COMMIT;
BEGIN;
INSERT INTO quote (quote_id, request_id, version, created_by, amount, description, estimated_days, created_at)
    VALUES (5, 5, 1, 3, 1800.00, 'Batarya değişimi ve yazılım yenileme', 1, '2026-12-05 12:00:00');
UPDATE service_request SET status = 'QUOTED' WHERE request_id = 5;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (5, 'IN_INSPECTION', 'QUOTED', 3, '2026-12-05 12:00:00');
COMMIT;

-- Talep 6 — hedef durum: IN_INSPECTION
BEGIN;
INSERT INTO service_request (request_id, device_id, fault_description, created_at)
    VALUES (6, 6, 'Hoparlörden ses gelmiyor.', '2026-12-06 10:30:00');
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (6, NULL, 'OPENED', 6, '2026-12-06 10:30:00');
COMMIT;
BEGIN;
UPDATE service_request SET technician_id = 5, status = 'ASSIGNED' WHERE request_id = 6;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (6, 'OPENED', 'ASSIGNED', 1, '2026-12-06 11:00:00');
COMMIT;
-- Yeniden atama (FR-09): durum değişmez, kayıt assignment_history'ye yazılır
BEGIN;
UPDATE service_request SET technician_id = 4 WHERE request_id = 6;
INSERT INTO assignment_history (request_id, old_technician_id, new_technician_id, changed_by, changed_at, reason)
    VALUES (6, 5, 4, 1, '2026-12-06 14:00:00', 'Burak Şahin izinli; iş Elif Demir''e devredildi');
COMMIT;
BEGIN;
UPDATE service_request SET status = 'IN_INSPECTION' WHERE request_id = 6;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (6, 'ASSIGNED', 'IN_INSPECTION', 4, '2026-12-07 09:15:00');
COMMIT;

-- Talep 7 — hedef durum: ASSIGNED
BEGIN;
INSERT INTO service_request (request_id, device_id, fault_description, created_at)
    VALUES (7, 7, 'Disk okumuyor, disk sıkışıyor.', '2026-12-07 16:00:00');
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (7, NULL, 'OPENED', 7, '2026-12-07 16:00:00');
COMMIT;
BEGIN;
UPDATE service_request SET technician_id = 3, status = 'ASSIGNED' WHERE request_id = 7;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (7, 'OPENED', 'ASSIGNED', 2, '2026-12-08 09:05:00');
COMMIT;

-- Talep 8 — hedef durum: OPENED
BEGIN;
INSERT INTO service_request (request_id, device_id, fault_description, created_at)
    VALUES (8, 8, 'Klavyede bazı tuşlar çalışmıyor.', '2026-12-08 13:40:00');
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (8, NULL, 'OPENED', 8, '2026-12-08 13:40:00');
COMMIT;

-- Talep 9 — hedef durum: QUOTED
BEGIN;
INSERT INTO service_request (request_id, device_id, fault_description, created_at)
    VALUES (9, 9, 'Ekran dokunmaya yanıt vermiyor.', '2026-12-02 11:00:00');
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (9, NULL, 'OPENED', 9, '2026-12-02 11:00:00');
COMMIT;
BEGIN;
UPDATE service_request SET technician_id = 4, status = 'ASSIGNED' WHERE request_id = 9;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (9, 'OPENED', 'ASSIGNED', 1, '2026-12-02 11:30:00');
COMMIT;
BEGIN;
UPDATE service_request SET status = 'IN_INSPECTION' WHERE request_id = 9;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (9, 'ASSIGNED', 'IN_INSPECTION', 4, '2026-12-02 15:00:00');
COMMIT;
BEGIN;
INSERT INTO quote (quote_id, request_id, version, created_by, amount, description, estimated_days, created_at)
    VALUES (9, 9, 1, 4, 1500.00, 'Dokunmatik panel ve ön cam değişimi', 3, '2026-12-03 10:00:00');
UPDATE service_request SET status = 'QUOTED' WHERE request_id = 9;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (9, 'IN_INSPECTION', 'QUOTED', 4, '2026-12-03 10:00:00');
COMMIT;
-- Teklif revizyonu (FR-10): eski sürüm SUPERSEDED, yeni sürüm PENDING; talep QUOTED kalır
BEGIN;
UPDATE quote SET status = 'SUPERSEDED', decided_at = '2026-12-04 09:00:00' WHERE request_id = 9 AND version = 1;
INSERT INTO quote (quote_id, request_id, version, created_by, amount, description, estimated_days, created_at)
    VALUES (11, 9, 2, 4, 1200.00, 'Yalnızca dokunmatik panel değişimi (ön cam sağlam)', 3, '2026-12-04 09:00:00');
COMMIT;

-- Talep 10 — hedef durum: DELIVERED
BEGIN;
INSERT INTO service_request (request_id, device_id, fault_description, created_at)
    VALUES (10, 10, 'Wi-Fi bağlantısı sık kopuyor.', '2026-11-20 09:00:00');
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (10, NULL, 'OPENED', 10, '2026-11-20 09:00:00');
COMMIT;
BEGIN;
UPDATE service_request SET technician_id = 4, status = 'ASSIGNED' WHERE request_id = 10;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (10, 'OPENED', 'ASSIGNED', 2, '2026-11-20 09:30:00');
COMMIT;
BEGIN;
UPDATE service_request SET status = 'IN_INSPECTION' WHERE request_id = 10;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (10, 'ASSIGNED', 'IN_INSPECTION', 4, '2026-11-20 13:00:00');
COMMIT;
BEGIN;
INSERT INTO quote (quote_id, request_id, version, created_by, amount, description, estimated_days, created_at)
    VALUES (10, 10, 1, 4, 700.00, 'Wi-Fi anten kablosu değişimi', 1, '2026-11-20 15:00:00');
UPDATE service_request SET status = 'QUOTED' WHERE request_id = 10;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (10, 'IN_INSPECTION', 'QUOTED', 4, '2026-11-20 15:00:00');
COMMIT;
BEGIN;
UPDATE quote SET status = 'ACCEPTED', decided_at = '2026-11-20 17:30:00' WHERE request_id = 10 AND status = 'PENDING';
UPDATE service_request SET status = 'IN_REPAIR' WHERE request_id = 10;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (10, 'QUOTED', 'IN_REPAIR', 10, '2026-11-20 17:30:00');
COMMIT;
BEGIN;
UPDATE service_request SET status = 'REPAIRED' WHERE request_id = 10;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (10, 'IN_REPAIR', 'REPAIRED', 4, '2026-11-21 15:00:00');
COMMIT;
-- Ödeme (FR-12): kabul edilen teklif tutarında, teslimden önce
INSERT INTO payment (request_id, amount, method, received_by, paid_at)
    VALUES (10, 700.00, 'CASH', 2, '2026-11-22 09:50:00');
BEGIN;
UPDATE service_request SET status = 'DELIVERED', delivered_at = '2026-11-22 10:00:00' WHERE request_id = 10;
INSERT INTO status_history (request_id, old_status, new_status, changed_by, changed_at)
    VALUES (10, 'REPAIRED', 'DELIVERED', 2, '2026-11-22 10:00:00');
COMMIT;

-- ---------------------------------------------------------------------
-- 4. Kimlik (IDENTITY) sayaçlarını örnek verideki en büyük değere taşı;
--    yeni kayıtlar 11, 12, ... numaralarıyla devam eder.
-- ---------------------------------------------------------------------
SELECT setval(pg_get_serial_sequence('app_user',        'user_id'),    (SELECT max(user_id)    FROM app_user));
SELECT setval(pg_get_serial_sequence('device',          'device_id'),  (SELECT max(device_id)  FROM device));
SELECT setval(pg_get_serial_sequence('service_request', 'request_id'), (SELECT max(request_id) FROM service_request));
SELECT setval(pg_get_serial_sequence('quote',           'quote_id'),   (SELECT max(quote_id)   FROM quote));
SELECT setval(pg_get_serial_sequence('status_history',  'history_id'), (SELECT max(history_id) FROM status_history));
SELECT setval(pg_get_serial_sequence('assignment_history', 'assignment_id'), (SELECT max(assignment_id) FROM assignment_history));
SELECT setval(pg_get_serial_sequence('payment',         'payment_id'), (SELECT max(payment_id) FROM payment));
