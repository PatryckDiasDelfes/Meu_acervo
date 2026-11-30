#!/bin/sh
set -eu

cd "$(dirname "$0")/../.."
./tooling/dev/upgrade-v06.sh

installed=$(docker compose -f tooling/dev/compose.yaml exec -T db \
  psql -U postgres -At -v ON_ERROR_STOP=1 \
  -c "select to_regclass('system.account_deletion_requests') is not null")
if [ "$installed" = 'f' ]; then
  docker compose -f tooling/dev/compose.yaml exec -T db psql -U postgres -1 -v ON_ERROR_STOP=1 \
    < supabase/migrations/20261127001300_account_privacy.sql
fi
