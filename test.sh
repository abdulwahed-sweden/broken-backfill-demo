#!/bin/sh
# The rule, asserted.
#   ./test.sh          the correct backfill — 7 of 7 pass
#   ./test.sh --naive  the obvious backfill — the last 3 assertions fail
cd "$(dirname "$0")"
. ./db.sh

BACKFILL=backfill-correct.sql
[ "${1:-}" = "--naive" ] && { BACKFILL=backfill-naive.sql; echo "--- running the NAIVE backfill ---"; }

FAILED=0
check() {   # actual expected label
    if [ "$1" = "$2" ]; then echo "PASS  $3"
    else echo "FAIL  $3  (expected $2, got $1)"; FAILED=1; fi
}
check_script() {   # file expected-exit label
    set +e; run "$1" >/dev/null 2>&1; rc=$?; set -e
    if [ "$rc" -eq 0 ]; then got=passed; else got=failed; fi
    check "$got" "$2" "$3"
}

disagreeing="SELECT count(*) FROM report_by_lookup WHERE total_reported <> total_charged"

# 1 --------------------------------------------------------------------
run schema.sql
check "$(val "$disagreeing")" "0" "before the rate change, every report matches what was charged"

# 2 --------------------------------------------------------------------
# The failure, asserted. If this stops reproducing, the demo is lying.
run rate-change.sql
check "$(val "$disagreeing")" "2" "after the rate change, 2 historical invoices report a total nobody paid"

# 3 --------------------------------------------------------------------
# The migration itself does not fail. That is the whole problem.
check_script "$BACKFILL" "passed" "the backfill runs clean and updates every row"
check "$(val 'SELECT count(*) FROM invoices WHERE rate_applied IS NULL')" "0" \
      "every invoice has a rate after the migration"

# 4 --------------------------------------------------------------------
# Only the check knows the difference.
if [ "$BACKFILL" = "backfill-naive.sql" ]; then
    check_script check.sql "failed" "the migration check catches the naive backfill"
else
    check_script check.sql "passed" "the migration check passes"
fi

# 5 --------------------------------------------------------------------
check "$(val "SELECT string_agg(rate_applied::text, ',' ORDER BY issued_on) FROM invoices")" \
      "20.00,20.00,25.00" \
      "each invoice carries the rate that was in force when it was issued"

# 6 --------------------------------------------------------------------
q "UPDATE tax_rates SET percent = 30.00 WHERE country = 'SE'" >/dev/null
check "$(val "SELECT count(*) FROM invoices WHERE net_cents * (1 + rate_applied/100) <> total_cents")" "0" \
      "revising the lookup table again moves no historical total"

echo
[ "$FAILED" = 0 ] && echo "7 of 7 assertions passed." || echo "FAILURES above."
exit $FAILED
