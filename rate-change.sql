-- The rate goes from 20% to 25%. Applied the ordinary way: the lookup row
-- is updated, and the next invoice is charged at the new rate.
--
-- Nothing here is wrong. This is how a rate change arrives.
UPDATE tax_rates SET percent = 25.00 WHERE country = 'SE';

INSERT INTO invoices (reference, issued_on, net_cents, tax_rate_id, total_cents)
VALUES ('INV-2026-001', DATE '2026-02-11', 100000, 1, 125000);
