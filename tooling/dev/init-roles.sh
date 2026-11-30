#!/bin/sh
set -eu

psql --username postgres --set ON_ERROR_STOP=1 \
  --set "auth_password=$AUTH_DATABASE_PASSWORD" \
  --set "backend_password=$BACKEND_DATABASE_PASSWORD" <<'SQL'
create role supabase_auth_admin login password :'auth_password';
create schema auth authorization supabase_auth_admin;
alter role supabase_auth_admin set search_path to auth, public;
create role meu_acervo_backend login noinherit password :'backend_password';
grant meu_acervo_api to meu_acervo_backend;
SQL
