grant usage on schema reading to meu_acervo_api;

alter table catalog.editions add unique (id, work_id);
create table catalog.chapters (
  id uuid primary key default gen_random_uuid(),
  work_id uuid not null references catalog.works(id),
  label text not null,
  position integer not null check (position > 0),
  pages integer check (pages > 0),
  unique (work_id, position),
  unique (id, work_id)
);
create table catalog.volumes (
  id uuid primary key default gen_random_uuid(),
  edition_id uuid not null,
  work_id uuid not null,
  label text not null,
  position integer not null check (position > 0),
  foreign key (edition_id, work_id) references catalog.editions(id, work_id),
  unique (edition_id, position),
  unique (id, work_id)
);
create table catalog.volume_chapters (
  volume_id uuid not null,
  chapter_id uuid not null,
  work_id uuid not null,
  primary key (volume_id, chapter_id),
  foreign key (volume_id, work_id) references catalog.volumes(id, work_id),
  foreign key (chapter_id, work_id) references catalog.chapters(id, work_id)
);

create table reading.chapter_marks (
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  chapter_id uuid not null references catalog.chapters(id),
  read_on date not null,
  primary key (owner_id, chapter_id)
);
create table reading.manual_pages (
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  read_on date not null,
  pages integer not null check (pages > 0),
  primary key (owner_id, read_on)
);
create table reading.goals (
  owner_id uuid primary key default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  daily_pages integer not null check (daily_pages > 0)
);
create index chapter_marks_owner_day on reading.chapter_marks(owner_id, read_on);

do $$
declare item text;
begin
  foreach item in array array['chapters', 'volumes', 'volume_chapters'] loop
    execute format('alter table catalog.%I enable row level security', item);
    execute format('create policy catalog_read on catalog.%I for select to meu_acervo_api using (true)', item);
    execute format('grant select on catalog.%I to meu_acervo_api', item);
  end loop;
  foreach item in array array['chapter_marks', 'manual_pages', 'goals'] loop
    execute format('alter table reading.%I enable row level security', item);
    execute format('create policy account_reading on reading.%I to meu_acervo_api using (owner_id = nullif(current_setting(''meu_acervo.account_id'', true), '''')::uuid)', item);
  end loop;
end;
$$;
grant select, insert, delete on reading.chapter_marks to meu_acervo_api;
grant select, insert, update, delete on reading.manual_pages, reading.goals to meu_acervo_api;
