-- =====================================================================
--  Teknik Servis ve Tamir Takip Sistemi — queries.sql
--  Veritabanı        : PostgreSQL
--  Çalıştırma sırası : schema.sql → seed.sql → queries.sql
--               psql -U postgres -d servis_takip -f queries.sql
--  "Açık talep" (BR-11): durumu DELIVERED veya CLOSED_REJECTED OLMAYAN talep.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Sorgu 1 — Seçilen teknisyene atanmış açık talepler (FR-08 a, UC-09)
-- Parametre: params.technician_id (örnek: 3 = Mert Kaya)
-- Sıralama : açılış tarihine göre eskiden yeniye
-- ---------------------------------------------------------------------
WITH params AS (SELECT 3 AS technician_id)
SELECT r.request_id                          AS talep_no,
       c.full_name                           AS musteri,
       d.brand || ' ' || d.model             AS cihaz,
       r.status                              AS durum,
       r.created_at                          AS acilis_tarihi
  FROM service_request r
  JOIN params   p ON r.technician_id = p.technician_id
  JOIN device   d ON d.device_id     = r.device_id
  JOIN app_user c ON c.user_id       = d.customer_id
 WHERE r.status NOT IN ('DELIVERED', 'CLOSED_REJECTED')
 ORDER BY r.created_at, r.request_id;

-- ---------------------------------------------------------------------
-- Sorgu 1 — sınır durumu: açık işi olmayan teknisyen (5 = Burak Şahin)
-- Beklenen: boş sonuç, hata yok (FR-08 S2)
-- ---------------------------------------------------------------------
WITH params AS (SELECT 5 AS technician_id)
SELECT r.request_id AS talep_no, r.status AS durum, r.created_at AS acilis_tarihi
  FROM service_request r
  JOIN params p ON r.technician_id = p.technician_id
 WHERE r.status NOT IN ('DELIVERED', 'CLOSED_REJECTED')
 ORDER BY r.created_at, r.request_id;

-- ---------------------------------------------------------------------
-- Sorgu 2 — Müşteri kararı bekleyen (PENDING) teklifler (FR-08 b, UC-10)
-- Sıralama : en eski teklif önce
-- ---------------------------------------------------------------------
SELECT q.request_id                                  AS talep_no,
       c.full_name                                   AS musteri,
       t.full_name                                   AS teknisyen,
       to_char(q.amount, 'FM999G999G990D00') || ' TL' AS tutar,
       q.estimated_days                              AS tahmini_gun,
       q.created_at                                  AS teklif_tarihi
  FROM quote q
  JOIN service_request r ON r.request_id = q.request_id
  JOIN device          d ON d.device_id  = r.device_id
  JOIN app_user        c ON c.user_id    = d.customer_id
  JOIN app_user        t ON t.user_id    = r.technician_id
 WHERE q.status = 'PENDING'
 ORDER BY q.created_at, q.quote_id;

-- ---------------------------------------------------------------------
-- Sorgu 3 — Bir talebin kronolojik durum geçmişi (FR-07, UC-08)
-- Parametre: params.request_id (örnek: 1 — açılıştan teslime tüm süreç)
-- ---------------------------------------------------------------------
WITH params AS (SELECT 1 AS request_id)
SELECT h.history_id                          AS kayit_no,
       COALESCE(h.old_status, '—')           AS onceki_durum,
       h.new_status                          AS yeni_durum,
       u.full_name                           AS degistiren,
       u.role                                AS rol,
       h.changed_at                          AS zaman
  FROM status_history h
  JOIN params   p ON h.request_id = p.request_id
  JOIN app_user u ON u.user_id    = h.changed_by
 ORDER BY h.changed_at, h.history_id;

-- ---------------------------------------------------------------------
-- Sorgu 4 — Yeniden atama geçmişi (FR-09, UC-13)
-- Parametre: params.request_id (örnek: 6 — teknisyen 5'ten 4'e devredildi)
-- ---------------------------------------------------------------------
WITH params AS (SELECT 6 AS request_id)
SELECT a.request_id   AS talep_no,
       o.full_name    AS onceki_teknisyen,
       n.full_name    AS yeni_teknisyen,
       g.full_name    AS degistiren,
       a.reason       AS gerekce,
       a.changed_at   AS zaman
  FROM assignment_history a
  JOIN params   p ON a.request_id = p.request_id
  JOIN app_user o ON o.user_id = a.old_technician_id
  JOIN app_user n ON n.user_id = a.new_technician_id
  JOIN app_user g ON g.user_id = a.changed_by
 ORDER BY a.changed_at, a.assignment_id;

-- ---------------------------------------------------------------------
-- Sorgu 5 — Bir talebin teklif sürümleri (FR-10, UC-14)
-- Parametre: params.request_id (örnek: 9 — sürüm 1 revize edildi)
-- ---------------------------------------------------------------------
WITH params AS (SELECT 9 AS request_id)
SELECT q.request_id      AS talep_no,
       q.version         AS surum,
       q.status          AS durum,
       q.amount          AS tutar,
       q.description     AS aciklama,
       q.created_at      AS verilis,
       q.decided_at      AS karar_veya_kapanma
  FROM quote q
  JOIN params p ON q.request_id = p.request_id
 ORDER BY q.version;

