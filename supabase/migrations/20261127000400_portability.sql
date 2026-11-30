create table collection.imported_copy_origins (
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  acervo_id uuid not null,
  original_id uuid not null,
  copy_id uuid not null,
  primary key (owner_id, acervo_id, original_id),
  unique (copy_id),
  foreign key (acervo_id, owner_id) references collection.acervos(id, owner_id),
  foreign key (copy_id, owner_id) references collection.copies(id, owner_id)
);
alter table collection.imported_copy_origins enable row level security;
create policy own_imports on collection.imported_copy_origins to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert on collection.imported_copy_origins to meu_acervo_api;
