create policy premium_admin_receipts on system.mp_receipts for select to meu_acervo_api
using (current_setting('meu_acervo.premium_admin',true)='yes');

create function system.premium_account_legacy(target uuid) returns boolean
language plpgsql stable security definer set search_path='' as $$
begin
  if current_setting('meu_acervo.premium_admin',true) is distinct from 'yes' then
    raise insufficient_privilege;
  end if;
  return (select coalesce(u.raw_app_meta_data->'meu_acervo_premium'='true'::jsonb,false)
    from auth.users u where u.id=target);
end;
$$;
revoke all on function system.premium_account_legacy(uuid) from public;
grant execute on function system.premium_account_legacy(uuid) to meu_acervo_api;
