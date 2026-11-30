#!/bin/sh
set -eu

cd "$(dirname "$0")/../.."
./tooling/dev/upgrade-v03.sh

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

apply catalog.publication_requests 20261127000600_catalog_contributions.sql
apply social.activities 20261127000700_social_feed.sql
