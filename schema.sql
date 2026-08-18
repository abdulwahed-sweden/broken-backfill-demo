-- Invoices, a tax rate, and a rate change.
--
-- Re-running this file resets everything.

SET client_min_messages TO warning;

DROP TABLE IF EXISTS invoices CASCADE;
DROP TABLE IF EXISTS tax_rates CASCADE;
DROP TABLE IF EXISTS tax_rate_history CASCADE;

-- ---- The lookup table, as most systems hold it -----------------------
--
-- One row per country. When the rate changes, the row is updated. This is
-- the ordinary design, and it is where the problem starts: the table says
-- what the rate IS, and nothing says what it WAS.
CREATE TABLE tax_rates (
    id      BIGSERIAL PRIMARY KEY,
    country TEXT NOT NULL UNIQUE,
    percent NUMERIC(5,2) NOT NULL
);
INSERT INTO tax_rates (country, percent) VALUES ('SE', 20.00);

-- ---- The same rate, as a history -------------------------------------
--
-- Versions, never updated in place. Each one knows when it applied. This
-- is what makes a correct backfill possible at all.
CREATE TABLE tax_rate_history (
    id             BIGSERIAL PRIMARY KEY,
    country        TEXT NOT NULL,
    percent        NUMERIC(5,2) NOT NULL,
    effective_from DATE NOT NULL,
    effective_to   DATE,
    CONSTRAINT one_version_per_start UNIQUE (country, effective_from),
    CONSTRAINT range_is_forward CHECK (effective_to IS NULL OR effective_to > effective_from)
);
INSERT INTO tax_rate_history (country, percent, effective_from, effective_to) VALUES
    ('SE', 20.00, DATE '2020-01-01', DATE '2026-01-01'),
    ('SE', 25.00, DATE '2026-01-01', NULL);

-- ---- The invoices ----------------------------------------------------

CREATE TABLE invoices (
    id          BIGSERIAL PRIMARY KEY,
    reference   TEXT NOT NULL,
    issued_on   DATE NOT NULL,
    net_cents   BIGINT NOT NULL,
    tax_rate_id BIGINT NOT NULL REFERENCES tax_rates(id),
    -- What the customer was actually charged, written once, at the time.
    -- This column is the only thing in the schema that remembers.
    total_cents BIGINT NOT NULL
);

-- Two invoices, issued and paid while the rate was 20%.
INSERT INTO invoices (reference, issued_on, net_cents, tax_rate_id, total_cents) VALUES
    ('INV-2025-001', DATE '2025-03-04', 100000, 1, 120000),
    ('INV-2025-002', DATE '2025-09-18', 250000, 1, 300000);

-- What the reports read. It asks the lookup table what the rate is, which
-- is not the same question as what this invoice was charged.
CREATE VIEW report_by_lookup AS
SELECT i.reference,
       i.issued_on,
       (i.net_cents / 100.0)::numeric(12,2)   AS net,
       t.percent                              AS rate_used_now,
       ((i.net_cents * (1 + t.percent / 100)) / 100.0)::numeric(12,2) AS total_reported,
       (i.total_cents / 100.0)::numeric(12,2) AS total_charged
FROM invoices i
JOIN tax_rates t ON t.id = i.tax_rate_id
ORDER BY i.issued_on;
