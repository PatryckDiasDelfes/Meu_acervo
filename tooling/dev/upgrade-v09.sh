#!/bin/sh
set -eu

cd "$(dirname "$0")/../.."
./tooling/dev/upgrade-v08.sh

installed=$(docker compose -f tooling/dev/compose.yaml exec -T db \
  psql -U postgres -At -v ON_ERROR_STOP=1 \
  -c "select to_regprocedure('system.premium_account_legacy(uuid)') is not null")
if [ "$installed" = 'f' ]; then
  docker compose -f tooling/dev/compose.yaml exec -T db psql -U postgres -1 -v ON_ERROR_STOP=1 \
    < supabase/migrations/20261128001500_premium_account_lookup.sql
fi
