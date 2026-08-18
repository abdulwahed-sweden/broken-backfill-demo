-- The repair, done the obvious way.
--
-- Someone has noticed that reports move when the rate changes, and the fix
-- is right: store the rate on the invoice. This is the migration.
--
-- It runs clean. Every row is updated. No constraint is violated, no error
-- is raised, and the row counts match. It is also wrong: it copies the rate
-- as it is TODAY onto invoices issued years ago.

ALTER TABLE invoices ADD COLUMN IF NOT EXISTS rate_applied NUMERIC(5,2);

UPDATE invoices i
   SET rate_applied = t.percent
  FROM tax_rates t
 WHERE t.id = i.tax_rate_id;
