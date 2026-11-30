grant usage on schema loans, gamification to meu_acervo_api;

create table collection.shelves (
  id uuid primary key,
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  acervo_id uuid not null,
  name text not null check (length(btrim(name)) between 1 and 120),
  foreign key (acervo_id, owner_id) references collection.acervos(id, owner_id),
  unique(id, owner_id)
);
alter table collection.copies add unique (id, owner_id);
create table collection.copy_locations (
  copy_id uuid primary key,
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  shelf_id uuid not null,
  foreign key (copy_id, owner_id) references collection.copies(id, owner_id),
  foreign key (shelf_id, owner_id) references collection.shelves(id, owner_id)
);

alter table collection.shelves enable row level security;
alter table collection.copy_locations enable row level security;
create policy own_shelves on collection.shelves to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
create policy own_locations on collection.copy_locations to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert on collection.shelves to meu_acervo_api;
grant select, insert, update (shelf_id) on collection.copy_locations to meu_acervo_api;
create index shelves_owner_acervo on collection.shelves(owner_id, acervo_id);

create table loans.loans (
  id uuid primary key,
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  borrower_id uuid not null check (borrower_id <> owner_id),
  copy_id uuid not null,
  title text not null,
  edition text not null,
  state text not null default 'pending_receipt'
    check (state in ('pending_receipt','borrowed','return_requested','returned')),
  changed_at timestamptz not null default now(),
  foreign key(copy_id,owner_id) references collection.copies(id,owner_id)
);
create unique index one_open_loan_per_copy on loans.loans(copy_id) where state <> 'returned';
create index loans_lender on loans.loans(owner_id, changed_at desc);
create index loans_borrower on loans.loans(borrower_id, changed_at desc);

alter table loans.loans enable row level security;
create policy read_own_loans on loans.loans for select to meu_acervo_api using (
  nullif(current_setting('meu_acervo.account_id', true), '')::uuid in (owner_id, borrower_id)
);
create policy start_own_loan on loans.loans for insert to meu_acervo_api with check (
  owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid and state = 'pending_receipt'
);
create policy change_own_loans on loans.loans for update to meu_acervo_api using (
  nullif(current_setting('meu_acervo.account_id', true), '')::uuid in (owner_id, borrower_id)
);
grant select, insert, update(state, changed_at) on loans.loans to meu_acervo_api;

create function loans.account_exists(account_id uuid) returns boolean
language plpgsql stable security definer set search_path = '' as $$
begin
  return exists(select 1 from auth.users where id = account_id);
end;
$$;
revoke all on function loans.account_exists(uuid) from public;
grant execute on function loans.account_exists(uuid) to meu_acervo_api;

create table gamification.mascots (
  id text primary key,
  name text not null,
  breed text not null,
  coat text not null,
  personality text not null,
  is_active boolean not null default true,
  is_available_for_assignment boolean not null default true
);
create table gamification.account_mascots (
  owner_id uuid primary key default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  mascot_id text not null references gamification.mascots(id)
);
alter table gamification.mascots enable row level security;
alter table gamification.account_mascots enable row level security;
create policy inspect_mascots on gamification.mascots for select to meu_acervo_api using (true);
create policy own_mascot on gamification.account_mascots to meu_acervo_api using (
  owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
);
grant select on gamification.mascots to meu_acervo_api;
grant select, insert on gamification.account_mascots to meu_acervo_api;

insert into gamification.mascots(id,name,breed,coat,personality) values
  ('mina','Mina','Siamês','Creme','Curiosa, fareja mistérios antes de abrir o livro.'),
  ('nilo','Nilo','Maine Coon','Ruivo','Calmo, gosta de histórias longas.'),
  ('bento','Bento','British Shorthair','Cinza-azulado','Observador, sempre escolhe um lugar alto na estante.'),
  ('zuri','Zuri','Bombaim','Preto','Aventureira, vira a página sem medo.'),
  ('oliva','Oliva','Angorá','Branco','Sociável, adora companhia nas sessões de leitura.');
