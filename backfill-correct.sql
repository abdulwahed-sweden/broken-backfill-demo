-- The same migration, done from the rate that was in force when the
-- invoice was issued.
--
-- This is only possible because the rate is held as a history with
-- effective dates. A lookup table that is updated in place has already
-- destroyed the information this backfill needs.

ALTER TABLE invoices ADD COLUMN IF NOT EXISTS rate_applied NUMERIC(5,2);

UPDATE invoices i
   SET rate_applied = h.percent
  FROM tax_rate_history h
 WHERE h.country = 'SE'
   AND i.issued_on >= h.effective_from
   AND (h.effective_to IS NULL OR i.issued_on < h.effective_to);
