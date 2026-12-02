-- hookgeek initial schema.
--
-- accounts + api_keys give multi-account self-hosting without any outside identity
-- provider: a key is just a random token whose SHA-256 hash is stored, scoped to an
-- account. webhook_listeners and webhook_payloads are unchanged from the original
-- single-tenant design, just scoped to account_id.

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TABLE accounts (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email       TEXT NOT NULL,
    name        TEXT,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE UNIQUE INDEX idx_accounts_email ON accounts(lower(email));

CREATE TRIGGER accounts_updated_at
    BEFORE UPDATE ON accounts
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

-- Per-account bearer keys. Only a hash is stored; the plaintext key is shown once,
-- at creation time (startup bootstrap or `npm run create-key`).
CREATE TABLE api_keys (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id    UUID NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    token_hash    TEXT UNIQUE NOT NULL,     -- sha256(plaintext), hex
    label         TEXT,                     -- e.g. "Mac app" or "CI"
    last_used_at  TIMESTAMPTZ,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    revoked_at    TIMESTAMPTZ
);
CREATE INDEX idx_api_keys_account ON api_keys(account_id);

CREATE TABLE webhook_listeners (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id           UUID NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    listener_token       TEXT UNIQUE NOT NULL,
    name                 TEXT NOT NULL,
    description          TEXT,
    is_enabled           BOOLEAN NOT NULL DEFAULT true,
    notification_config  JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_listeners_account ON webhook_listeners(account_id);
CREATE INDEX idx_listeners_token ON webhook_listeners(listener_token);
CREATE INDEX idx_listeners_enabled ON webhook_listeners(is_enabled) WHERE is_enabled = true;

CREATE TRIGGER webhook_listeners_updated_at
    BEFORE UPDATE ON webhook_listeners
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE webhook_payloads (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    listener_id   UUID NOT NULL REFERENCES webhook_listeners(id) ON DELETE CASCADE,
    method        TEXT NOT NULL,
    headers       JSONB,
    query_params  JSONB,
    body          JSONB,
    raw_body      TEXT,
    source_ip     TEXT,
    received_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    delivered_at  TIMESTAMPTZ
);
CREATE INDEX idx_payloads_listener ON webhook_payloads(listener_id);
CREATE INDEX idx_payloads_undelivered
    ON webhook_payloads(received_at)
    WHERE delivered_at IS NULL;
CREATE INDEX idx_payloads_received ON webhook_payloads(received_at);
