# crm-sync-budget

A small Perl command-line tool for the question behind the comparison
[HubSpot vs Pipedrive: API, Pricing and Setup Compared](https://www.onegtmlab.dev/tool-directory/compare/hubspot-vs-pipedrive):
if I load a given number of records into each CRM through its API, how many days and calls is that, given each one's published limits?

It uses only the limits that page states. The page reads "Verified 25 Oct 2026"; this tool's numbers were written from a read of the page on
**28 Nov 2026**. Vendors change limits, so check their own developer docs before you plan a sync. Perl 5.10 or later, core modules only.

## What it does

From the page:

- Pipedrive: a daily token budget per company of 30,000 x plan multiplier (Lite 1, Growth 2, Premium 5, Ultimate 7) x seats, shared by all users and
  integrations. No batch create and no upsert: one record per call, 5 tokens per add or update on v2. No unique key on domain or email, so search
  first, then create; each v2 search costs 20 tokens, with 10 searches per 2 seconds. Burst per token: 20, 40, 100 and 120 requests per 2 seconds by plan.
- HubSpot: batch create, update and upsert of 100 records per call. Per app per 10 seconds: 100 on Free and Starter, 190 on Professional and Enterprise.
  Per account per day: 250,000 on Free and Starter, 1,000,000 on Enterprise. Contacts dedupe on email; companies created through the API are not
  deduplicated by domain. Search is 5 requests per second per account.

For a load of N records it prints days, calls and a lower bound on seconds for both. Two limits of the model, stated so you do not over-read it:
the page gives no single daily figure for HubSpot Professional (its docs and product catalog differ), so the tool prints that instead of a day count,
and the page does not say how a batch call counts toward the daily limit, so the tool counts one batch call as one request.
It does not price either CRM; the page covers seat prices, MCP servers, webhooks and a migration write-up.

```bash
perl bin/crm-sync-budget load --records 12000 --seats 3 --pipedrive-plan growth --hubspot-plan starter
perl bin/crm-sync-budget load --records 4000 --pipedrive-plan lite --hubspot-plan enterprise --companies
```

## Test

```bash
prove -l t
```

The tests check each rule above (30,000 tokens x multiplier x seats, 25 tokens for search plus add, 10,000 records taking 9 days on one Lite seat,
100 records per HubSpot batch, the 250,000 a day cap, the Professional gap, one search per company at 5 a second). All record counts in `examples/`
are made up. MIT licensed.
