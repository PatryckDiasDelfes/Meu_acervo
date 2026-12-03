DO $migration$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_catalog.pg_roles
        WHERE rolname = 'meu_acervo_api'
    ) THEN
        EXECUTE 'CREATE ROLE meu_acervo_api NOLOGIN NOBYPASSRLS';

    ELSIF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_roles
        WHERE rolname = 'meu_acervo_api'
          AND (rolcanlogin OR rolbypassrls)
    ) THEN
        RAISE EXCEPTION
            'A role meu_acervo_api existe com propriedades incompatíveis.';
    END IF;
END;
$migration$;
grant usage on schema catalog, collection to meu_acervo_api;

create table catalog.works (
  id uuid primary key default gen_random_uuid(),
  title text not null check (length(btrim(title)) > 0),
  category text not null check (category in ('book', 'manga', 'comic'))
);

create table catalog.editions (
  id uuid primary key default gen_random_uuid(),
  work_id uuid not null references catalog.works(id),
  label text not null check (length(btrim(label)) > 0),
  publisher text,
  isbn text
);

create table collection.acervos (
  id uuid primary key,
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  name text not null check (length(btrim(name)) between 1 and 120),
  unique (id, owner_id)
);

create table collection.registrations (
  id uuid primary key,
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  acervo_id uuid not null,
  edition_id uuid not null references catalog.editions(id),
  quantity integer not null check (quantity > 0),
  foreign key (acervo_id, owner_id) references collection.acervos(id, owner_id),
  unique (id, owner_id)
);

create table collection.copies (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  registration_id uuid not null,
  ordinal integer not null check (ordinal > 0),
  foreign key (registration_id, owner_id) references collection.registrations(id, owner_id),
  unique (registration_id, ordinal)
);

create index editions_work on catalog.editions(work_id);
create index acervos_owner on collection.acervos(owner_id);
create index registrations_owner_acervo on collection.registrations(owner_id, acervo_id);
create index registrations_edition on collection.registrations(edition_id);
create index copies_owner on collection.copies(owner_id);

alter table catalog.works enable row level security;
alter table catalog.editions enable row level security;
alter table collection.acervos enable row level security;
alter table collection.registrations enable row level security;
alter table collection.copies enable row level security;

create policy read_works on catalog.works for select to meu_acervo_api using (true);
create policy read_editions on catalog.editions for select to meu_acervo_api using (true);

create policy own_acervos on collection.acervos to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);

create policy own_registrations on collection.registrations to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);

create policy own_copies on collection.copies to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);

grant select on catalog.works, catalog.editions to meu_acervo_api;
grant select, insert on collection.acervos, collection.registrations, collection.copies to meu_acervo_api;
