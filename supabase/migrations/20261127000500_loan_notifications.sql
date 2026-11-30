grant usage on schema notifications to meu_acervo_api;
create table notifications.loan_events (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null,
  loan_id uuid not null references loans.loans(id),
  kind text not null check (kind in ('pending_receipt','borrowed','return_requested','returned')),
  title text not null,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  unique (loan_id, kind)
);
create index loan_events_by_account on notifications.loan_events(owner_id, created_at desc);
alter table notifications.loan_events enable row level security;
create policy own_loan_events on notifications.loan_events to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, update(read_at) on notifications.loan_events to meu_acervo_api;

create function notifications.new_loan_event() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if TG_OP = 'UPDATE' then
    if old.state = new.state then return new; end if;
  end if;
  insert into notifications.loan_events(owner_id,loan_id,kind,title) values (
    case when new.state in ('pending_receipt','returned') then new.borrower_id else new.owner_id end,
    new.id, new.state, new.title
  ) on conflict (loan_id,kind) do nothing;
  return new;
end;
$$;
revoke all on function notifications.new_loan_event() from public;
create trigger loans_notify after insert or update of state on loans.loans
  for each row execute function notifications.new_loan_event();
