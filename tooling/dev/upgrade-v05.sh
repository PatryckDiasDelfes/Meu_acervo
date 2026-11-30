#!/bin/sh
set -eu

cd "$(dirname "$0")/../.."
./tooling/dev/upgrade-v04.sh

apply() {
  marker=$1
  migration=$2
  exists=$(docker compose -f tooling/dev/compose.yaml exec -T db \
    psql -U postgres -At -v ON_ERROR_STOP=1 -c "select to_regclass('$marker') is not null")
  if [ "$exists" = 'f' ]; then
    docker compose -f tooling/dev/compose.yaml exec -T db \
      psql -U postgres -1 -v ON_ERROR_STOP=1 < "supabase/migrations/$migration"
  fi
}

apply catalog.correction_requests 20261127000800_editions_and_progression.sql
apply social.comments 20261127000900_social_interactions.sql
apply system.mp_receipts 20261127001000_mercado_pago.sql

index_definition=$(docker compose -f tooling/dev/compose.yaml exec -T db psql -U postgres -At -v ON_ERROR_STOP=1 \
  -c "select pg_get_indexdef('system.one_mp_open_subscription'::regclass)")
if ! printf '%s\n' "$index_definition" | grep -q '(owner_id, test_mode)'; then
  docker compose -f tooling/dev/compose.yaml exec -T db psql -U postgres -1 -v ON_ERROR_STOP=1 \
    < supabase/migrations/20261127001100_separate_billing_modes.sql
fi
