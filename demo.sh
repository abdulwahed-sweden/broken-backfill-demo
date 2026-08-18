#!/bin/sh
# See the failure and the repair.
cd "$(dirname "$0")"
. ./db.sh
run schema.sql

echo
echo "=============================================================="
echo " 1. TWO INVOICES, ISSUED AND PAID AT 20%"
echo "=============================================================="
q "SELECT * FROM report_by_lookup"
echo "  Reported and charged agree. Everything is fine."

echo
echo "=============================================================="
echo " 2. THE RATE CHANGES TO 25%.  Nothing else is touched."
echo "=============================================================="
run rate-change.sql
q "SELECT * FROM report_by_lookup"
echo "  Last year's invoices now report totals nobody ever paid."
echo "  No migration ran. No error. The archive changed because the"
echo "  report asks the lookup table a question about today."

echo
echo "=============================================================="
echo " 3. THE FIX, DONE THE OBVIOUS WAY:  store the rate on the invoice"
echo "=============================================================="
run backfill-naive.sql
echo "  Migration applied. Rows updated: $(val 'SELECT count(*) FROM invoices WHERE rate_applied IS NOT NULL'). No errors."
echo "  Now the check that a migration has to pass:"
echo
run check.sql || true
echo
echo "  The migration succeeded and the data is wrong. Two invoices now"
echo "  claim they were charged 25%. They were not."

echo
echo "=============================================================="
echo " 4. THE SAME MIGRATION, FROM THE RATE THAT WAS IN FORCE"
echo "=============================================================="
run schema.sql
run rate-change.sql
run backfill-correct.sql
run check.sql
q "SELECT reference, issued_on, rate_applied, (total_cents/100.0)::numeric(12,2) AS charged FROM invoices ORDER BY issued_on"

echo "=============================================================="
echo " 5. AND NOW THE RATE CAN CHANGE AGAIN"
echo "=============================================================="
q "UPDATE tax_rates SET percent = 30.00 WHERE country = 'SE'"
q "SELECT reference, rate_applied, (net_cents*(1+rate_applied/100)/100.0)::numeric(12,2) AS total_from_record FROM invoices ORDER BY issued_on"
echo "  The rate is 30% today. Not one historical total moved."
echo
