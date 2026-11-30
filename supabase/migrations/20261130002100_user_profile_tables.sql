create table system.user_privacy_settings (
  owner_id uuid primary key default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  profile_public boolean not null default false,
  collection_public boolean not null default false,
  reading_history_public boolean not null default false,
  feed_public boolean not null default false,
  reviews_public boolean not null default false,
  updated_at timestamptz not null default now()
);

alter table system.user_privacy_settings enable row level security;
create policy own_privacy on system.user_privacy_settings to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert, update on system.user_privacy_settings to meu_acervo_api;

create table system.user_interests (
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  genre text not null,
  primary key (owner_id, genre)
);

alter table system.user_interests enable row level security;
create policy own_interests on system.user_interests to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert, delete on system.user_interests to meu_acervo_api;