-- ---------------------------------------------------------------------
-- Sorgu 6 — Kullanıcının okunmamış bildirimleri (FR-11, UC-15)
-- Parametre: params.user_id (örnek: 10 = Deniz Çelik)
-- ---------------------------------------------------------------------
WITH params AS (SELECT 10 AS user_id)
SELECT n.notification_id AS bildirim_no,
       n.request_id      AS talep_no,
       n.event           AS olay,
       n.message         AS mesaj,
       n.created_at      AS zaman
  FROM notification n
  JOIN params p ON n.user_id = p.user_id
 WHERE n.read_at IS NULL
 ORDER BY n.created_at DESC, n.notification_id DESC;

-- ---------------------------------------------------------------------
-- Sorgu 7 — Ödemesi bekleyen ve alınmış talepler (FR-12, UC-16)
-- ---------------------------------------------------------------------
SELECT r.request_id                          AS talep_no,
       r.status                              AS durum,
       q.amount                              AS kabul_edilen_tutar,
       COALESCE(p.method, '—')               AS odeme_yontemi,
       p.paid_at                             AS odeme_zamani,
       CASE WHEN p.payment_id IS NULL THEN 'BEKLİYOR' ELSE 'ALINDI' END AS odeme_durumu
  FROM service_request r
  JOIN quote q        ON q.request_id = r.request_id AND q.status = 'ACCEPTED'
  LEFT JOIN payment p ON p.request_id = r.request_id
 WHERE r.status IN ('REPAIRED', 'DELIVERED')
 ORDER BY r.request_id;

-- ---------------------------------------------------------------------
-- Sorgu 8–11 — Yönetici raporları (FR-13, UC-17)
-- ---------------------------------------------------------------------
-- Sorgu 8: teknisyen iş yükü
SELECT * FROM v_technician_workload ORDER BY open_requests DESC, technician_id;

-- Sorgu 9: teslim süresi ve onarım süresi (saat)
SELECT * FROM v_repair_duration ORDER BY technician_id;

-- Sorgu 10: teklif istatistikleri
SELECT * FROM v_quote_statistics;

-- Sorgu 11: tahsilat özeti
SELECT * FROM v_payment_summary ORDER BY month, method;

-- ---------------------------------------------------------------------
-- Kontrol sorgusu — NFR-03 denetlenebilirlik
-- Her talep için: geçmiş kayıt sayısı = geçiş sayısı + 1, zincir kopuk değil,
-- son kayıt talebin güncel durumuna eşit. Beklenen: tüm satırlarda 'UYGUN'.
-- ---------------------------------------------------------------------
WITH ordered AS (
    SELECT h.*,
           LAG(h.new_status) OVER (PARTITION BY h.request_id
                                   ORDER BY h.changed_at, h.history_id) AS prev_new,
           ROW_NUMBER()      OVER (PARTITION BY h.request_id
                                   ORDER BY h.changed_at DESC, h.history_id DESC) AS rn_desc
      FROM status_history h
)
SELECT r.request_id                                                  AS talep_no,
       r.status                                                      AS guncel_durum,
       COUNT(o.history_id)                                           AS gecmis_kayit,
       COUNT(*) FILTER (WHERE o.old_status IS NOT NULL)              AS gecis_sayisi,
       CASE WHEN COUNT(*) FILTER (WHERE o.old_status IS NULL) = 1
             AND COUNT(*) FILTER (WHERE o.old_status IS DISTINCT FROM o.prev_new) = 0
             AND MAX(o.new_status) FILTER (WHERE o.rn_desc = 1) = r.status
            THEN 'UYGUN' ELSE 'HATALI' END                           AS sonuc
  FROM service_request r
  LEFT JOIN ordered o ON o.request_id = r.request_id
 GROUP BY r.request_id, r.status
 ORDER BY r.request_id;

-- ---------------------------------------------------------------------
-- NFR-02 — Sorgu planları
-- Örnek veride yalnızca 10 talep olduğundan PostgreSQL tablonun tamamını
-- okumayı (Seq Scan) daha ucuz bulur. İndekslerin Sorgu 1 ve 2 tarafından
-- kullanılabildiğini göstermek için bu oturumda sıralı tarama kapatılır.
-- 10.000 talepli gerçek ölçüm: tests/performance_test.sql
-- ---------------------------------------------------------------------
SET enable_seqscan = off;

-- NFR-02 — Sorgu 1 planı (beklenen: idx_request_technician_status)
EXPLAIN (COSTS OFF)
SELECT r.request_id, r.status, r.created_at
  FROM service_request r
 WHERE r.technician_id = 3 AND r.status NOT IN ('DELIVERED', 'CLOSED_REJECTED');

-- NFR-02 — Sorgu 2 planı (beklenen: idx_quote_status_created)
EXPLAIN (COSTS OFF)
SELECT q.request_id, q.amount, q.created_at
  FROM quote q
 WHERE q.status = 'PENDING'
 ORDER BY q.created_at;

RESET enable_seqscan;
