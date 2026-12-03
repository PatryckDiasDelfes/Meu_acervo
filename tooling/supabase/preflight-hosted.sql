-- Meu Acervo — diagnóstico remoto do Supabase hospedado
-- SOMENTE LEITURA: não cria, altera ou remove roles, schemas, tabelas ou dados.
-- Execute no SQL Editor do projeto Supabase antes de aplicar qualquer migration.

-- 1. Confirma o banco e a versão do PostgreSQL.
select
  current_database() as database_name,
  current_user as connected_as,
  current_setting('server_version') as server_version;

-- 2. Inspeciona os papéis usados pela API e suas dependências.
-- A role meu_acervo_api foi criada manualmente no projeto remoto.
-- Não a remova antes de conferir os contadores abaixo.
select
  r.rolname,
  r.rolcanlogin,
  r.rolinherit,
  r.rolsuper,
  r.rolcreatedb,
  r.rolcreaterole,
  r.rolreplication,
  r.rolbypassrls,
  (
    select count(*)
    from pg_catalog.pg_shdepend d
    where d.refclassid = 'pg_catalog.pg_authid'::regclass
      and d.refobjid = r.oid
  ) as shared_dependency_count,
  (
    select count(*)
    from pg_catalog.pg_auth_members m
    where m.roleid = r.oid or m.member = r.oid
  ) as membership_count,
  (
    select count(*)
    from pg_catalog.pg_class c
    where c.relowner = r.oid
  ) as owned_relation_count,
  (
    select count(*)
    from pg_catalog.pg_proc p
    where p.proowner = r.oid
  ) as owned_function_count
from pg_catalog.pg_authid r
where r.rolname in ('meu_acervo_api', 'meu_acervo_backend')
order by r.rolname;

-- 3. Mostra se algum objeto dos domínios do app já existe no banco remoto.
select
  n.nspname as schema_name,
  count(c.oid) filter (
    where c.relkind in ('r', 'p', 'v', 'm', 'S', 'f')
  ) as relation_count
from pg_catalog.pg_namespace n
left join pg_catalog.pg_class c on c.relnamespace = n.oid
where n.nspname in (
  'catalog', 'collection', 'reading', 'social',
  'loans', 'gamification', 'notifications', 'system'
)
group by n.nspname
order by n.nspname;

-- 4. Confirma componentes gerenciados pelo Supabase e histórico de migrations.
select
  to_regclass('auth.users') as auth_users_table,
  to_regclass('supabase_migrations.schema_migrations') as migration_history_table;
