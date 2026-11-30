create table loans.loan_disputes (
  id uuid primary key default gen_random_uuid(),
  loan_id uuid not null references loans.loans(id),
  raised_by uuid not null,
  reason text not null check (length(btrim(reason)) > 0),
  state text not null default 'open' check (state in ('open', 'resolved', 'dismissed')),
  resolution text,
  resolved_by uuid,
  raised_at timestamptz not null default now(),
  resolved_at timestamptz
);

create index loan_disputes_loan on loans.loan_disputes(loan_id);
alter table loans.loan_disputes enable row level security;

-- Participantes do empréstimo podem ver a disputa
create policy read_own_disputes on loans.loan_disputes for select to meu_acervo_api
  using (
    exists (
      select 1 from loans.loans l
      where l.id = loan_id
        and nullif(current_setting('meu_acervo.account_id', true), '')::uuid in (l.owner_id, l.borrower_id)
    )
  );

-- Apenas participantes podem abrir disputa
create policy create_dispute on loans.loan_disputes for insert to meu_acervo_api
  with check (
    raised_by = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
    and exists (
      select 1 from loans.loans l
      where l.id = loan_id
        and nullif(current_setting('meu_acervo.account_id', true), '')::uuid in (l.owner_id, l.borrower_id)
    )
  );

grant select on loans.loan_disputes to meu_acervo_api;
grant insert (loan_id, raised_by, reason) on loans.loan_disputes to meu_acervo_api;

create table loans.loan_receipts (
  id uuid primary key default gen_random_uuid(),
  loan_id uuid not null references loans.loans(id),
  owner_id uuid not null,
  version integer not null default 1,
  content jsonb not null,
  generated_at timestamptz not null default now()
);

create index loan_receipts_loan on loans.loan_receipts(loan_id, version desc);
alter table loans.loan_receipts enable row level security;
create policy own_loan_receipts on loans.loan_receipts for select to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select on loans.loan_receipts to meu_acervo_api;
