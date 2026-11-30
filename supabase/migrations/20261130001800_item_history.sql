create table collection.item_condition_history (
  id uuid primary key default gen_random_uuid(),
  copy_id uuid not null,
  owner_id uuid not null,
  condition text not null,
  note text,
  recorded_at timestamptz not null default now(),
  foreign key (copy_id, owner_id) references collection.copies(id, owner_id)
);

create index item_condition_copy on collection.item_condition_history(copy_id, recorded_at desc);
alter table collection.item_condition_history enable row level security;
create policy own_condition_history on collection.item_condition_history to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert on collection.item_condition_history to meu_acervo_api;

create table collection.acquisition_history (
  id uuid primary key default gen_random_uuid(),
  copy_id uuid not null,
  owner_id uuid not null,
  origin text,
  paid_value numeric(12,2),
  acquired_at date,
  note text,
  recorded_at timestamptz not null default now(),
  foreign key (copy_id, owner_id) references collection.copies(id, owner_id)
);

create index acquisition_history_copy on collection.acquisition_history(copy_id, recorded_at desc);
alter table collection.acquisition_history enable row level security;
create policy own_acquisition_history on collection.acquisition_history to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert on collection.acquisition_history to meu_acervo_api;
