create table reading.reading_notes (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  work_id uuid not null references catalog.works(id),
  cycle_number integer,
  page_reference integer,
  chapter_reference text,
  content text not null check (length(btrim(content)) > 0),
  visibility text not null default 'private' check (visibility in ('private')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index reading_notes_owner_work on reading.reading_notes(owner_id, work_id);

alter table reading.reading_notes enable row level security;

create policy own_reading_notes on reading.reading_notes to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);

grant select, insert, update, delete on reading.reading_notes to meu_acervo_api;
