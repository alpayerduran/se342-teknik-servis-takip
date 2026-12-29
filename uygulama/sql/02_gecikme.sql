-- Gecikme uyarısı (FR-14, FR-15). Uyarı saklanmaz; her çağrıda güncel veriden hesaplanır (BR-15).
-- p_simdi yalnızca sınır değer testlerinde verilir; uygulama varsayılanı (şimdi) kullanır.

-- FR-15: teklifin karar için bekleyebileceği gün sayısı. Tek tanım yeridir; ekrandaki yazı da buradan gelir (S-03).
-- STABLE: IMMUTABLE olursa açık bağlantılar değeri hazır planda sabitler ve değişikliği görmez.
CREATE OR REPLACE FUNCTION fn_karar_suresi() RETURNS INTEGER
LANGUAGE sql STABLE AS $$ SELECT 3 $$;

CREATE OR REPLACE FUNCTION fn_gecikmeler(p_simdi TIMESTAMP DEFAULT LOCALTIMESTAMP)
RETURNS TABLE (request_id INTEGER, technician_id INTEGER, tur TEXT, baslangic TIMESTAMP, son_tarih TIMESTAMP)
LANGUAGE sql STABLE AS $$
    -- FR-14: onarım, kabul edilen teklifteki tahmini günü aştı.
    SELECT r.request_id, r.technician_id, 'ONARIM', h.changed_at,
           h.changed_at + make_interval(days => q.estimated_days)
      FROM service_request r
      JOIN quote q          ON q.request_id = r.request_id AND q.status = 'ACCEPTED'
      JOIN status_history h ON h.request_id = r.request_id AND h.new_status = 'IN_REPAIR'
     WHERE r.status = 'IN_REPAIR'
       AND p_simdi > h.changed_at + make_interval(days => q.estimated_days)
    UNION ALL
    -- FR-15: teklif, karar süresinden uzun süredir müşteri kararı bekliyor.
    SELECT r.request_id, r.technician_id, 'KARAR', q.created_at,
           q.created_at + make_interval(days => fn_karar_suresi())
      FROM quote q
      JOIN service_request r ON r.request_id = q.request_id
     WHERE q.status = 'PENDING'
       AND p_simdi > q.created_at + make_interval(days => fn_karar_suresi())
$$;
