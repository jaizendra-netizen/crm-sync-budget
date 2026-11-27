#!/bin/sh
# Made-up record counts, for illustration only.
set -e
cd "$(dirname "$0")/.."
perl bin/crm-sync-budget load --records 12000 --seats 3 --pipedrive-plan growth --hubspot-plan starter
perl bin/crm-sync-budget load --records 4000 --pipedrive-plan lite --hubspot-plan enterprise --companies
