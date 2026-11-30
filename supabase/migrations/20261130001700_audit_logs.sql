grant usage on schema system to meu_acervo_api;

create table system.audit_logs (
  id uuid primary key default gen_random_uuid(),
  account_id uuid,
  operation text not null,
  entity text not null,
  entity_id text,
  details jsonb,
  occurred_at timestamptz not null default now()
);

create index audit_logs_account on system.audit_logs(account_id, occurred_at desc);
create index audit_logs_entity on system.audit_logs(entity, entity_id);

alter table system.audit_logs enable row level security;
do $$
begin
  -- The standalone PostgreSQL development stack has no Supabase API roles.
  if exists (select 1 from pg_catalog.pg_roles where rolname = 'service_role') then
    grant usage on schema system to service_role;
    grant select on system.audit_logs to service_role;
  end if;
end;
$$;
-- Usuários comuns não consultam audit_logs.
-- Apenas service role tem acesso via backend privilegiado.
-- Nenhuma política pública é criada intencionalmente.

-- Função auxiliar para registrar operação (chamada por funções transacionais)
create function system.log_operation(
  p_account_id uuid,
  p_operation text,
  p_entity text,
  p_entity_id text default null,
  p_details jsonb default null
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  insert into system.audit_logs(account_id, operation, entity, entity_id, details)
  values (p_account_id, p_operation, p_entity, p_entity_id, p_details);
end;
$$;
revoke all on function system.log_operation(uuid, text, text, text, jsonb) from public;
