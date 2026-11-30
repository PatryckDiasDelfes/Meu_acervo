grant usage on schema social to meu_acervo_api;

create table social.preferences (
  owner_id uuid primary key default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  display_name text not null check (length(btrim(display_name)) between 1 and 60),
  automatic boolean not null default false
);
create table social.activities (
  id uuid primary key,
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  kind text not null check (kind in ('manual','reading')),
  caption text not null check (length(btrim(caption)) between 1 and 1800),
  visibility text not null check (visibility in ('private','community')),
  created_at timestamptz not null default now(),
  reading_work uuid references catalog.works(id),
  reading_day date,
  hidden_at timestamptz,
  check ((kind = 'reading') = (reading_work is not null and reading_day is not null)),
  unique(owner_id, reading_work, reading_day)
);
create table social.blocks (
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  blocked_id uuid not null check (blocked_id <> owner_id),
  primary key (owner_id, blocked_id)
);
create table social.reports (
  activity_id uuid not null references social.activities(id),
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  reason text not null check (length(btrim(reason)) between 1 and 500),
  state text not null default 'pending' check (state in ('pending','dismissed','hidden')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewer_id uuid,
  primary key (activity_id, owner_id)
);
create index activity_feed_order on social.activities(created_at desc,id);
create index reports_queue on social.reports(state, created_at);
create index blocks_reverse on social.blocks(blocked_id,owner_id);

alter table social.preferences enable row level security;
alter table social.activities enable row level security;
alter table social.blocks enable row level security;
alter table social.reports enable row level security;

create policy own_preferences on social.preferences to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
create policy own_blocks on social.blocks to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
create policy own_reports on social.reports for select to meu_acervo_api using (
  owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  or current_setting('meu_acervo.social_moderator', true) = 'yes'
);

create function social.can_read_activity(author uuid, visibility text) returns boolean
language sql stable security definer set search_path = '' as $$
  select viewer is not null and (viewer = author or (
    visibility = 'community' and not exists (
      select from social.blocks b
      where (b.owner_id = viewer and b.blocked_id = author)
         or (b.owner_id = author and b.blocked_id = viewer)
    )
  ))
  from (select nullif(pg_catalog.current_setting('meu_acervo.account_id', true), '')::uuid viewer) v
$$;
revoke all on function social.can_read_activity(uuid,text) from public;
grant execute on function social.can_read_activity(uuid,text) to meu_acervo_api;

create policy view_activities on social.activities for select to meu_acervo_api using (
  (hidden_at is null and social.can_read_activity(owner_id,visibility))
  or (current_setting('meu_acervo.social_moderator', true) = 'yes' and
     exists(select 1 from social.reports r where r.activity_id = id))
);
create policy write_manual_activity on social.activities for insert to meu_acervo_api with check (
  owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  and kind = 'manual' and hidden_at is null
);
create policy update_activity on social.activities for update to meu_acervo_api using (
  hidden_at is null and (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
    or (current_setting('meu_acervo.social_moderator', true) = 'yes'
      and exists(select 1 from social.reports r where r.activity_id = id and r.state = 'pending')))
) with check (
  (hidden_at is null and owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  or current_setting('meu_acervo.social_moderator', true) = 'yes'
);
create policy submit_report on social.reports for insert to meu_acervo_api with check (
  owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid and state = 'pending'
  and reviewed_at is null and reviewer_id is null
  and exists(select 1 from social.activities a where a.id = activity_id and a.owner_id <> social.reports.owner_id)
);
create policy review_report on social.reports for update to meu_acervo_api
  using (state = 'pending' and current_setting('meu_acervo.social_moderator', true) = 'yes')
  with check (
    state in ('dismissed','hidden') and current_setting('meu_acervo.social_moderator', true) = 'yes'
    and reviewer_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid and reviewed_at is not null
  );

grant select, insert, update(display_name,automatic) on social.preferences to meu_acervo_api;
grant select, insert, delete on social.blocks to meu_acervo_api;
grant select, insert, update(visibility,hidden_at) on social.activities to meu_acervo_api;
grant select, insert, update(state,reviewed_at,reviewer_id) on social.reports to meu_acervo_api;

create function social.visible_display_name(author uuid, activity_visibility text) returns text
language sql stable security definer set search_path = '' as $$
  select case when social.can_read_activity(author,activity_visibility)
    then (select p.display_name from social.preferences p where p.owner_id=author) end
$$;
revoke all on function social.visible_display_name(uuid,text) from public;
grant execute on function social.visible_display_name(uuid,text) to meu_acervo_api;

create function social.share_reading_mark() returns trigger
language plpgsql security definer set search_path = '' as $$
declare work uuid;
declare work_title text;
begin
  if not exists(select 1 from social.preferences p where p.owner_id=new.owner_id and p.automatic) then
    return new;
  end if;
  select w.id,w.title into work,work_title
  from catalog.chapters c join catalog.works w on w.id=c.work_id
  where c.id=new.chapter_id and w.publication='published';
  if not found then return new; end if;

  insert into social.activities(id,owner_id,kind,caption,visibility,reading_work,reading_day)
  values(pg_catalog.gen_random_uuid(),new.owner_id,'reading','Registrou leitura de ' || left(work_title,250),
         'private',work,new.read_on)
  on conflict(owner_id,reading_work,reading_day) do nothing;
  return new;
end;
$$;
revoke all on function social.share_reading_mark() from public;
create trigger chapter_mark_social after insert on reading.chapter_marks
  for each row execute function social.share_reading_mark();
