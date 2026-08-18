# The migration succeeded. Last year's numbers are wrong.

A tax rate goes from 20% to 25%. One row in a lookup table is updated, which is how a rate
change arrives. No migration runs, nothing errors — and every invoice issued last year now
reports a total the customer never paid.

Someone spots it and fixes it properly: store the rate on the invoice. That migration runs
clean, updates every row, violates no constraint. It also stamps today's rate onto invoices
from two years ago, and now the wrong numbers are written down instead of merely displayed.

**This is a synthetic demonstration of a general data-integrity failure class**, not anyone's
production system and not a copy of one. Made-up invoices, made-up rates, one throwaway
database.

## Run it

```sh
./demo.sh          # the failure, the wrong fix, and the right one
./test.sh          # the rule, asserted — 7 of 7 pass
./test.sh --naive  # the same suite against the obvious backfill — 2 assertions fail
```

Needs a Postgres. The scripts use a local one if they find it, honour `DATABASE_URL` if you
set one, and otherwise start one in Docker (`docker-compose.yml` included). Takes about a
second.

## What you just saw

**The report asks the wrong question.** It joins each invoice to the tax rate table and reads
`percent`. That column says what the rate *is*, and the invoice needs to know what it *was*.
While the two agree, nothing looks wrong — for years, possibly.

**The obvious fix makes it permanent.** Copying the rate onto the invoice is the correct
instinct. Copying it *from a table that no longer remembers* turns a display bug into a data
bug. Before the migration the archive was recoverable; afterwards it says 25% and means it.

**The correct backfill needs a history.** `tax_rate_history` holds each version with the dates
it applied, so the migration can ask which rate was in force on the day each invoice was
issued. A lookup table updated in place has already destroyed the information the backfill
needs — the repair has to start by reconstructing it.

## The check that decides

The invoice already records what the customer was charged. So any rate you backfill must
reproduce that number exactly:

```sql
WHERE rate_applied IS NULL
   OR net_cents * (1 + rate_applied / 100) <> total_cents
```

[`check.sql`](check.sql) runs that and refuses to pass if a single row disagrees. It is the
only thing in this repository that can tell the two migrations apart — both of them "worked".

Run it before the migration, run it after, and run it inside the same transaction so a failure
rolls the migration back. A migration is finished when the data still satisfies what the code
assumes, not when it completes without an error.

## The assertions

Seven, and two of them assert the *failure*: the rate change must move two historical totals,
and the naive backfill must run clean. If either stops happening, the demo is lying about the
problem.

> A record must keep meaning what it meant when it was written.

`./test.sh --naive` swaps in the obvious backfill and changes nothing else. The invoices end
up carrying 25.00, 25.00, 25.00 instead of 20.00, 20.00, 25.00, and revising the rate again
moves history a second time.

## Scope

Synthetic data, plain SQL, no application framework. Tax is the clearest example; the shape is
everywhere. Price bands, commission tiers, discount rules, credit limits, risk categories,
anything a report reads at display time instead of recording at write time. Merging two
duplicate customer records is the same failure wearing different clothes: history gets
re-pointed to a record that did not exist when the history was made.

I have built this properly in a production system on Rust and PostgreSQL, where the bounds a
record was interpreted against are copied onto it at write time, and where merging two records
re-points nothing — the duplicate gains a pointer to the survivor and every historical fact
keeps naming the record it was recorded against. That system is private and none of its code
appears here. This repository is an independent reconstruction of the failure.

---

If your reports for a closed period can change because someone edited a settings table, that
is worth knowing before an auditor finds it.
**Abdulwahed Mansour** · abdulwahed.sweden@gmail.com

All five reproductions in one place: https://github.com/abdulwahed-sweden
