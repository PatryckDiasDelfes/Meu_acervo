#!/bin/sh
set -eu

cd "$(dirname "$0")/../.."

apply() {
  table=$1
  migration=$2
  exists=$(docker compose -f tooling/dev/compose.yaml exec -T db \
    psql -U postgres -At -v ON_ERROR_STOP=1 -c "select to_regclass('$table') is not null")
  if [ "$exists" = 'f' ]; then
    docker compose -f tooling/dev/compose.yaml exec -T db \
      psql -U postgres -1 -v ON_ERROR_STOP=1 < "supabase/migrations/$migration"
  fi
}

apply reading.chapter_marks 20261127000200_reading.sql
apply collection.shelves 20261127000300_organization.sql
apply collection.imported_copy_origins 20261127000400_portability.sql
apply notifications.loan_events 20261127000500_loan_notifications.sql

docker compose -f tooling/dev/compose.yaml exec -T db \
  psql -U postgres -1 -v ON_ERROR_STOP=1 < supabase/seed/dev.sql
