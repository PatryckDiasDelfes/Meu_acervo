alter table loans.loans add column due_at timestamptz;

alter table loans.loans drop constraint loans_state_check;
alter table loans.loans add constraint loans_state_check check (
  state in ('pending_receipt','borrowed','return_requested','returned','cancel_requested','cancelled')
);

drop index loans.one_open_loan_per_copy;
create unique index one_open_loan_per_copy on loans.loans(copy_id)
where state not in ('returned','cancelled');
create index borrowed_loans_due on loans.loans(due_at,id) where state='borrowed' and due_at is not null;

alter table notifications.loan_events drop constraint loan_events_kind_check;
alter table notifications.loan_events add constraint loan_events_kind_check check (
  kind in ('pending_receipt','borrowed','return_requested','returned','cancel_requested','cancelled','overdue')
);

create or replace function notifications.new_loan_event() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if TG_OP = 'UPDATE' then
    if old.state = new.state then return new; end if;
    update notifications.loan_events set read_at=coalesce(read_at,pg_catalog.now())
    where loan_id=new.id and read_at is null and (
      (kind='pending_receipt' and new.state in ('borrowed','cancel_requested'))
      or (kind='cancel_requested' and new.state='cancelled')
      or (kind='overdue' and new.state in ('return_requested','returned'))
    );
  end if;

  insert into notifications.loan_events(owner_id,loan_id,kind,title) values (
    case when new.state in ('pending_receipt','returned','cancel_requested') then new.borrower_id else new.owner_id end,
    new.id, new.state, new.title
  ) on conflict (loan_id,kind) do nothing;

  return new;
end;
$$;

create function notifications.enqueue_overdue_loan_events(delay_hours integer) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if delay_hours is null or delay_hours not between 1 and 8760 then
    raise exception 'Intervalo inválido para os lembretes de empréstimo.';
  end if;

  with due as (
    select l.id,l.borrower_id,l.title
    from loans.loans l
    where l.state='borrowed' and l.due_at <= pg_catalog.now() - pg_catalog.make_interval(hours=>delay_hours)
      and not exists(select 1 from notifications.loan_events n where n.loan_id=l.id and n.kind='overdue')
    order by l.due_at,l.id
    limit 500
    for update of l skip locked
  )
  insert into notifications.loan_events(owner_id,loan_id,kind,title)
    select borrower_id,id,'overdue',title from due
    on conflict (loan_id,kind) do nothing;
end;
$$;
revoke all on function notifications.enqueue_overdue_loan_events(integer) from public;
grant execute on function notifications.enqueue_overdue_loan_events(integer) to meu_acervo_api;

alter table gamification.account_mascots add column equipped_reward text check (
  equipped_reward in ('bronze_paw','blue_scarf','golden_crown')
);
grant update(equipped_reward) on gamification.account_mascots to meu_acervo_api;
