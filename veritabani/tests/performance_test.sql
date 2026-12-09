-- =====================================================================
--  Teknik Servis ve Tamir Takip Sistemi — tests/performance_test.sql
--  Veritabanı : PostgreSQL
--  Amaç       : NFR-02 ölçütü — 10.000 servis talebi ve 50 teknisyen içeren
--               veritabanında FR-08 (a) Sorgu 1 ve (b) Sorgu 2 her biri
--               1 saniyenin altında çalışmalı ve sorgu planı indeks kullanmalıdır.
--  Ön koşul   : schema.sql ve seed.sql yüklü.
--  Çalıştırma : psql -U postgres -d servis_takip -f tests/performance_test.sql
--  Yalıtım    : Her şey tek bir transaction içindedir ve sonunda ROLLBACK
--               edilir; veritabanı değişmez.
--  Not        : Sentetik yük verisini hızlı yüklemek için kullanıcı
--               trigger'ları YALNIZCA bu transaction içinde kapatılır;
--               ROLLBACK ile kendiliğinden geri açılır. Ölçülen sorgular
--               trigger çalıştırmaz.
-- =====================================================================

BEGIN;

ALTER TABLE device          DISABLE TRIGGER USER;
ALTER TABLE service_request DISABLE TRIGGER USER;
ALTER TABLE quote           DISABLE TRIGGER USER;

-- 50 teknisyen, 2.000 müşteri, 10.000 cihaz
INSERT INTO app_user (user_id, full_name, email, role)
SELECT 1000 + g, 'Yük Teknisyen ' || g, 'yuk.tek' || g || '@servis.example', 'TECHNICIAN'
  FROM generate_series(1, 50) g;

INSERT INTO app_user (user_id, full_name, email, role)
SELECT 2000 + g, 'Yük Müşteri ' || g, 'yuk.mus' || g || '@mail.example', 'CUSTOMER'
  FROM generate_series(1, 2000) g;

INSERT INTO device (device_id, customer_id, device_type, brand, model, serial_no)
SELECT 1000 + g, 2000 + (g % 2000) + 1, 'Akıllı telefon', 'Marka', 'Model ' || (g % 40), 'YUK-' || g
  FROM generate_series(1, 10000) g;

-- 10.000 talep: durumlar sırayla dağıtılır (her durumdan 1.250 talep)
INSERT INTO service_request (request_id, device_id, technician_id, fault_description,
                             status, created_at, delivered_at)
SELECT 1000 + g,
       1000 + g,
       CASE WHEN s.status = 'OPENED' THEN NULL ELSE 1000 + (g % 50) + 1 END,
       'Yük testi arızası ' || g,
       s.status,
       TIMESTAMP '2026-01-01' + g * INTERVAL '30 minutes',
       CASE WHEN s.status = 'DELIVERED'
            THEN TIMESTAMP '2026-01-01' + g * INTERVAL '30 minutes' + INTERVAL '3 days' END
  FROM generate_series(1, 10000) g
  JOIN LATERAL (SELECT (ARRAY['OPENED', 'ASSIGNED', 'IN_INSPECTION', 'QUOTED',
                              'IN_REPAIR', 'REPAIRED', 'DELIVERED', 'CLOSED_REJECTED'])[(g % 8) + 1]
                       AS status) s ON TRUE;

-- Teklifler: QUOTED → PENDING, onarıma geçmiş olanlar → ACCEPTED, reddedilenler → REJECTED
INSERT INTO quote (request_id, created_by, amount, description, estimated_days, status, created_at, decided_at)
SELECT r.request_id,
       r.technician_id,
       500 + (r.request_id % 20) * 100,
       'Yük testi teklifi',
       1 + r.request_id % 5,
       CASE r.status WHEN 'QUOTED' THEN 'PENDING'
                     WHEN 'CLOSED_REJECTED' THEN 'REJECTED'
                     ELSE 'ACCEPTED' END,
       r.created_at + INTERVAL '1 day',
       CASE WHEN r.status = 'QUOTED' THEN NULL ELSE r.created_at + INTERVAL '2 days' END
  FROM service_request r
 WHERE r.request_id > 1000
   AND r.status IN ('QUOTED', 'IN_REPAIR', 'REPAIRED', 'DELIVERED', 'CLOSED_REJECTED');

