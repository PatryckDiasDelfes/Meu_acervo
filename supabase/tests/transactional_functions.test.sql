begin;

create extension if not exists pgtap with schema extensions;
set local search_path to public, extensions;
select plan(4);

insert into auth.users (id, email) values
  ('10100000-0000-4000-8000-000000000001', 'owner-sql@example.test'),
  ('10100000-0000-4000-8000-000000000002', 'borrower-sql@example.test'),
  ('10100000-0000-4000-8000-000000000003', 'other-sql@example.test');

insert into catalog.works (id, title, category)
  values ('20100000-0000-4000-8000-000000000001', 'Obra SQL', 'book');
insert into catalog.editions (id, work_id, label)
  values ('20100000-0000-4000-8000-000000000002', '20100000-0000-4000-8000-000000000001', 'Edição SQL');
insert into collection.acervos (id, owner_id, name)
  values ('20100000-0000-4000-8000-000000000003', '10100000-0000-4000-8000-000000000001', 'Acervo SQL');
insert into collection.registrations (id, owner_id, acervo_id, edition_id, quantity)
  values ('20100000-0000-4000-8000-000000000004', '10100000-0000-4000-8000-000000000001',
    '20100000-0000-4000-8000-000000000003', '20100000-0000-4000-8000-000000000002', 1);
insert into collection.copies (id, owner_id, registration_id, ordinal)
  values ('20100000-0000-4000-8000-000000000005', '10100000-0000-4000-8000-000000000001',
    '20100000-0000-4000-8000-000000000004', 1);

set local role meu_acervo_api;
do $$
declare
  owner constant uuid := '10100000-0000-4000-8000-000000000001';
  borrower constant uuid := '10100000-0000-4000-8000-000000000002';
  outsider constant uuid := '10100000-0000-4000-8000-000000000003';
  work constant uuid := '20100000-0000-4000-8000-000000000001';
  copy constant uuid := '20100000-0000-4000-8000-000000000005';
  loan constant uuid := '30100000-0000-4000-8000-000000000001';
  duplicate constant uuid := '30100000-0000-4000-8000-000000000002';
begin
  perform set_config('meu_acervo.account_id', outsider::text, true);
  begin
    perform loans.create_loan(loan, copy, borrower, 'Obra SQL', 'Edição SQL');
    raise exception 'Conta sem exemplar conseguiu emprestar' using errcode = 'XX000';
  exception when sqlstate 'P0001' then null;
  end;

  perform set_config('meu_acervo.account_id', owner::text, true);
  begin
    perform loans.create_loan(loan, copy, borrower, 'Obra SQL', 'Edição SQL', now() - interval '1 day');
    raise exception 'Prazo vencido foi aceito' using errcode = 'XX000';
  exception when sqlstate 'P0003' then null;
  end;
  perform loans.create_loan(loan, copy, borrower, 'Obra SQL', 'Edição SQL');
  perform loans.create_loan(loan, copy, borrower, 'Obra SQL', 'Edição SQL');
  begin
    perform loans.create_loan(duplicate, copy, borrower, 'Obra SQL', 'Edição SQL');
    raise exception 'Segundo empréstimo no exemplar foi aceito' using errcode = 'XX000';
  exception when sqlstate 'P0002' then null;
  end;

  begin
    perform system.erase_current_account();
    raise exception 'Conta proprietária de empréstimo ativo foi excluída' using errcode = 'XX000';
  exception when sqlstate 'P0008' then null;
  end;

  insert into reading.reading_notes (work_id, content) values (work, 'Anotação privada');
  insert into system.user_interests (genre) values ('Ficção');
  insert into system.user_privacy_settings default values;

  begin
    perform loans.update_loan_state(loan, 'received');
    raise exception 'Proprietário confirmou o recebimento' using errcode = 'XX000';
  exception when sqlstate 'P0004' then null;
  end;

  perform set_config('meu_acervo.account_id', outsider::text, true);
  if exists (select 1 from reading.reading_notes where work_id = work)
    or exists (select 1 from system.user_interests where owner_id = owner)
    or exists (select 1 from system.user_privacy_settings where owner_id = owner)
  then
    raise exception 'RLS expôs dados de outra conta';
  end if;

  perform set_config('meu_acervo.account_id', borrower::text, true);
  if (select state from loans.update_loan_state(loan, 'received')) <> 'borrowed'
    or (select state from loans.update_loan_state(loan, 'received')) <> 'borrowed'
    or (select state from loans.update_loan_state(loan, 'request_return')) <> 'return_requested'
  then
    raise exception 'Transição de empréstimo incorreta';
  end if;

  perform set_config('meu_acervo.account_id', owner::text, true);
  if (select state from loans.update_loan_state(loan, 'confirm_return')) <> 'returned' then
    raise exception 'Empréstimo permaneceu aberto';
  end if;

  insert into collection.item_condition_history (copy_id, owner_id, condition)
    values (copy, owner, 'bom');
  insert into collection.acquisition_history (copy_id, owner_id, origin)
    values (copy, owner, 'teste');
  insert into collection.item_valuations (copy_id, owner_id)
    values (copy, owner);
  insert into loans.loan_disputes (loan_id, raised_by, reason)
    values (loan, owner, 'Teste');
end;
$$;
reset role;

select pass('Empréstimos validam participante, prazo, conflito e repetição e RLS protege dados privados');
select is(
  (select count(*)::integer from system.audit_logs
    where entity_id = '30100000-0000-4000-8000-000000000001'),
  4,
  'Criação e três transições são auditadas uma vez cada'
);

set local role meu_acervo_api;
do $$
begin
  perform set_config('meu_acervo.account_id', '', true);
  begin
    perform system.erase_current_account();
    raise exception 'Exclusão sem conta foi aceita' using errcode = 'XX000';
  exception when sqlstate 'P0007' then null;
  end;
  perform set_config('meu_acervo.account_id', '10100000-0000-4000-8000-000000000001', true);
  perform system.erase_current_account();
end;
$$;
reset role;

select is(
  (select count(*)::integer from auth.users where id = '10100000-0000-4000-8000-000000000001'),
  0,
  'Exclusão remove a conta autenticada e as novas referências permitem a limpeza'
);
select ok(
  not exists (select 1 from reading.reading_notes where owner_id = '10100000-0000-4000-8000-000000000001')
  and exists (select 1 from system.audit_logs where operation = 'account_deletion'
    and entity_id = '10100000-0000-4000-8000-000000000001'),
  'Exclusão remove a anotação e registra a operação crítica'
);

select * from finish();
rollback;
