create table collection.item_valuations (
  id uuid primary key default gen_random_uuid(),
  copy_id uuid not null,
  owner_id uuid not null,
  min_value numeric(12,2),
  avg_value numeric(12,2),
  max_value numeric(12,2),
  condition text,
  source text,
  status text not null default 'ok' check (status in ('ok', 'failed', 'pending')),
  queried_at timestamptz not null default now(),
  foreign key (copy_id, owner_id) references collection.copies(id, owner_id)
);

create index item_valuations_copy on collection.item_valuations(copy_id, queried_at desc);
alter table collection.item_valuations enable row level security;
create policy own_valuations on collection.item_valuations to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert on collection.item_valuations to meu_acervo_api;
