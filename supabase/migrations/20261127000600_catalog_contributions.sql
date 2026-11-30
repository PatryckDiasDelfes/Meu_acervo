alter table catalog.works add column owner_id uuid;
alter table catalog.works add column publication text not null default 'published' check (publication in ('private','published'));
alter table catalog.works add constraint private_works_have_owner check (publication <> 'private' or owner_id is not null);
create index works_owner on catalog.works(owner_id) where owner_id is not null;

drop policy read_works on catalog.works;
drop policy read_editions on catalog.editions;
create policy read_works on catalog.works for select to meu_acervo_api using (
  publication = 'published'
  or owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  or current_setting('meu_acervo.catalog_moderator', true) = 'yes'
);
create policy read_editions on catalog.editions for select to meu_acervo_api using (
  exists (select 1 from catalog.works w where w.id = work_id)
);
create policy create_private_work on catalog.works for insert to meu_acervo_api with check (
  publication = 'private' and owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
);
create policy create_private_edition on catalog.editions for insert to meu_acervo_api with check (
  exists (
    select 1 from catalog.works w where w.id = work_id and w.publication = 'private'
      and w.owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  )
);
create policy publish_moderated_work on catalog.works for update to meu_acervo_api
  using (publication = 'private' and current_setting('meu_acervo.catalog_moderator', true) = 'yes')
  with check (publication = 'published' and current_setting('meu_acervo.catalog_moderator', true) = 'yes');
grant insert on catalog.works, catalog.editions to meu_acervo_api;
grant update(publication) on catalog.works to meu_acervo_api;

alter table catalog.works add unique (id, owner_id);
create table catalog.publication_requests (
  work_id uuid primary key,
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewer_id uuid,
  foreign key (work_id, owner_id) references catalog.works(id, owner_id)
);
alter table catalog.publication_requests enable row level security;
create policy read_own_requests on catalog.publication_requests for select to meu_acervo_api using (
  owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  or current_setting('meu_acervo.catalog_moderator', true) = 'yes'
);
create policy request_publication on catalog.publication_requests for insert to meu_acervo_api with check (
  owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid and status = 'pending'
  and reviewer_id is null and reviewed_at is null
);
create policy review_publication on catalog.publication_requests for update to meu_acervo_api
  using (current_setting('meu_acervo.catalog_moderator', true) = 'yes' and status = 'pending')
  with check (
    current_setting('meu_acervo.catalog_moderator', true) = 'yes' and status in ('approved','rejected')
    and reviewer_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid and reviewed_at is not null
  );
grant select, insert, update(status, reviewed_at, reviewer_id) on catalog.publication_requests to meu_acervo_api;

-- Keep editorial references scoped to works the current reader can see.
drop policy catalog_read on catalog.chapters;
drop policy catalog_read on catalog.volumes;
drop policy catalog_read on catalog.volume_chapters;
create policy catalog_read on catalog.chapters for select to meu_acervo_api using (
  exists(select 1 from catalog.works w where w.id = work_id)
);
create policy catalog_read on catalog.volumes for select to meu_acervo_api using (
  exists(select 1 from catalog.works w where w.id = work_id)
);
create policy catalog_read on catalog.volume_chapters for select to meu_acervo_api using (
  exists(select 1 from catalog.works w where w.id = work_id)
);
