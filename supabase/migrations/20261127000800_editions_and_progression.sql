create table catalog.correction_requests (
  id uuid primary key,
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  edition_id uuid not null references catalog.editions(id),
  previous jsonb not null,
  proposed jsonb not null,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewer_id uuid,
  check (jsonb_typeof(previous) = 'object' and jsonb_typeof(proposed) = 'object')
);
create index corrections_owner_time on catalog.correction_requests(owner_id, submitted_at desc);
create index corrections_queue on catalog.correction_requests(submitted_at) where status = 'pending';
alter table catalog.correction_requests enable row level security;
create policy read_corrections on catalog.correction_requests for select to meu_acervo_api using (
  owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  or current_setting('meu_acervo.catalog_moderator', true) = 'yes'
);
create policy propose_corrections on catalog.correction_requests for insert to meu_acervo_api with check (
  owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid and status = 'pending'
  and reviewer_id is null and reviewed_at is null
  and exists (select 1 from catalog.editions e join catalog.works w on w.id=e.work_id
              where e.id=edition_id and w.publication='published')
);
create policy review_corrections on catalog.correction_requests for update to meu_acervo_api
  using (current_setting('meu_acervo.catalog_moderator', true) = 'yes' and status = 'pending')
  with check (current_setting('meu_acervo.catalog_moderator', true) = 'yes' and status in ('approved','rejected')
    and reviewer_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid and reviewed_at is not null);
create policy correct_published_work on catalog.works for update to meu_acervo_api
  using (publication='published' and current_setting('meu_acervo.catalog_moderator', true) = 'yes')
  with check (publication='published' and current_setting('meu_acervo.catalog_moderator', true) = 'yes');
create policy correct_published_edition on catalog.editions for update to meu_acervo_api
  using (current_setting('meu_acervo.catalog_moderator', true) = 'yes'
    and exists (select 1 from catalog.works w where w.id=work_id and w.publication='published'))
  with check (current_setting('meu_acervo.catalog_moderator', true) = 'yes'
    and exists (select 1 from catalog.works w where w.id=work_id and w.publication='published'));
grant select, insert, update(status,reviewed_at,reviewer_id) on catalog.correction_requests to meu_acervo_api;
grant update(title,category) on catalog.works to meu_acervo_api;
grant update(label,publisher,isbn) on catalog.editions to meu_acervo_api;

create table gamification.chapter_xp (
  owner_id uuid not null,
  chapter_id uuid not null references catalog.chapters(id),
  primary key (owner_id, chapter_id)
);
alter table gamification.chapter_xp enable row level security;
create policy own_chapter_xp on gamification.chapter_xp for select to meu_acervo_api using (
  owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
);
grant select on gamification.chapter_xp to meu_acervo_api;

-- The application may migrate an existing account with reading progress.
insert into gamification.chapter_xp(owner_id,chapter_id)
select owner_id,chapter_id from reading.chapter_marks on conflict do nothing;

create function gamification.award_chapter_xp() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into gamification.chapter_xp(owner_id,chapter_id) values(new.owner_id,new.chapter_id)
  on conflict do nothing;
  return new;
end;
$$;
revoke all on function gamification.award_chapter_xp() from public;
create trigger chapter_xp_award after insert on reading.chapter_marks
  for each row execute function gamification.award_chapter_xp();

-- The lightweight Compose environment uses the file storage adapter.
do $$
begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
    values('meu-acervo-covers','meu-acervo-covers',false,8388608,array['image/webp'])
    on conflict (id) do nothing;
    if exists(select from storage.buckets where id='meu-acervo-covers' and public) then
      raise exception 'O bucket meu-acervo-covers deve ser privado.';
    end if;
  end if;
end;
$$;
