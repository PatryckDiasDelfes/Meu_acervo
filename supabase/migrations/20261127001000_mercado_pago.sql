grant usage on schema system to meu_acervo_api;
create table system.mp_subscriptions (
  reference uuid primary key default gen_random_uuid(),
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  provider_id text unique,
  checkout_url text,
  amount_cents integer not null check (amount_cents > 0),
  frequency integer not null check (frequency between 1 and 365),
  frequency_unit text not null check (frequency_unit in ('days','months')),
  test_mode boolean not null,
  status text not null default 'creating'
    check (status in ('creating','pending','authorized','paused','cancelled','failed')),
  provider_updated_at timestamptz,
  created_at timestamptz not null default now(),
  unique(reference,owner_id)
);
create unique index one_mp_open_subscription on system.mp_subscriptions(owner_id)
where status not in ('cancelled','failed');

create table system.mp_receipts (
  payment_id text primary key,
  reference uuid not null,
  owner_id uuid not null,
  valid_until timestamptz not null,
  approved boolean not null,
  provider_updated_at timestamptz not null,
  foreign key(reference,owner_id) references system.mp_subscriptions(reference,owner_id)
);
create index mp_receipts_entitlement on system.mp_receipts(owner_id, valid_until) where approved;

alter table system.mp_subscriptions enable row level security;
alter table system.mp_receipts enable row level security;
create policy own_mp_subscription on system.mp_subscriptions for select to meu_acervo_api using (
  owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid
  or current_setting('meu_acervo.billing_webhook',true)='yes'
);
create policy make_mp_reservation on system.mp_subscriptions for insert to meu_acervo_api with check (
  owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid
  and status='creating' and provider_id is null and checkout_url is null and provider_updated_at is null
);
create policy synchronize_mp_subscription on system.mp_subscriptions for update to meu_acervo_api using (
  current_setting('meu_acervo.billing_webhook',true)='yes'
) with check (current_setting('meu_acervo.billing_webhook',true)='yes');
create policy own_mp_receipt on system.mp_receipts for select to meu_acervo_api using (
  owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid
  or current_setting('meu_acervo.billing_webhook',true)='yes'
);
create policy synchronize_mp_receipt on system.mp_receipts for all to meu_acervo_api using (
  current_setting('meu_acervo.billing_webhook',true)='yes'
) with check (current_setting('meu_acervo.billing_webhook',true)='yes');

grant select,insert,update(provider_id,checkout_url,status,provider_updated_at)
  on system.mp_subscriptions to meu_acervo_api;
grant select,insert,update(approved,provider_updated_at) on system.mp_receipts to meu_acervo_api;