ANALYZE app_user;
ANALYZE device;
ANALYZE service_request;
ANALYZE quote;

-- Veri hacmi
SELECT (SELECT COUNT(*) FROM service_request)                       AS talep,
       (SELECT COUNT(*) FROM app_user WHERE role = 'TECHNICIAN')     AS teknisyen,
       (SELECT COUNT(*) FROM quote)                                  AS teklif,
       (SELECT COUNT(*) FROM quote WHERE status = 'PENDING')         AS bekleyen_teklif;

-- S2: Sorgu planları (EXPLAIN ANALYZE) — beklenen: indeks taraması
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY ON)
SELECT r.request_id, c.full_name, d.brand || ' ' || d.model, r.status, r.created_at
  FROM service_request r
  JOIN device   d ON d.device_id = r.device_id
  JOIN app_user c ON c.user_id   = d.customer_id
 WHERE r.technician_id = 1001
   AND r.status NOT IN ('DELIVERED', 'CLOSED_REJECTED')
 ORDER BY r.created_at, r.request_id;

EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY ON)
SELECT q.request_id, c.full_name, t.full_name, q.amount, q.created_at
  FROM quote q
  JOIN service_request r ON r.request_id = q.request_id
  JOIN device          d ON d.device_id  = r.device_id
  JOIN app_user        c ON c.user_id    = d.customer_id
  JOIN app_user        t ON t.user_id    = r.technician_id
 WHERE q.status = 'PENDING'
 ORDER BY q.created_at, q.quote_id;

-- S1: Her sorgu 5 kez çalıştırılır; her çalışmanın süresi ölçülür.
CREATE TEMP TABLE olcum (sorgu TEXT, calisma INT, sure_ms NUMERIC(10,3)) ON COMMIT DROP;

DO $$
DECLARE
    t0 TIMESTAMPTZ;
    n  INT;
BEGIN
    FOR i IN 1..5 LOOP
        t0 := clock_timestamp();
        SELECT COUNT(*) INTO n FROM (
            SELECT r.request_id, c.full_name, d.brand || ' ' || d.model, r.status, r.created_at
              FROM service_request r
              JOIN device   d ON d.device_id = r.device_id
              JOIN app_user c ON c.user_id   = d.customer_id
             WHERE r.technician_id = 1001
               AND r.status NOT IN ('DELIVERED', 'CLOSED_REJECTED')
             ORDER BY r.created_at, r.request_id) x;
        INSERT INTO olcum VALUES ('Sorgu 1 (açık talepler)', i,
               EXTRACT(EPOCH FROM clock_timestamp() - t0) * 1000);

        t0 := clock_timestamp();
        SELECT COUNT(*) INTO n FROM (
            SELECT q.request_id, c.full_name, t.full_name, q.amount, q.created_at
              FROM quote q
              JOIN service_request r ON r.request_id = q.request_id
              JOIN device          d ON d.device_id  = r.device_id
              JOIN app_user        c ON c.user_id    = d.customer_id
              JOIN app_user        t ON t.user_id    = r.technician_id
             WHERE q.status = 'PENDING'
             ORDER BY q.created_at, q.quote_id) x;
        INSERT INTO olcum VALUES ('Sorgu 2 (bekleyen teklifler)', i,
               EXTRACT(EPOCH FROM clock_timestamp() - t0) * 1000);
    END LOOP;
END;
$$;

SELECT sorgu,
       COUNT(*)                                        AS calisma_sayisi,
       MIN(sure_ms)                                    AS en_kisa_ms,
       MAX(sure_ms)                                    AS en_uzun_ms,
       ROUND(AVG(sure_ms), 3)                          AS ortalama_ms,
       CASE WHEN MAX(sure_ms) < 1000 THEN 'UYGUN (< 1 sn)'
            ELSE 'HATALI (>= 1 sn)' END                AS nfr_02_sonuc
  FROM olcum
 GROUP BY sorgu
 ORDER BY sorgu;

ROLLBACK;
