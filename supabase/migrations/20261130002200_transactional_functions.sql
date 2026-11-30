create function loans.create_loan(
  p_loan_id uuid,
  p_copy_id uuid,
  p_borrower_id uuid,
  p_title text,
  p_edition text,
  p_due_at timestamptz default null
) returns loans.loans
language plpgsql security definer set search_path = '' as $$
declare
  v_owner uuid := nullif(pg_catalog.current_setting('meu_acervo.account_id', true), '')::uuid;
  v_loan loans.loans;
begin
  -- Match the API's lock order: account first, then copy.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_owner::text, 8021));
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_copy_id::text, 1879));

  if not exists (
    select 1 from collection.copies where id = p_copy_id and owner_id = v_owner
  ) then
    raise exception 'Exemplar não encontrado.' using errcode = 'P0001';
  end if;

  if p_borrower_id = v_owner then
    raise exception 'Escolha outra conta.' using errcode = 'P0003';
  end if;
  perform 1 from auth.users where id = p_borrower_id for key share;
  if not found then
    raise exception 'Conta destinatária não encontrada.' using errcode = 'P0001';
  end if;

  select * into v_loan from loans.loans
    where id = p_loan_id and owner_id = v_owner
      and borrower_id = p_borrower_id and copy_id = p_copy_id;
  if found then
    if v_loan.due_at is distinct from p_due_at then
      raise exception 'O vencimento desse empréstimo já foi registrado.' using errcode = 'P0002';
    end if;
    return v_loan;
  end if;

  if p_due_at is not null and (not pg_catalog.isfinite(p_due_at) or p_due_at <= pg_catalog.now()) then
    raise exception 'Escolha um vencimento no futuro.' using errcode = 'P0003';
  end if;

  insert into loans.loans(id, owner_id, borrower_id, copy_id, title, edition, due_at)
    values (p_loan_id, v_owner, p_borrower_id, p_copy_id, p_title, p_edition, p_due_at)
    on conflict do nothing
    returning * into v_loan;
  if not found then
    raise exception 'Já existe um empréstimo aberto para este exemplar.' using errcode = 'P0002';
  end if;

  perform system.log_operation(v_owner, 'create_loan', 'loans', p_loan_id::text,
    pg_catalog.jsonb_build_object('borrower_id', p_borrower_id, 'copy_id', p_copy_id));
  return v_loan;
end;
$$;

revoke all on function loans.create_loan(uuid, uuid, uuid, text, text, timestamptz) from public;
grant execute on function loans.create_loan(uuid, uuid, uuid, text, text, timestamptz) to meu_acervo_api;

create function loans.update_loan_state(p_loan_id uuid, p_action text) returns loans.loans
language plpgsql security definer set search_path = '' as $$
declare
  v_account uuid := nullif(pg_catalog.current_setting('meu_acervo.account_id', true), '')::uuid;
  v_loan loans.loans;
  v_from text;
  v_to text;
  v_lender boolean;
begin
  select transition.old_state, transition.new_state, transition.lender
    into v_from, v_to, v_lender
    from (values
      ('received', 'pending_receipt', 'borrowed', false),
      ('request_return', 'borrowed', 'return_requested', false),
      ('confirm_return', 'return_requested', 'returned', true),
      ('request_cancellation', 'pending_receipt', 'cancel_requested', true),
      ('confirm_cancellation', 'cancel_requested', 'cancelled', false)
    ) as transition(action, old_state, new_state, lender)
    where transition.action = p_action;
  if not found then
    raise exception 'Ação inválida.' using errcode = 'P0005';
  end if;

  select * into v_loan from loans.loans
    where id = p_loan_id
      and v_account = case when v_lender then owner_id else borrower_id end
    for update;
  if not found then
    raise exception 'Empréstimo não encontrado para esta ação.' using errcode = 'P0004';
  end if;

  if v_loan.state = v_to then
    return v_loan;
  end if;
  if v_loan.state <> v_from then
    raise exception 'O empréstimo já está em outra etapa.' using errcode = 'P0006';
  end if;

  update loans.loans set state = v_to, changed_at = pg_catalog.now()
    where id = p_loan_id returning * into v_loan;
  perform system.log_operation(v_account, 'update_loan_state', 'loans', p_loan_id::text,
    pg_catalog.jsonb_build_object('action', p_action, 'new_state', v_to));
  return v_loan;
end;
$$;

revoke all on function loans.update_loan_state(uuid, text) from public;
grant execute on function loans.update_loan_state(uuid, text) to meu_acervo_api;

