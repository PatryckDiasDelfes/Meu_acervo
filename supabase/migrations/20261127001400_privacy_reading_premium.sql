create table reading.rereads (
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id',true),'')::uuid,
  chapter_id uuid not null references catalog.chapters(id),
  read_on date not null,
  primary key (owner_id,chapter_id,read_on)
);
alter table reading.rereads enable row level security;
create policy own_rereads on reading.rereads to meu_acervo_api using (
  owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid
);
grant select,insert,delete on reading.rereads to meu_acervo_api;
alter table reading.manual_pages add column daily_total boolean not null default false;

create table system.premium_grants (
  owner_id uuid primary key,
  valid_until timestamptz not null
);
-- GoTrue initializes auth.users after this migration in the development Compose stack.
create or replace function system.require_premium_grant_account() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  perform 1 from auth.users where id=new.owner_id for key share;
  if not found then
    raise foreign_key_violation using message='Account not found';
  end if;
  return new;
end;
$$;
revoke all on function system.require_premium_grant_account() from public;
create trigger require_premium_grant_account before insert or update on system.premium_grants
for each row execute function system.require_premium_grant_account();
create table system.premium_audit (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid not null,
  target_id uuid not null,
  changed_at timestamptz not null default now(),
  valid_until timestamptz
);
alter table system.premium_grants enable row level security;
alter table system.premium_audit enable row level security;
create policy own_premium_grant on system.premium_grants for select to meu_acervo_api using (
  owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid
);
create policy manage_premium on system.premium_grants to meu_acervo_api using (
  current_setting('meu_acervo.premium_admin',true)='yes'
);
create policy audit_premium on system.premium_audit to meu_acervo_api using (
  current_setting('meu_acervo.premium_admin',true)='yes'
);
grant select,insert,update,delete on system.premium_grants to meu_acervo_api;
grant select,insert on system.premium_audit to meu_acervo_api;
create policy premium_admin_subscriptions on system.mp_subscriptions for select to meu_acervo_api
using (current_setting('meu_acervo.premium_admin',true)='yes');

-- Retain only a one-way revocation marker so existing access tokens cannot recreate data.
create table system.revoked_accounts (marker bytea primary key);
create function system.current_account_revoked() returns boolean
language sql security definer set search_path='' as $$
  select exists(select 1 from system.revoked_accounts
    where marker=pg_catalog.sha256(pg_catalog.uuid_send(
      nullif(current_setting('meu_acervo.account_id',true),'')::uuid)));
$$;
revoke all on function system.current_account_revoked() from public;
grant execute on function system.current_account_revoked() to meu_acervo_api;

create or replace function system.erase_current_account() returns void
language plpgsql security definer set search_path='' as $$
declare
  account uuid := nullif(current_setting('meu_acervo.account_id',true),'')::uuid;
  private_works uuid[] := array(select id from catalog.works where owner_id=account and publication='private');
  private_editions uuid[] := array(select id from catalog.editions where work_id=any(private_works));
  private_chapters uuid[] := array(select id from catalog.chapters where work_id=any(private_works));
  posts uuid[] := array(select id from social.activities where owner_id=account or reading_work=any(private_works));
begin
  if account is null then raise exception 'Missing account'; end if;
  perform 1 from auth.users where id=account for update;
  if exists(select 1 from system.mp_subscriptions where owner_id=account and status not in ('cancelled','failed')) then
    raise exception 'Open subscription';
  end if;

  delete from notifications.loan_events where owner_id=account or loan_id in
    (select id from loans.loans where owner_id=account or borrower_id=account);
  delete from loans.loans where owner_id=account or borrower_id=account;
  delete from collection.imported_copy_origins where owner_id=account;
  delete from collection.copy_locations where owner_id=account;
  delete from collection.shelves where owner_id=account;
  delete from collection.copies where owner_id=account;
  delete from collection.registrations where owner_id=account;
  delete from collection.acervos where owner_id=account;

  delete from social.reports where owner_id=account or activity_id=any(posts);
  update social.reports set reviewer_id=null where reviewer_id=account;
  delete from social.likes where owner_id=account or activity_id=any(posts);
  delete from social.comments where owner_id=account or activity_id=any(posts);
  delete from social.activities where id=any(posts);
  delete from social.blocks where owner_id=account or blocked_id=account;
  delete from social.follows where owner_id=account or followed_id=account;
  delete from social.preferences where owner_id=account;

  delete from reading.rereads where owner_id=account or chapter_id=any(private_chapters);
  delete from reading.chapter_marks where owner_id=account or chapter_id=any(private_chapters);
  delete from reading.manual_pages where owner_id=account;
  delete from reading.goals where owner_id=account;
  delete from gamification.chapter_xp where owner_id=account or chapter_id=any(private_chapters);
  delete from gamification.account_mascots where owner_id=account;
  delete from catalog.publication_requests where owner_id=account;
  update catalog.publication_requests set reviewer_id=null where reviewer_id=account;
  delete from catalog.correction_requests where owner_id=account or edition_id=any(private_editions);
  update catalog.correction_requests set reviewer_id=null where reviewer_id=account;
  delete from catalog.volume_chapters where work_id=any(private_works);
  delete from catalog.volumes where work_id=any(private_works);
  delete from catalog.chapters where id=any(private_chapters);
  delete from catalog.editions where id=any(private_editions);
  delete from catalog.works where id=any(private_works);
  update catalog.works set owner_id=null where owner_id=account;

  delete from system.mp_receipts where owner_id=account;
  delete from system.mp_subscriptions where owner_id=account;
  delete from system.premium_grants where owner_id=account;
  delete from system.premium_audit where actor_id=account or target_id=account;
  delete from system.account_deletion_requests where owner_id=account;
  delete from auth.users where id=account;
  insert into system.revoked_accounts values (pg_catalog.sha256(pg_catalog.uuid_send(account))) on conflict do nothing;
end;
$$;
revoke all on function system.erase_current_account() from public;
grant execute on function system.erase_current_account() to meu_acervo_api;
