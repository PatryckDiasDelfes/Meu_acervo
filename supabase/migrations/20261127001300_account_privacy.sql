create table system.account_deletion_requests (
  owner_id uuid primary key default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  requested_at timestamptz not null default now()
);
alter table system.account_deletion_requests enable row level security;
create policy own_deletion_request on system.account_deletion_requests to meu_acervo_api
using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert, delete on system.account_deletion_requests to meu_acervo_api;
