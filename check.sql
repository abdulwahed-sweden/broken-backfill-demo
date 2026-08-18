-- What a migration has to prove before it is allowed to count as finished.
--
-- The invoice already records what the customer was charged. So the rate we
-- just backfilled must reproduce that number exactly. If it does not, the
-- migration succeeded and the data is wrong.

\set QUIET on
\set VERBOSITY terse

SELECT reference,
       issued_on,
       rate_applied,
       (net_cents * (1 + rate_applied / 100) / 100.0)::numeric(12,2) AS total_implied,
       (total_cents / 100.0)::numeric(12,2)                          AS total_charged
FROM invoices
WHERE rate_applied IS NULL
   OR net_cents * (1 + rate_applied / 100) <> total_cents
ORDER BY issued_on;

DO $$
DECLARE bad int;
BEGIN
    SELECT count(*) INTO bad FROM invoices
     WHERE rate_applied IS NULL
        OR net_cents * (1 + rate_applied / 100) <> total_cents;
    IF bad > 0 THEN
        RAISE EXCEPTION 'MIGRATION CHECK FAILED: % invoice(s) no longer reproduce what was charged', bad;
    END IF;
    RAISE NOTICE 'migration check passed: every invoice still reproduces what was charged';
END
$$;
