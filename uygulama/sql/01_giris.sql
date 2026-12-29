-- Uygulama girişi için ek tablo. schema.sql ve seed.sql'den sonra çalışır.
-- Şifrenin kendisi değil yalnızca özeti (hash) saklanır; app_user değişmez.
CREATE TABLE user_credential (
    user_id        INTEGER   PRIMARY KEY REFERENCES app_user (user_id),
    password_hash  TEXT      NOT NULL CHECK (length(password_hash) > 20),
    updated_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);
