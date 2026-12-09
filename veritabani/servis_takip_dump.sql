--
-- PostgreSQL database dump
--

\restrict 5dWr9aMehlum6ftOsgvXzFaYxYDwvlgxTWGCgr0sH7diudvCCiQ0CzJpWEAeie5

-- Dumped from database version 18.6
-- Dumped by pg_dump version 18.6

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: fn_assignment_insert(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_assignment_insert() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_request service_request%ROWTYPE;
    v_last    assignment_history%ROWTYPE;
BEGIN
    SELECT * INTO v_request FROM service_request WHERE request_id = NEW.request_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'BR-12: talep % bulunamadı', NEW.request_id
              USING ERRCODE = 'foreign_key_violation';
    END IF;
    IF (SELECT role FROM app_user WHERE user_id = NEW.changed_by) IS DISTINCT FROM 'SERVICE_AGENT' THEN
        RAISE EXCEPTION 'BR-12: yeniden atamayı yalnızca servis görevlisi yapabilir'
              USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF v_request.status NOT IN ('ASSIGNED', 'IN_INSPECTION') THEN
        RAISE EXCEPTION 'BR-12: yeniden atama yalnızca ASSIGNED veya IN_INSPECTION durumunda yapılabilir'
              USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.new_technician_id IS DISTINCT FROM v_request.technician_id THEN
        RAISE EXCEPTION 'BR-12: new_technician_id talebin güncel teknisyeni olmalıdır'
              USING ERRCODE = 'check_violation';
    END IF;
    SELECT * INTO v_last FROM assignment_history
     WHERE request_id = NEW.request_id
     ORDER BY changed_at DESC, assignment_id DESC LIMIT 1;
    IF FOUND AND NEW.old_technician_id <> v_last.new_technician_id THEN
        RAISE EXCEPTION 'BR-12: old_technician_id bir önceki atamanın teknisyeni olmalıdır'
              USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.changed_at < COALESCE(v_last.changed_at, v_request.created_at) THEN
        RAISE EXCEPTION 'BR-12: changed_at önceki kayıttan eski olamaz'
              USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;


--
-- Name: fn_audit_readonly(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_audit_readonly() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    RAISE EXCEPTION '%: kayıt değiştirilemez veya silinemez (%)', TG_TABLE_NAME, TG_OP
          USING ERRCODE = 'insufficient_privilege';
END;
$$;


--
-- Name: fn_device_owner_role(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_device_owner_role() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF (SELECT role FROM app_user WHERE user_id = NEW.customer_id) IS DISTINCT FROM 'CUSTOMER' THEN
        RAISE EXCEPTION 'device: cihaz sahibi CUSTOMER rolünde olmalıdır'
              USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;


--
-- Name: fn_history_insert(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_history_insert() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_request     service_request%ROWTYPE;
    v_owner       INTEGER;
    v_actor_role  VARCHAR(20);
    v_last        status_history%ROWTYPE;
BEGIN
    SELECT * INTO v_request FROM service_request WHERE request_id = NEW.request_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'BR-10: talep % bulunamadı', NEW.request_id
              USING ERRCODE = 'foreign_key_violation';
    END IF;

    -- Kaydedilen yeni durum, talebin şu anki durumu olmalıdır.
    IF NEW.new_status IS DISTINCT FROM v_request.status THEN
        RAISE EXCEPTION 'BR-10: new_status (%) talebin güncel durumuyla (%) aynı olmalıdır',
                        NEW.new_status, v_request.status
              USING ERRCODE = 'check_violation';
    END IF;

    -- old_status, talebin geçmişteki son durumu olmalıdır (ilk kayıtta NULL);
    -- geçmiş zamanda geriye gidemez.
    SELECT * INTO v_last
      FROM status_history
     WHERE request_id = NEW.request_id
     ORDER BY changed_at DESC, history_id DESC
     LIMIT 1;
    IF NEW.old_status IS DISTINCT FROM v_last.new_status THEN
        RAISE EXCEPTION 'BR-10: old_status geçmişteki son durumla aynı olmalıdır'
              USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.changed_at < COALESCE(v_last.changed_at, v_request.created_at) THEN
        RAISE EXCEPTION 'BR-10: changed_at önceki kayıttan eski olamaz'
              USING ERRCODE = 'check_violation';
    END IF;

    -- Yetki (geçiş tablosundaki "Yapan" sütunu):
    --   T0, T4, T5 → talebin sahibi müşteri (BR-06)
    --   T1, T7     → servis görevlisi
    --   T2, T3, T6 → talebe atanmış teknisyen (BR-03)
    SELECT customer_id INTO v_owner FROM device WHERE device_id = v_request.device_id;
    SELECT role INTO v_actor_role FROM app_user WHERE user_id = NEW.changed_by;
    IF NOT (   (NEW.new_status IN ('OPENED', 'IN_REPAIR', 'CLOSED_REJECTED')
                AND NEW.changed_by = v_owner)
            OR (NEW.new_status IN ('ASSIGNED', 'DELIVERED')
                AND v_actor_role = 'SERVICE_AGENT')
            OR (NEW.new_status IN ('IN_INSPECTION', 'QUOTED', 'REPAIRED')
                AND NEW.changed_by = v_request.technician_id)) THEN
        RAISE EXCEPTION 'BR-03/BR-06: kullanıcı % bu durum değişikliğini (%) yapmaya yetkili değil',
                        NEW.changed_by, NEW.new_status
              USING ERRCODE = 'insufficient_privilege';
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: fn_history_readonly(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_history_readonly() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    RAISE EXCEPTION 'BR-10: durum geçmişi değiştirilemez veya silinemez (%)', TG_OP
          USING ERRCODE = 'insufficient_privilege';
END;
$$;


--
-- Name: fn_notification_update(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_notification_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF OLD.read_at IS NOT NULL
       OR (NEW.notification_id, NEW.user_id, NEW.request_id, NEW.event, NEW.message, NEW.created_at)
          IS DISTINCT FROM
          (OLD.notification_id, OLD.user_id, OLD.request_id, OLD.event, OLD.message, OLD.created_at) THEN
        RAISE EXCEPTION 'FR-11: bildirimde yalnızca okundu zamanı bir kez girilebilir'
              USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;


--
-- Name: fn_notify_payment(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_notify_payment() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO notification (user_id, request_id, event, message, created_at)
    SELECT d.customer_id, NEW.request_id, 'PAYMENT_RECEIVED',
           format('Talep #%s için %s TL ödeme alındı', NEW.request_id, NEW.amount),
           NEW.paid_at
      FROM service_request r JOIN device d ON d.device_id = r.device_id
     WHERE r.request_id = NEW.request_id;
    RETURN NULL;
END;
$$;


--
-- Name: fn_notify_quote_revision(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_notify_quote_revision() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.version > 1 THEN
        INSERT INTO notification (user_id, request_id, event, message, created_at)
        SELECT d.customer_id, NEW.request_id, 'QUOTE_REVISED',
               format('Talep #%s için revize teklif (sürüm %s): %s TL',
                      NEW.request_id, NEW.version, NEW.amount),
               NEW.created_at
          FROM service_request r JOIN device d ON d.device_id = r.device_id
         WHERE r.request_id = NEW.request_id;
    END IF;
    RETURN NULL;
END;
$$;


--
-- Name: fn_notify_reassignment(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_notify_reassignment() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO notification (user_id, request_id, event, message, created_at)
    VALUES (NEW.new_technician_id, NEW.request_id, 'REASSIGNED',
            format('Talep #%s size yeniden atandı: %s', NEW.request_id, NEW.reason),
            NEW.changed_at);
    RETURN NULL;
END;
$$;


--
-- Name: fn_notify_status(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_notify_status() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_owner INTEGER;
    v_tech  INTEGER;
BEGIN
    SELECT d.customer_id, r.technician_id INTO v_owner, v_tech
      FROM service_request r JOIN device d ON d.device_id = r.device_id
     WHERE r.request_id = NEW.request_id;
    INSERT INTO notification (user_id, request_id, event, message, created_at)
    VALUES (v_owner, NEW.request_id,
            CASE WHEN NEW.new_status = 'QUOTED' THEN 'QUOTE_READY' ELSE 'STATUS_CHANGED' END,
            format('Talep #%s durumu: %s', NEW.request_id, NEW.new_status),
            NEW.changed_at);
    IF NEW.new_status = 'ASSIGNED' THEN
        INSERT INTO notification (user_id, request_id, event, message, created_at)
        VALUES (v_tech, NEW.request_id, 'ASSIGNED',
                format('Talep #%s size atandı', NEW.request_id), NEW.changed_at);
    END IF;
    RETURN NULL;
END;
$$;


--
-- Name: fn_payment_insert(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_payment_insert() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_request service_request%ROWTYPE;
    v_amount  NUMERIC(10,2);
BEGIN
    SELECT * INTO v_request FROM service_request WHERE request_id = NEW.request_id;
    IF NOT FOUND OR v_request.status <> 'REPAIRED' THEN
        RAISE EXCEPTION 'BR-13: ödeme yalnızca REPAIRED durumundaki talep için alınabilir'
              USING ERRCODE = 'check_violation';
    END IF;
    SELECT amount INTO v_amount FROM quote
     WHERE request_id = NEW.request_id AND status = 'ACCEPTED';
    IF NEW.amount IS DISTINCT FROM v_amount THEN
        RAISE EXCEPTION 'BR-13: ödeme tutarı (%) kabul edilen teklif tutarına (%) eşit olmalıdır',
                        NEW.amount, v_amount
              USING ERRCODE = 'check_violation';
    END IF;
    IF (SELECT role FROM app_user WHERE user_id = NEW.received_by) IS DISTINCT FROM 'SERVICE_AGENT' THEN
        RAISE EXCEPTION 'BR-13: ödemeyi yalnızca servis görevlisi alabilir'
              USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF NEW.paid_at < v_request.created_at THEN
        RAISE EXCEPTION 'BR-13: ödeme zamanı talebin açılışından önce olamaz'
              USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;


--
-- Name: fn_quote_insert(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_quote_insert() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_request service_request%ROWTYPE;
BEGIN
    SELECT * INTO v_request FROM service_request WHERE request_id = NEW.request_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'FR-03: talep % bulunamadı', NEW.request_id
              USING ERRCODE = 'foreign_key_violation';
    END IF;
    IF NEW.status <> 'PENDING' OR NEW.decided_at IS NOT NULL THEN
        RAISE EXCEPTION 'FR-03: yeni teklif PENDING durumunda olmalıdır'
              USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.created_by IS DISTINCT FROM v_request.technician_id THEN
        RAISE EXCEPTION 'BR-03: teklifi yalnızca talebe atanmış teknisyen verebilir'
              USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF NEW.version = 1 THEN
        IF v_request.status <> 'IN_INSPECTION' THEN
            RAISE EXCEPTION 'FR-03: teklif yalnızca IN_INSPECTION durumundaki talebe verilebilir'
                  USING ERRCODE = 'check_violation';
        END IF;
    ELSE
        IF v_request.status <> 'QUOTED' OR NOT EXISTS
           (SELECT 1 FROM quote WHERE request_id = NEW.request_id
                                  AND version = NEW.version - 1 AND status = 'SUPERSEDED') THEN
            RAISE EXCEPTION 'BR-14: revize teklif yalnızca QUOTED talepte, önceki sürüm SUPERSEDED yapıldıktan sonra verilebilir'
                  USING ERRCODE = 'check_violation';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;


--
-- Name: fn_quote_no_delete(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_quote_no_delete() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    RAISE EXCEPTION 'BR-06: teklif silinemez'
          USING ERRCODE = 'insufficient_privilege';
END;
$$;


--
-- Name: fn_quote_revision_complete(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_quote_revision_complete() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.status = 'SUPERSEDED' AND NOT EXISTS
       (SELECT 1 FROM quote WHERE request_id = NEW.request_id
                              AND version = NEW.version + 1 AND status = 'PENDING') THEN
        RAISE EXCEPTION 'BR-14: talep % için revize teklif (sürüm %) verilmedi',
                        NEW.request_id, NEW.version + 1
              USING ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END;
$$;


--
-- Name: fn_quote_update(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_quote_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF OLD.status <> 'PENDING' THEN
        RAISE EXCEPTION 'BR-06: karara bağlanmış teklif değiştirilemez'
              USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.request_id <> OLD.request_id OR NEW.version <> OLD.version
       OR NEW.created_by <> OLD.created_by OR NEW.created_at <> OLD.created_at THEN
        RAISE EXCEPTION 'BR-04: teklifin talebi, sürümü ve oluşturan bilgisi değiştirilemez'
              USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.amount <> OLD.amount OR NEW.description <> OLD.description
       OR NEW.estimated_days <> OLD.estimated_days THEN
        RAISE EXCEPTION 'BR-14: teklif içeriği değiştirilemez; revize teklif yeni sürüm olarak verilir'
              USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.status <> 'PENDING'
       AND (SELECT status FROM service_request WHERE request_id = NEW.request_id)
           IS DISTINCT FROM 'QUOTED' THEN
        RAISE EXCEPTION 'BR-06: teklif yalnızca QUOTED durumundaki talep için karara bağlanabilir'
              USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.status = 'SUPERSEDED' AND OLD.version >= 3 THEN
        RAISE EXCEPTION 'BR-14: bir talep için en fazla 3 teklif sürümü verilebilir'
              USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;


--
-- Name: fn_request_assignment_complete(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_request_assignment_complete() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF OLD.technician_id IS NOT NULL
       AND NEW.technician_id IS DISTINCT FROM OLD.technician_id
       AND NOT EXISTS (SELECT 1 FROM assignment_history
                        WHERE request_id        = NEW.request_id
                          AND old_technician_id = OLD.technician_id
                          AND new_technician_id = NEW.technician_id) THEN
        RAISE EXCEPTION 'BR-12: talep % için yeniden atama assignment_history tablosuna yazılmadı',
                        NEW.request_id
              USING ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END;
$$;


--
-- Name: fn_request_history_complete(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_request_history_complete() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_status      VARCHAR(20);
    v_last_status VARCHAR(20);
BEGIN
    SELECT status INTO v_status FROM service_request WHERE request_id = NEW.request_id;
    SELECT new_status INTO v_last_status
      FROM status_history
     WHERE request_id = NEW.request_id
     ORDER BY changed_at DESC, history_id DESC
     LIMIT 1;
    IF v_last_status IS DISTINCT FROM v_status THEN
        RAISE EXCEPTION 'BR-10: talep % için % durumu status_history tablosuna yazılmadı',
                        NEW.request_id, v_status
              USING ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END;
$$;


--
-- Name: fn_request_insert(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_request_insert() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.status <> 'OPENED' THEN
        RAISE EXCEPTION 'BR-01: yeni talep OPENED durumunda açılmalıdır'
              USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.technician_id IS NOT NULL THEN
        RAISE EXCEPTION 'BR-02: talep açılırken teknisyen atanamaz'
              USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;


--
-- Name: fn_request_update(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_request_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_last_status VARCHAR(20);
BEGIN
    -- BR-07: teslim edilmiş veya kapanmış talep değiştirilemez.
    IF OLD.status IN ('DELIVERED', 'CLOSED_REJECTED') THEN
        RAISE EXCEPTION 'BR-07: kapanmış talep değiştirilemez'
              USING ERRCODE = 'check_violation';
    END IF;

    -- Talebin kimliği, cihazı ve açılış zamanı değişmez.
    IF NEW.request_id <> OLD.request_id OR NEW.device_id <> OLD.device_id
       OR NEW.created_at <> OLD.created_at THEN
        RAISE EXCEPTION 'FR-01: talebin cihazı ve açılış bilgisi değiştirilemez'
              USING ERRCODE = 'check_violation';
    END IF;

    -- BR-02: teknisyen TECHNICIAN rolünde olmalıdır; ilk atama T1 (OPENED → ASSIGNED)
    -- sırasında yapılır. BR-12: yeniden atama yalnızca ASSIGNED veya IN_INSPECTION
    -- durumunda ve durum değişmeden yapılır (teklif verildikten sonra yapılamaz).
    IF NEW.technician_id IS DISTINCT FROM OLD.technician_id THEN
        IF (SELECT role FROM app_user WHERE user_id = NEW.technician_id) IS DISTINCT FROM 'TECHNICIAN' THEN
            RAISE EXCEPTION 'BR-02: talep yalnızca TECHNICIAN rolündeki kullanıcıya atanabilir'
                  USING ERRCODE = 'check_violation';
        END IF;
        IF OLD.technician_id IS NULL THEN
            IF OLD.status <> 'OPENED' OR NEW.status <> 'ASSIGNED' THEN
                RAISE EXCEPTION 'BR-02: teknisyen yalnızca OPENED → ASSIGNED geçişinde atanabilir'
                      USING ERRCODE = 'check_violation';
            END IF;
        ELSIF NOT (OLD.status IN ('ASSIGNED', 'IN_INSPECTION') AND NEW.status = OLD.status) THEN
            RAISE EXCEPTION 'BR-12: yeniden atama yalnızca ASSIGNED veya IN_INSPECTION durumunda, durum değişmeden yapılabilir'
                  USING ERRCODE = 'check_violation';
        END IF;
    END IF;

    IF NEW.status IS DISTINCT FROM OLD.status THEN
        -- BR-09 / BR-07: yalnızca geçiş tablosundaki T1–T7 geçişlerine izin verilir.
        IF NOT (   (OLD.status = 'OPENED'        AND NEW.status = 'ASSIGNED')          -- T1
                OR (OLD.status = 'ASSIGNED'      AND NEW.status = 'IN_INSPECTION')     -- T2
                OR (OLD.status = 'IN_INSPECTION' AND NEW.status = 'QUOTED')            -- T3
                OR (OLD.status = 'QUOTED'        AND NEW.status = 'IN_REPAIR')         -- T4
                OR (OLD.status = 'QUOTED'        AND NEW.status = 'CLOSED_REJECTED')   -- T5
                OR (OLD.status = 'IN_REPAIR'     AND NEW.status = 'REPAIRED')          -- T6
                OR (OLD.status = 'REPAIRED'      AND NEW.status = 'DELIVERED')) THEN   -- T7
            RAISE EXCEPTION 'BR-09: tanımsız durum geçişi (% → %)', OLD.status, NEW.status
                  USING ERRCODE = 'check_violation';
        END IF;

        -- T3: QUOTED için talebin karar bekleyen (PENDING) bir teklifi olmalıdır.
        IF NEW.status = 'QUOTED' AND NOT EXISTS
           (SELECT 1 FROM quote WHERE request_id = NEW.request_id AND status = 'PENDING') THEN
            RAISE EXCEPTION 'FR-03: QUOTED durumu için PENDING teklif gerekir'
                  USING ERRCODE = 'check_violation';
        END IF;

        -- T4 / BR-05: teklif kabul edilmeden onarım başlayamaz.
        IF NEW.status = 'IN_REPAIR' AND NOT EXISTS
           (SELECT 1 FROM quote WHERE request_id = NEW.request_id AND status = 'ACCEPTED') THEN
            RAISE EXCEPTION 'BR-05: kabul edilmiş teklif olmadan onarım başlatılamaz'
                  USING ERRCODE = 'check_violation';
        END IF;

        -- T5: talep ancak teklifi reddedildiyse CLOSED_REJECTED olur.
        IF NEW.status = 'CLOSED_REJECTED' AND NOT EXISTS
           (SELECT 1 FROM quote WHERE request_id = NEW.request_id AND status = 'REJECTED') THEN
            RAISE EXCEPTION 'FR-05: CLOSED_REJECTED için REJECTED teklif gerekir'
                  USING ERRCODE = 'check_violation';
        END IF;

        -- BR-10: bir önceki durum değişikliği geçmişe yazılmadan yeni geçiş yapılamaz.
        SELECT new_status INTO v_last_status
          FROM status_history
         WHERE request_id = OLD.request_id
         ORDER BY changed_at DESC, history_id DESC
         LIMIT 1;
        IF v_last_status IS DISTINCT FROM OLD.status THEN
            RAISE EXCEPTION 'BR-10: önceki durum değişikliği status_history tablosuna yazılmamış'
                  USING ERRCODE = 'check_violation';
        END IF;

        -- T7 / BR-13: ödemesi alınmamış cihaz teslim edilemez.
        IF NEW.status = 'DELIVERED' AND NOT EXISTS
           (SELECT 1 FROM payment WHERE request_id = NEW.request_id) THEN
            RAISE EXCEPTION 'BR-13: ödeme alınmadan cihaz teslim edilemez'
                  USING ERRCODE = 'check_violation';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: app_user; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.app_user (
    user_id integer NOT NULL,
    full_name character varying(100) NOT NULL,
    email character varying(120) NOT NULL,
    phone character varying(20),
    role character varying(20) NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT app_user_email_check CHECK (((email)::text ~~ '%_@_%._%'::text)),
    CONSTRAINT app_user_full_name_check CHECK ((length(TRIM(BOTH FROM full_name)) > 0)),
    CONSTRAINT app_user_role_check CHECK (((role)::text = ANY ((ARRAY['CUSTOMER'::character varying, 'SERVICE_AGENT'::character varying, 'TECHNICIAN'::character varying, 'MANAGER'::character varying])::text[])))
);


--
-- Name: app_user_user_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.app_user ALTER COLUMN user_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.app_user_user_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: assignment_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.assignment_history (
    assignment_id integer NOT NULL,
    request_id integer NOT NULL,
    old_technician_id integer NOT NULL,
    new_technician_id integer NOT NULL,
    changed_by integer NOT NULL,
    changed_at timestamp without time zone NOT NULL,
    reason text NOT NULL,
    CONSTRAINT assignment_history_reason_check CHECK ((length(TRIM(BOTH FROM reason)) > 0)),
    CONSTRAINT chk_assignment_different CHECK ((old_technician_id <> new_technician_id))
);


--
-- Name: assignment_history_assignment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.assignment_history ALTER COLUMN assignment_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.assignment_history_assignment_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: device; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.device (
    device_id integer NOT NULL,
    customer_id integer NOT NULL,
    device_type character varying(40) NOT NULL,
    brand character varying(40) NOT NULL,
    model character varying(60) NOT NULL,
    serial_no character varying(60) NOT NULL
);


--
-- Name: device_device_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.device ALTER COLUMN device_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.device_device_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: notification; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notification (
    notification_id integer NOT NULL,
    user_id integer NOT NULL,
    request_id integer NOT NULL,
    event character varying(20) NOT NULL,
    message text NOT NULL,
    created_at timestamp without time zone NOT NULL,
    read_at timestamp without time zone,
    CONSTRAINT chk_notification_read_at CHECK (((read_at IS NULL) OR (read_at >= created_at))),
    CONSTRAINT notification_event_check CHECK (((event)::text = ANY ((ARRAY['STATUS_CHANGED'::character varying, 'ASSIGNED'::character varying, 'REASSIGNED'::character varying, 'QUOTE_READY'::character varying, 'QUOTE_REVISED'::character varying, 'PAYMENT_RECEIVED'::character varying])::text[])))
);


--
-- Name: notification_notification_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.notification ALTER COLUMN notification_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.notification_notification_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: payment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.payment (
    payment_id integer NOT NULL,
    request_id integer NOT NULL,
    amount numeric(10,2) NOT NULL,
    method character varying(10) NOT NULL,
    received_by integer NOT NULL,
    paid_at timestamp without time zone NOT NULL,
    CONSTRAINT payment_amount_check CHECK ((amount > (0)::numeric)),
    CONSTRAINT payment_method_check CHECK (((method)::text = ANY ((ARRAY['CASH'::character varying, 'CARD'::character varying, 'TRANSFER'::character varying])::text[])))
);


--
-- Name: payment_payment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.payment ALTER COLUMN payment_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.payment_payment_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: quote; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.quote (
    quote_id integer NOT NULL,
    request_id integer NOT NULL,
    version smallint DEFAULT 1 NOT NULL,
    created_by integer NOT NULL,
    amount numeric(10,2) NOT NULL,
    description text NOT NULL,
    estimated_days integer NOT NULL,
    status character varying(10) DEFAULT 'PENDING'::character varying NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    decided_at timestamp without time zone,
    CONSTRAINT chk_quote_dates CHECK (((decided_at IS NULL) OR (decided_at >= created_at))),
    CONSTRAINT chk_quote_decided_at CHECK (((((status)::text = 'PENDING'::text) AND (decided_at IS NULL)) OR (((status)::text <> 'PENDING'::text) AND (decided_at IS NOT NULL)))),
    CONSTRAINT quote_amount_check CHECK ((amount > (0)::numeric)),
    CONSTRAINT quote_description_check CHECK ((length(TRIM(BOTH FROM description)) > 0)),
    CONSTRAINT quote_estimated_days_check CHECK ((estimated_days > 0)),
    CONSTRAINT quote_status_check CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'ACCEPTED'::character varying, 'REJECTED'::character varying, 'SUPERSEDED'::character varying])::text[]))),
    CONSTRAINT quote_version_check CHECK (((version >= 1) AND (version <= 3)))
);


--
-- Name: quote_quote_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.quote ALTER COLUMN quote_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.quote_quote_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: service_request; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.service_request (
    request_id integer NOT NULL,
    device_id integer NOT NULL,
    technician_id integer,
    fault_description text NOT NULL,
    status character varying(20) DEFAULT 'OPENED'::character varying NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    delivered_at timestamp without time zone,
    CONSTRAINT chk_request_dates CHECK (((delivered_at IS NULL) OR (delivered_at >= created_at))),
    CONSTRAINT chk_request_delivered_at CHECK (((((status)::text = 'DELIVERED'::text) AND (delivered_at IS NOT NULL)) OR (((status)::text <> 'DELIVERED'::text) AND (delivered_at IS NULL)))),
    CONSTRAINT chk_request_technician CHECK ((((status)::text = 'OPENED'::text) OR (technician_id IS NOT NULL))),
    CONSTRAINT service_request_fault_description_check CHECK ((length(TRIM(BOTH FROM fault_description)) > 0)),
    CONSTRAINT service_request_status_check CHECK (((status)::text = ANY ((ARRAY['OPENED'::character varying, 'ASSIGNED'::character varying, 'IN_INSPECTION'::character varying, 'QUOTED'::character varying, 'IN_REPAIR'::character varying, 'REPAIRED'::character varying, 'DELIVERED'::character varying, 'CLOSED_REJECTED'::character varying])::text[])))
);


--
-- Name: service_request_request_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.service_request ALTER COLUMN request_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.service_request_request_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: status_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.status_history (
    history_id integer NOT NULL,
    request_id integer NOT NULL,
    old_status character varying(20),
    new_status character varying(20) NOT NULL,
    changed_by integer NOT NULL,
    changed_at timestamp without time zone NOT NULL,
    CONSTRAINT chk_history_first_row CHECK ((((old_status IS NULL) AND ((new_status)::text = 'OPENED'::text)) OR ((old_status IS NOT NULL) AND ((old_status)::text <> (new_status)::text)))),
    CONSTRAINT status_history_new_status_check CHECK (((new_status)::text = ANY ((ARRAY['OPENED'::character varying, 'ASSIGNED'::character varying, 'IN_INSPECTION'::character varying, 'QUOTED'::character varying, 'IN_REPAIR'::character varying, 'REPAIRED'::character varying, 'DELIVERED'::character varying, 'CLOSED_REJECTED'::character varying])::text[]))),
    CONSTRAINT status_history_old_status_check CHECK (((old_status)::text = ANY ((ARRAY['OPENED'::character varying, 'ASSIGNED'::character varying, 'IN_INSPECTION'::character varying, 'QUOTED'::character varying, 'IN_REPAIR'::character varying, 'REPAIRED'::character varying, 'DELIVERED'::character varying, 'CLOSED_REJECTED'::character varying])::text[])))
);


--
-- Name: TABLE status_history; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.status_history IS 'Talep durum geçmişi (FR-07, BR-10). Yalnızca eklenebilir; güncellenemez ve silinemez.';


--
-- Name: status_history_history_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.status_history ALTER COLUMN history_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.status_history_history_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: v_payment_summary; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_payment_summary AS
 SELECT (date_trunc('month'::text, paid_at))::date AS month,
    method,
    count(*) AS payments,
    sum(amount) AS total_amount
   FROM public.payment
  GROUP BY ((date_trunc('month'::text, paid_at))::date), method;


--
-- Name: v_quote_statistics; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_quote_statistics AS
 SELECT count(*) FILTER (WHERE ((status)::text = 'PENDING'::text)) AS pending,
    count(*) FILTER (WHERE ((status)::text = 'ACCEPTED'::text)) AS accepted,
    count(*) FILTER (WHERE ((status)::text = 'REJECTED'::text)) AS rejected,
    count(*) FILTER (WHERE ((status)::text = 'SUPERSEDED'::text)) AS revised,
    round(((100.0 * (count(*) FILTER (WHERE ((status)::text = 'ACCEPTED'::text)))::numeric) / (NULLIF(count(*) FILTER (WHERE ((status)::text = ANY ((ARRAY['ACCEPTED'::character varying, 'REJECTED'::character varying])::text[]))), 0))::numeric), 1) AS acceptance_rate_pct,
    round(avg(amount) FILTER (WHERE ((status)::text = 'ACCEPTED'::text)), 2) AS avg_accepted_amount
   FROM public.quote;


--
-- Name: v_repair_duration; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_repair_duration AS
 WITH repair AS (
         SELECT h.request_id,
            (max(h.changed_at) FILTER (WHERE ((h.new_status)::text = 'REPAIRED'::text)) - max(h.changed_at) FILTER (WHERE ((h.new_status)::text = 'IN_REPAIR'::text))) AS repair_time
           FROM public.status_history h
          GROUP BY h.request_id
        )
 SELECT t.user_id AS technician_id,
    t.full_name AS technician,
    count(r.request_id) AS delivered_requests,
    round((avg(EXTRACT(epoch FROM (r.delivered_at - r.created_at))) / (3600)::numeric), 1) AS avg_turnaround_hours,
    round((avg(EXTRACT(epoch FROM rp.repair_time)) / (3600)::numeric), 1) AS avg_repair_hours
   FROM ((public.service_request r
     JOIN public.app_user t ON ((t.user_id = r.technician_id)))
     JOIN repair rp ON ((rp.request_id = r.request_id)))
  WHERE ((r.status)::text = 'DELIVERED'::text)
  GROUP BY t.user_id, t.full_name;


--
-- Name: v_technician_workload; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_technician_workload AS
 SELECT t.user_id AS technician_id,
    t.full_name AS technician,
    count(r.request_id) FILTER (WHERE ((r.status)::text <> ALL ((ARRAY['DELIVERED'::character varying, 'CLOSED_REJECTED'::character varying])::text[]))) AS open_requests,
    count(r.request_id) FILTER (WHERE ((r.status)::text = 'ASSIGNED'::text)) AS assigned,
    count(r.request_id) FILTER (WHERE ((r.status)::text = 'IN_INSPECTION'::text)) AS in_inspection,
    count(r.request_id) FILTER (WHERE ((r.status)::text = 'QUOTED'::text)) AS quoted,
    count(r.request_id) FILTER (WHERE ((r.status)::text = 'IN_REPAIR'::text)) AS in_repair,
    count(r.request_id) FILTER (WHERE ((r.status)::text = 'REPAIRED'::text)) AS repaired,
    count(r.request_id) FILTER (WHERE ((r.status)::text = 'DELIVERED'::text)) AS delivered
   FROM (public.app_user t
     LEFT JOIN public.service_request r ON ((r.technician_id = t.user_id)))
  WHERE ((t.role)::text = 'TECHNICIAN'::text)
  GROUP BY t.user_id, t.full_name;


--
-- Data for Name: app_user; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.app_user (user_id, full_name, email, phone, role, created_at) FROM stdin;
1	Selin Aydın	selin.aydin@servis.example	0212 555 0101	SERVICE_AGENT	2026-11-01 08:30:00
2	Murat Güneş	murat.gunes@servis.example	0212 555 0102	SERVICE_AGENT	2026-11-01 08:30:00
3	Mert Kaya	mert.kaya@servis.example	0212 555 0201	TECHNICIAN	2026-11-01 08:30:00
4	Elif Demir	elif.demir@servis.example	0212 555 0202	TECHNICIAN	2026-11-01 08:30:00
5	Burak Şahin	burak.sahin@servis.example	0212 555 0203	TECHNICIAN	2026-11-01 08:30:00
6	Ayşe Yılmaz	ayse.yilmaz@mail.example	0532 111 2201	CUSTOMER	2026-11-03 10:12:00
7	Can Öztürk	can.ozturk@mail.example	0533 111 2202	CUSTOMER	2026-11-05 14:40:00
8	Zeynep Arslan	zeynep.arslan@mail.example	\N	CUSTOMER	2026-11-10 09:05:00
9	Emre Koç	emre.koc@mail.example	0535 111 2204	CUSTOMER	2026-11-18 16:20:00
10	Deniz Çelik	deniz.celik@mail.example	0536 111 2205	CUSTOMER	2026-11-25 11:00:00
11	Hakan Yıldız	hakan.yildiz@servis.example	0212 555 0001	MANAGER	2026-11-01 08:30:00
\.


--
-- Data for Name: assignment_history; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.assignment_history (assignment_id, request_id, old_technician_id, new_technician_id, changed_by, changed_at, reason) FROM stdin;
1	6	5	4	1	2026-12-06 14:00:00	Burak Şahin izinli; iş Elif Demir'e devredildi
\.


--
-- Data for Name: device; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.device (device_id, customer_id, device_type, brand, model, serial_no) FROM stdin;
1	6	Dizüstü bilgisayar	Lenovo	ThinkPad E14	LNV-E14-88213
2	7	Akıllı telefon	Samsung	Galaxy S23	SMS-S23-40217
3	8	Tablet	Apple	iPad Air 5	APL-IPA-77310
4	9	Dizüstü bilgisayar	HP	Pavilion 15	HP-PAV-15092
5	10	Akıllı telefon	Xiaomi	Redmi Note 13	XMI-RN13-5521
6	6	Akıllı telefon	Apple	iPhone 13	APL-IP13-66104
7	7	Oyun konsolu	Sony	PlayStation 5	SNY-PS5-30118
8	8	Dizüstü bilgisayar	Asus	VivoBook 15	ASU-VB15-90442
9	9	Akıllı saat	Huawei	Watch GT 4	HUA-GT4-12007
10	10	Tablet	Samsung	Galaxy Tab S9	SMS-TS9-71530
\.


--
-- Data for Name: notification; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.notification (notification_id, user_id, request_id, event, message, created_at, read_at) FROM stdin;
1	6	1	STATUS_CHANGED	Talep #1 durumu: OPENED	2026-11-12 09:10:00	\N
2	6	1	STATUS_CHANGED	Talep #1 durumu: ASSIGNED	2026-11-12 10:00:00	\N
3	3	1	ASSIGNED	Talep #1 size atandı	2026-11-12 10:00:00	\N
4	6	1	STATUS_CHANGED	Talep #1 durumu: IN_INSPECTION	2026-11-12 13:30:00	\N
5	6	1	QUOTE_READY	Talep #1 durumu: QUOTED	2026-11-12 16:45:00	\N
6	6	1	STATUS_CHANGED	Talep #1 durumu: IN_REPAIR	2026-11-13 09:20:00	\N
7	6	1	STATUS_CHANGED	Talep #1 durumu: REPAIRED	2026-11-15 17:00:00	\N
8	6	1	PAYMENT_RECEIVED	Talep #1 için 2450.00 TL ödeme alındı	2026-11-16 11:00:00	\N
9	6	1	STATUS_CHANGED	Talep #1 durumu: DELIVERED	2026-11-16 11:15:00	\N
10	7	2	STATUS_CHANGED	Talep #2 durumu: OPENED	2026-11-14 11:05:00	\N
11	7	2	STATUS_CHANGED	Talep #2 durumu: ASSIGNED	2026-11-14 11:40:00	\N
12	4	2	ASSIGNED	Talep #2 size atandı	2026-11-14 11:40:00	\N
13	7	2	STATUS_CHANGED	Talep #2 durumu: IN_INSPECTION	2026-11-14 15:00:00	\N
14	7	2	QUOTE_READY	Talep #2 durumu: QUOTED	2026-11-14 16:30:00	\N
15	7	2	STATUS_CHANGED	Talep #2 durumu: CLOSED_REJECTED	2026-11-15 10:05:00	\N
16	8	3	STATUS_CHANGED	Talep #3 durumu: OPENED	2026-11-26 10:00:00	\N
17	8	3	STATUS_CHANGED	Talep #3 durumu: ASSIGNED	2026-11-26 10:30:00	\N
18	3	3	ASSIGNED	Talep #3 size atandı	2026-11-26 10:30:00	\N
19	8	3	STATUS_CHANGED	Talep #3 durumu: IN_INSPECTION	2026-11-26 14:00:00	\N
20	8	3	QUOTE_READY	Talep #3 durumu: QUOTED	2026-11-26 17:10:00	\N
21	8	3	STATUS_CHANGED	Talep #3 durumu: IN_REPAIR	2026-11-27 09:00:00	\N
22	8	3	STATUS_CHANGED	Talep #3 durumu: REPAIRED	2026-11-28 16:20:00	\N
23	9	4	STATUS_CHANGED	Talep #4 durumu: OPENED	2026-12-01 09:45:00	\N
24	9	4	STATUS_CHANGED	Talep #4 durumu: ASSIGNED	2026-12-01 10:10:00	\N
25	4	4	ASSIGNED	Talep #4 size atandı	2026-12-01 10:10:00	\N
26	9	4	STATUS_CHANGED	Talep #4 durumu: IN_INSPECTION	2026-12-01 13:00:00	\N
27	9	4	QUOTE_READY	Talep #4 durumu: QUOTED	2026-12-01 15:30:00	\N
28	9	4	STATUS_CHANGED	Talep #4 durumu: IN_REPAIR	2026-12-02 08:50:00	\N
29	10	5	STATUS_CHANGED	Talep #5 durumu: OPENED	2026-12-04 14:20:00	\N
30	10	5	STATUS_CHANGED	Talep #5 durumu: ASSIGNED	2026-12-04 15:00:00	\N
31	3	5	ASSIGNED	Talep #5 size atandı	2026-12-04 15:00:00	\N
32	10	5	STATUS_CHANGED	Talep #5 durumu: IN_INSPECTION	2026-12-05 09:30:00	\N
33	10	5	QUOTE_READY	Talep #5 durumu: QUOTED	2026-12-05 12:00:00	\N
34	6	6	STATUS_CHANGED	Talep #6 durumu: OPENED	2026-12-06 10:30:00	\N
35	6	6	STATUS_CHANGED	Talep #6 durumu: ASSIGNED	2026-12-06 11:00:00	\N
36	5	6	ASSIGNED	Talep #6 size atandı	2026-12-06 11:00:00	\N
37	4	6	REASSIGNED	Talep #6 size yeniden atandı: Burak Şahin izinli; iş Elif Demir'e devredildi	2026-12-06 14:00:00	\N
38	6	6	STATUS_CHANGED	Talep #6 durumu: IN_INSPECTION	2026-12-07 09:15:00	\N
39	7	7	STATUS_CHANGED	Talep #7 durumu: OPENED	2026-12-07 16:00:00	\N
40	7	7	STATUS_CHANGED	Talep #7 durumu: ASSIGNED	2026-12-08 09:05:00	\N
41	3	7	ASSIGNED	Talep #7 size atandı	2026-12-08 09:05:00	\N
42	8	8	STATUS_CHANGED	Talep #8 durumu: OPENED	2026-12-08 13:40:00	\N
43	9	9	STATUS_CHANGED	Talep #9 durumu: OPENED	2026-12-02 11:00:00	\N
44	9	9	STATUS_CHANGED	Talep #9 durumu: ASSIGNED	2026-12-02 11:30:00	\N
45	4	9	ASSIGNED	Talep #9 size atandı	2026-12-02 11:30:00	\N
46	9	9	STATUS_CHANGED	Talep #9 durumu: IN_INSPECTION	2026-12-02 15:00:00	\N
47	9	9	QUOTE_READY	Talep #9 durumu: QUOTED	2026-12-03 10:00:00	\N
48	9	9	QUOTE_REVISED	Talep #9 için revize teklif (sürüm 2): 1200.00 TL	2026-12-04 09:00:00	\N
49	10	10	STATUS_CHANGED	Talep #10 durumu: OPENED	2026-11-20 09:00:00	\N
50	10	10	STATUS_CHANGED	Talep #10 durumu: ASSIGNED	2026-11-20 09:30:00	\N
51	4	10	ASSIGNED	Talep #10 size atandı	2026-11-20 09:30:00	\N
52	10	10	STATUS_CHANGED	Talep #10 durumu: IN_INSPECTION	2026-11-20 13:00:00	\N
53	10	10	QUOTE_READY	Talep #10 durumu: QUOTED	2026-11-20 15:00:00	\N
54	10	10	STATUS_CHANGED	Talep #10 durumu: IN_REPAIR	2026-11-20 17:30:00	\N
55	10	10	STATUS_CHANGED	Talep #10 durumu: REPAIRED	2026-11-21 15:00:00	\N
56	10	10	PAYMENT_RECEIVED	Talep #10 için 700.00 TL ödeme alındı	2026-11-22 09:50:00	\N
57	10	10	STATUS_CHANGED	Talep #10 durumu: DELIVERED	2026-11-22 10:00:00	\N
\.


--
-- Data for Name: payment; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.payment (payment_id, request_id, amount, method, received_by, paid_at) FROM stdin;
1	1	2450.00	CARD	1	2026-11-16 11:00:00
2	10	700.00	CASH	2	2026-11-22 09:50:00
\.


--
-- Data for Name: quote; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.quote (quote_id, request_id, version, created_by, amount, description, estimated_days, status, created_at, decided_at) FROM stdin;
1	1	1	3	2450.00	Anakart güç entegresi değişimi	3	ACCEPTED	2026-11-12 16:45:00	2026-11-13 09:20:00
2	2	1	4	6800.00	Orijinal ekran paneli değişimi	2	REJECTED	2026-11-14 16:30:00	2026-11-15 10:05:00
3	3	1	3	1350.00	USB-C şarj soketi değişimi	2	ACCEPTED	2026-11-26 17:10:00	2026-11-27 09:00:00
4	4	1	4	950.00	Fan değişimi ve termal macun yenileme	2	ACCEPTED	2026-12-01 15:30:00	2026-12-02 08:50:00
5	5	1	3	1800.00	Batarya değişimi ve yazılım yenileme	1	PENDING	2026-12-05 12:00:00	\N
9	9	1	4	1500.00	Dokunmatik panel ve ön cam değişimi	3	SUPERSEDED	2026-12-03 10:00:00	2026-12-04 09:00:00
11	9	2	4	1200.00	Yalnızca dokunmatik panel değişimi (ön cam sağlam)	3	PENDING	2026-12-04 09:00:00	\N
10	10	1	4	700.00	Wi-Fi anten kablosu değişimi	1	ACCEPTED	2026-11-20 15:00:00	2026-11-20 17:30:00
\.


--
-- Data for Name: service_request; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.service_request (request_id, device_id, technician_id, fault_description, status, created_at, delivered_at) FROM stdin;
1	1	3	Açılışta siyah ekran, şarj ışığı yanıyor.	DELIVERED	2026-11-12 09:10:00	2026-11-16 11:15:00
2	2	4	Ekran kırık, dokunmatik çalışmıyor.	CLOSED_REJECTED	2026-11-14 11:05:00	\N
3	3	3	Şarj olmuyor, şarj soketi gevşek.	REPAIRED	2026-11-26 10:00:00	\N
4	4	4	Fan çok ses yapıyor, cihaz aşırı ısınıyor.	IN_REPAIR	2026-12-01 09:45:00	\N
5	5	3	Telefon sürekli yeniden başlıyor.	QUOTED	2026-12-04 14:20:00	\N
6	6	4	Hoparlörden ses gelmiyor.	IN_INSPECTION	2026-12-06 10:30:00	\N
7	7	3	Disk okumuyor, disk sıkışıyor.	ASSIGNED	2026-12-07 16:00:00	\N
8	8	\N	Klavyede bazı tuşlar çalışmıyor.	OPENED	2026-12-08 13:40:00	\N
9	9	4	Ekran dokunmaya yanıt vermiyor.	QUOTED	2026-12-02 11:00:00	\N
10	10	4	Wi-Fi bağlantısı sık kopuyor.	DELIVERED	2026-11-20 09:00:00	2026-11-22 10:00:00
\.


--
-- Data for Name: status_history; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.status_history (history_id, request_id, old_status, new_status, changed_by, changed_at) FROM stdin;
1	1	\N	OPENED	6	2026-11-12 09:10:00
2	1	OPENED	ASSIGNED	1	2026-11-12 10:00:00
3	1	ASSIGNED	IN_INSPECTION	3	2026-11-12 13:30:00
4	1	IN_INSPECTION	QUOTED	3	2026-11-12 16:45:00
5	1	QUOTED	IN_REPAIR	6	2026-11-13 09:20:00
6	1	IN_REPAIR	REPAIRED	3	2026-11-15 17:00:00
7	1	REPAIRED	DELIVERED	1	2026-11-16 11:15:00
8	2	\N	OPENED	7	2026-11-14 11:05:00
9	2	OPENED	ASSIGNED	2	2026-11-14 11:40:00
10	2	ASSIGNED	IN_INSPECTION	4	2026-11-14 15:00:00
11	2	IN_INSPECTION	QUOTED	4	2026-11-14 16:30:00
12	2	QUOTED	CLOSED_REJECTED	7	2026-11-15 10:05:00
13	3	\N	OPENED	8	2026-11-26 10:00:00
14	3	OPENED	ASSIGNED	1	2026-11-26 10:30:00
15	3	ASSIGNED	IN_INSPECTION	3	2026-11-26 14:00:00
16	3	IN_INSPECTION	QUOTED	3	2026-11-26 17:10:00
17	3	QUOTED	IN_REPAIR	8	2026-11-27 09:00:00
18	3	IN_REPAIR	REPAIRED	3	2026-11-28 16:20:00
19	4	\N	OPENED	9	2026-12-01 09:45:00
20	4	OPENED	ASSIGNED	2	2026-12-01 10:10:00
21	4	ASSIGNED	IN_INSPECTION	4	2026-12-01 13:00:00
22	4	IN_INSPECTION	QUOTED	4	2026-12-01 15:30:00
23	4	QUOTED	IN_REPAIR	9	2026-12-02 08:50:00
24	5	\N	OPENED	10	2026-12-04 14:20:00
25	5	OPENED	ASSIGNED	1	2026-12-04 15:00:00
26	5	ASSIGNED	IN_INSPECTION	3	2026-12-05 09:30:00
27	5	IN_INSPECTION	QUOTED	3	2026-12-05 12:00:00
28	6	\N	OPENED	6	2026-12-06 10:30:00
29	6	OPENED	ASSIGNED	1	2026-12-06 11:00:00
30	6	ASSIGNED	IN_INSPECTION	4	2026-12-07 09:15:00
31	7	\N	OPENED	7	2026-12-07 16:00:00
32	7	OPENED	ASSIGNED	2	2026-12-08 09:05:00
33	8	\N	OPENED	8	2026-12-08 13:40:00
34	9	\N	OPENED	9	2026-12-02 11:00:00
35	9	OPENED	ASSIGNED	1	2026-12-02 11:30:00
36	9	ASSIGNED	IN_INSPECTION	4	2026-12-02 15:00:00
37	9	IN_INSPECTION	QUOTED	4	2026-12-03 10:00:00
38	10	\N	OPENED	10	2026-11-20 09:00:00
39	10	OPENED	ASSIGNED	2	2026-11-20 09:30:00
40	10	ASSIGNED	IN_INSPECTION	4	2026-11-20 13:00:00
41	10	IN_INSPECTION	QUOTED	4	2026-11-20 15:00:00
42	10	QUOTED	IN_REPAIR	10	2026-11-20 17:30:00
43	10	IN_REPAIR	REPAIRED	4	2026-11-21 15:00:00
44	10	REPAIRED	DELIVERED	2	2026-11-22 10:00:00
\.


--
-- Name: app_user_user_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.app_user_user_id_seq', 12, true);


--
-- Name: assignment_history_assignment_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.assignment_history_assignment_id_seq', 4, true);


--
-- Name: device_device_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.device_device_id_seq', 11, true);


--
-- Name: notification_notification_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.notification_notification_id_seq', 70, true);


--
-- Name: payment_payment_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.payment_payment_id_seq', 8, true);


--
-- Name: quote_quote_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.quote_quote_id_seq', 6270, true);


--
-- Name: service_request_request_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.service_request_request_id_seq', 13, true);


--
-- Name: status_history_history_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.status_history_history_id_seq', 53, true);


--
-- Name: app_user app_user_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_user
    ADD CONSTRAINT app_user_email_key UNIQUE (email);


--
-- Name: app_user app_user_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_user
    ADD CONSTRAINT app_user_pkey PRIMARY KEY (user_id);


--
-- Name: assignment_history assignment_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.assignment_history
    ADD CONSTRAINT assignment_history_pkey PRIMARY KEY (assignment_id);


--
-- Name: device device_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.device
    ADD CONSTRAINT device_pkey PRIMARY KEY (device_id);


--
-- Name: device device_serial_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.device
    ADD CONSTRAINT device_serial_no_key UNIQUE (serial_no);


--
-- Name: notification notification_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification
    ADD CONSTRAINT notification_pkey PRIMARY KEY (notification_id);


--
-- Name: payment payment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment
    ADD CONSTRAINT payment_pkey PRIMARY KEY (payment_id);


--
-- Name: payment payment_request_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment
    ADD CONSTRAINT payment_request_id_key UNIQUE (request_id);


--
-- Name: quote quote_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.quote
    ADD CONSTRAINT quote_pkey PRIMARY KEY (quote_id);


--
-- Name: service_request service_request_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_request
    ADD CONSTRAINT service_request_pkey PRIMARY KEY (request_id);


--
-- Name: status_history status_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.status_history
    ADD CONSTRAINT status_history_pkey PRIMARY KEY (history_id);


--
-- Name: quote uq_quote_request_version; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.quote
    ADD CONSTRAINT uq_quote_request_version UNIQUE (request_id, version);


--
-- Name: idx_assignment_request_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_assignment_request_time ON public.assignment_history USING btree (request_id, changed_at);


--
-- Name: idx_device_customer; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_device_customer ON public.device USING btree (customer_id);


--
-- Name: idx_history_request_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_history_request_time ON public.status_history USING btree (request_id, changed_at);


--
-- Name: idx_notification_user_unread; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notification_user_unread ON public.notification USING btree (user_id, read_at);


--
-- Name: idx_quote_status_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_quote_status_created ON public.quote USING btree (status, created_at);


--
-- Name: idx_request_device; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_request_device ON public.service_request USING btree (device_id);


--
-- Name: idx_request_technician_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_request_technician_status ON public.service_request USING btree (technician_id, status);


--
-- Name: uq_quote_active; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_quote_active ON public.quote USING btree (request_id) WHERE ((status)::text <> 'SUPERSEDED'::text);


--
-- Name: assignment_history trg_assignment_insert; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_assignment_insert BEFORE INSERT ON public.assignment_history FOR EACH ROW EXECUTE FUNCTION public.fn_assignment_insert();


--
-- Name: assignment_history trg_assignment_no_truncate; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_assignment_no_truncate BEFORE TRUNCATE ON public.assignment_history FOR EACH STATEMENT EXECUTE FUNCTION public.fn_audit_readonly();


--
-- Name: assignment_history trg_assignment_readonly; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_assignment_readonly BEFORE DELETE OR UPDATE ON public.assignment_history FOR EACH ROW EXECUTE FUNCTION public.fn_audit_readonly();


--
-- Name: device trg_device_owner_role; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_device_owner_role BEFORE INSERT OR UPDATE OF customer_id ON public.device FOR EACH ROW EXECUTE FUNCTION public.fn_device_owner_role();


--
-- Name: status_history trg_history_insert; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_history_insert BEFORE INSERT ON public.status_history FOR EACH ROW EXECUTE FUNCTION public.fn_history_insert();


--
-- Name: status_history trg_history_no_truncate; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_history_no_truncate BEFORE TRUNCATE ON public.status_history FOR EACH STATEMENT EXECUTE FUNCTION public.fn_history_readonly();


--
-- Name: status_history trg_history_no_update_delete; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_history_no_update_delete BEFORE DELETE OR UPDATE ON public.status_history FOR EACH ROW EXECUTE FUNCTION public.fn_history_readonly();


--
-- Name: notification trg_notification_update; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_notification_update BEFORE UPDATE ON public.notification FOR EACH ROW EXECUTE FUNCTION public.fn_notification_update();


--
-- Name: payment trg_notify_payment; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_notify_payment AFTER INSERT ON public.payment FOR EACH ROW EXECUTE FUNCTION public.fn_notify_payment();


--
-- Name: quote trg_notify_quote_revision; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_notify_quote_revision AFTER INSERT ON public.quote FOR EACH ROW EXECUTE FUNCTION public.fn_notify_quote_revision();


--
-- Name: assignment_history trg_notify_reassignment; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_notify_reassignment AFTER INSERT ON public.assignment_history FOR EACH ROW EXECUTE FUNCTION public.fn_notify_reassignment();


--
-- Name: status_history trg_notify_status; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_notify_status AFTER INSERT ON public.status_history FOR EACH ROW EXECUTE FUNCTION public.fn_notify_status();


--
-- Name: payment trg_payment_insert; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_payment_insert BEFORE INSERT ON public.payment FOR EACH ROW EXECUTE FUNCTION public.fn_payment_insert();


--
-- Name: payment trg_payment_no_truncate; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_payment_no_truncate BEFORE TRUNCATE ON public.payment FOR EACH STATEMENT EXECUTE FUNCTION public.fn_audit_readonly();


--
-- Name: payment trg_payment_readonly; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_payment_readonly BEFORE DELETE OR UPDATE ON public.payment FOR EACH ROW EXECUTE FUNCTION public.fn_audit_readonly();


--
-- Name: quote trg_quote_insert; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_quote_insert BEFORE INSERT ON public.quote FOR EACH ROW EXECUTE FUNCTION public.fn_quote_insert();


--
-- Name: quote trg_quote_no_delete; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_quote_no_delete BEFORE DELETE ON public.quote FOR EACH ROW EXECUTE FUNCTION public.fn_quote_no_delete();


--
-- Name: quote trg_quote_revision_complete; Type: TRIGGER; Schema: public; Owner: -
--

CREATE CONSTRAINT TRIGGER trg_quote_revision_complete AFTER UPDATE OF status ON public.quote DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.fn_quote_revision_complete();


--
-- Name: quote trg_quote_update; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_quote_update BEFORE UPDATE ON public.quote FOR EACH ROW EXECUTE FUNCTION public.fn_quote_update();


--
-- Name: service_request trg_request_assignment_complete; Type: TRIGGER; Schema: public; Owner: -
--

CREATE CONSTRAINT TRIGGER trg_request_assignment_complete AFTER UPDATE OF technician_id ON public.service_request DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.fn_request_assignment_complete();


--
-- Name: service_request trg_request_history_complete; Type: TRIGGER; Schema: public; Owner: -
--

CREATE CONSTRAINT TRIGGER trg_request_history_complete AFTER INSERT OR UPDATE OF status ON public.service_request DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.fn_request_history_complete();


--
-- Name: service_request trg_request_insert; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_request_insert BEFORE INSERT ON public.service_request FOR EACH ROW EXECUTE FUNCTION public.fn_request_insert();


--
-- Name: service_request trg_request_update; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_request_update BEFORE UPDATE ON public.service_request FOR EACH ROW EXECUTE FUNCTION public.fn_request_update();


--
-- Name: assignment_history assignment_history_changed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.assignment_history
    ADD CONSTRAINT assignment_history_changed_by_fkey FOREIGN KEY (changed_by) REFERENCES public.app_user(user_id);


--
-- Name: assignment_history assignment_history_new_technician_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.assignment_history
    ADD CONSTRAINT assignment_history_new_technician_id_fkey FOREIGN KEY (new_technician_id) REFERENCES public.app_user(user_id);


--
-- Name: assignment_history assignment_history_old_technician_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.assignment_history
    ADD CONSTRAINT assignment_history_old_technician_id_fkey FOREIGN KEY (old_technician_id) REFERENCES public.app_user(user_id);


--
-- Name: assignment_history assignment_history_request_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.assignment_history
    ADD CONSTRAINT assignment_history_request_id_fkey FOREIGN KEY (request_id) REFERENCES public.service_request(request_id);


--
-- Name: device device_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.device
    ADD CONSTRAINT device_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.app_user(user_id);


--
-- Name: notification notification_request_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification
    ADD CONSTRAINT notification_request_id_fkey FOREIGN KEY (request_id) REFERENCES public.service_request(request_id);


--
-- Name: notification notification_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification
    ADD CONSTRAINT notification_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.app_user(user_id);


--
-- Name: payment payment_received_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment
    ADD CONSTRAINT payment_received_by_fkey FOREIGN KEY (received_by) REFERENCES public.app_user(user_id);


--
-- Name: payment payment_request_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment
    ADD CONSTRAINT payment_request_id_fkey FOREIGN KEY (request_id) REFERENCES public.service_request(request_id);


--
-- Name: quote quote_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.quote
    ADD CONSTRAINT quote_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.app_user(user_id);


--
-- Name: quote quote_request_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.quote
    ADD CONSTRAINT quote_request_id_fkey FOREIGN KEY (request_id) REFERENCES public.service_request(request_id);


--
-- Name: service_request service_request_device_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_request
    ADD CONSTRAINT service_request_device_id_fkey FOREIGN KEY (device_id) REFERENCES public.device(device_id);


--
-- Name: service_request service_request_technician_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_request
    ADD CONSTRAINT service_request_technician_id_fkey FOREIGN KEY (technician_id) REFERENCES public.app_user(user_id);


--
-- Name: status_history status_history_changed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.status_history
    ADD CONSTRAINT status_history_changed_by_fkey FOREIGN KEY (changed_by) REFERENCES public.app_user(user_id);


--
-- Name: status_history status_history_request_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.status_history
    ADD CONSTRAINT status_history_request_id_fkey FOREIGN KEY (request_id) REFERENCES public.service_request(request_id);


--
-- PostgreSQL database dump complete
--

\unrestrict 5dWr9aMehlum6ftOsgvXzFaYxYDwvlgxTWGCgr0sH7diudvCCiQ0CzJpWEAeie5