revoke insert, update (state, changed_at) on loans.loans from meu_acervo_api;

create or replace function system.erase_current_account() returns void
language plpgsql security definer set search_path='' as $$
declare
  account uuid := nullif(current_setting('meu_acervo.account_id',true),'')::uuid;
  private_works uuid[] := array(select id from catalog.works where owner_id=account and publication='private');
  private_editions uuid[] := array(select id from catalog.editions where work_id=any(private_works));
  private_chapters uuid[] := array(select id from catalog.chapters where work_id=any(private_works));
  posts uuid[] := array(select id from social.activities where owner_id=account or reading_work=any(private_works));
begin
  if account is null then
    raise exception 'Conta não identificada.' using errcode = 'P0007';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(account::text, 8021));
  perform 1 from auth.users where id=account for update;
  if exists(select 1 from system.mp_subscriptions where owner_id=account and status not in ('cancelled','failed')) then
    raise exception 'Open subscription';
  end if;

  if exists (select 1 from loans.loans
    where owner_id = account and state not in ('returned', 'cancelled'))
  then
    raise exception 'Existem empréstimos ativos. Resolva-os antes de excluir a conta.' using errcode = 'P0008';
  end if;

  perform system.log_operation(account, 'account_deletion', 'accounts', account::text);
  delete from reading.reading_notes where owner_id=account or work_id=any(private_works);
  delete from system.user_privacy_settings where owner_id=account;
  delete from system.user_interests where owner_id=account;
  delete from collection.item_condition_history where owner_id=account;
  delete from collection.acquisition_history where owner_id=account;
  delete from collection.item_valuations where owner_id=account;
  delete from loans.loan_receipts where owner_id=account or loan_id in
    (select id from loans.loans where owner_id=account or borrower_id=account);
  delete from loans.loan_disputes where raised_by=account or loan_id in
    (select id from loans.loans where owner_id=account or borrower_id=account);
  update loans.loan_disputes set resolved_by=null where resolved_by=account;

  delete from notifications.loan_events where owner_id=account or loan_id in
    (select id from loans.loans where owner_id=account or borrower_id=account);
  delete from loans.loans where owner_id=account or borrower_id=account;
  delete from collection.imported_copy_origins where owner_id=account;
  delete from collection.copy_locations where owner_id=account;
  delete from collection.shelves where owner_id=account;
  delete from collection.copies where owner_id=account;
  delete from collection.registrations where owner_id=account;
  delete from collection.acervos where owner_id=account;

  delete from social.reports where owner_id=account or activity_id=any(posts);
  update social.reports set reviewer_id=null where reviewer_id=account;
  delete from social.likes where owner_id=account or activity_id=any(posts);
  delete from social.comments where owner_id=account or activity_id=any(posts);
  delete from social.activities where id=any(posts);
  delete from social.blocks where owner_id=account or blocked_id=account;
  delete from social.follows where owner_id=account or followed_id=account;
  delete from social.preferences where owner_id=account;

  delete from reading.rereads where owner_id=account or chapter_id=any(private_chapters);
  delete from reading.chapter_marks where owner_id=account or chapter_id=any(private_chapters);
  delete from reading.manual_pages where owner_id=account;
  delete from reading.goals where owner_id=account;
  delete from gamification.chapter_xp where owner_id=account or chapter_id=any(private_chapters);
  delete from gamification.account_mascots where owner_id=account;
  delete from catalog.publication_requests where owner_id=account;
  update catalog.publication_requests set reviewer_id=null where reviewer_id=account;
  delete from catalog.correction_requests where owner_id=account or edition_id=any(private_editions);
  update catalog.correction_requests set reviewer_id=null where reviewer_id=account;
  delete from catalog.volume_chapters where work_id=any(private_works);
  delete from catalog.volumes where work_id=any(private_works);
  delete from catalog.chapters where id=any(private_chapters);
  delete from catalog.editions where id=any(private_editions);
  delete from catalog.works where id=any(private_works);
  update catalog.works set owner_id=null where owner_id=account;

  delete from system.mp_receipts where owner_id=account;
  delete from system.mp_subscriptions where owner_id=account;
  delete from system.premium_grants where owner_id=account;
  delete from system.premium_audit where actor_id=account or target_id=account;
  delete from system.account_deletion_requests where owner_id=account;
  delete from auth.users where id=account;
  insert into system.revoked_accounts values (pg_catalog.sha256(pg_catalog.uuid_send(account))) on conflict do nothing;
end;
$$;
revoke all on function system.erase_current_account() from public;
grant execute on function system.erase_current_account() to meu_acervo_api;
