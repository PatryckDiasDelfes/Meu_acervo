#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

: "${SUPABASE_URL:?Defina SUPABASE_URL nas variáveis do projeto web}"
: "${SUPABASE_PUBLISHABLE_KEY:?Defina SUPABASE_PUBLISHABLE_KEY nas variáveis do projeto web}"
: "${API_BASE_URL:?Defina API_BASE_URL nas variáveis do projeto web}"

flutter_version="$(cat ../../.flutter-version)"
sdk_dir="$(mktemp -d)"
trap 'rm -rf -- "$sdk_dir"' EXIT

git clone --depth 1 --branch "$flutter_version" https://github.com/flutter/flutter.git "$sdk_dir/flutter"
flutter="$sdk_dir/flutter/bin/flutter"

"$flutter" pub get --enforce-lockfile
"$flutter" build web --no-pub --no-web-resources-cdn \
  --dart-define="SUPABASE_URL=$SUPABASE_URL" \
  --dart-define="SUPABASE_PUBLISHABLE_KEY=$SUPABASE_PUBLISHABLE_KEY" \
  --dart-define="API_BASE_URL=$API_BASE_URL"
