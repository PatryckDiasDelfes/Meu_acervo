create table social.likes (
  activity_id uuid not null references social.activities(id),
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  primary key (activity_id, owner_id)
);
create table social.comments (
  id uuid primary key,
  activity_id uuid not null references social.activities(id),
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  message text not null check (length(btrim(message)) between 1 and 1000),
  created_at timestamptz not null default now()
);
create index comments_activity_order on social.comments(activity_id,created_at desc,id);
create table social.follows (
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  followed_id uuid not null check (followed_id <> owner_id),
  primary key (owner_id, followed_id)
);

alter table social.likes enable row level security;
alter table social.comments enable row level security;
alter table social.follows enable row level security;

create policy visible_likes on social.likes for select to meu_acervo_api using (
  social.can_read_activity(owner_id,'community')
  and exists (select 1 from social.activities a where a.id=activity_id)
);
create policy add_own_like on social.likes for insert to meu_acervo_api with check (
  owner_id=nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  and exists (select 1 from social.activities a where a.id=activity_id)
);
create policy delete_own_like on social.likes for delete to meu_acervo_api using (
  owner_id=nullif(current_setting('meu_acervo.account_id', true), '')::uuid
);

create policy visible_comments on social.comments for select to meu_acervo_api using (
  social.can_read_activity(owner_id,'community')
  and exists (select 1 from social.activities a where a.id=activity_id)
);
create policy add_own_comment on social.comments for insert to meu_acervo_api with check (
  owner_id=nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  and exists (select 1 from social.activities a where a.id=activity_id)
);
create policy delete_own_comment on social.comments for delete to meu_acervo_api using (
  owner_id=nullif(current_setting('meu_acervo.account_id', true), '')::uuid
);

create policy own_follows on social.follows to meu_acervo_api using (
  owner_id=nullif(current_setting('meu_acervo.account_id', true), '')::uuid
) with check (
  owner_id=nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  and social.can_read_activity(followed_id,'community')
);
grant select,insert,delete on social.likes,social.comments,social.follows to meu_acervo_api;
