import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { Database } from '../database/database.module.js';
import { GrantDuration } from './dto/grant-duration.dto.js';
import { productConfig } from '../config/product.js';
import { type AccountRequest } from '../auth/auth.module.js';

@Injectable()
export class PremiumAdminService {
  constructor(private readonly database: Database) {}

  overview(req: AccountRequest) {
    if (!req.premiumAdmin) throw new ForbiddenException();
    return this.database.asUser(req.accountId, async db => {
      const { rows: [dashboard] } = await db.query(`
        select
          (select count(*)::int from system.premium_grants where valid_until>now()) "activeGrants",
          (select coalesce(jsonb_agg(s),'[]') from (
            select test_mode "testMode",status,count(*)::int total
            from system.mp_subscriptions group by test_mode,status order by test_mode,status
          ) s) subscriptions,
          (select coalesce(jsonb_agg(a),'[]') from (
            select target_id "accountId",actor_id "actorId",changed_at "changedAt",valid_until "validUntil"
            from system.premium_audit order by changed_at desc,id limit 30
          ) a) events
      `);
      return { ...dashboard, amountCents:productConfig().premiumAmountCents, mode:process.env.MP_MODE ?? 'off' };
    },{premiumAdmin:true});
  }

  account(req: AccountRequest,account: string) {
    if (!req.premiumAdmin) throw new ForbiddenException();
    return this.database.asUser(req.accountId, async db => {
      const { rows: [details] } = await db.query(`
        with subject as (select system.premium_account_legacy($1) legacy),
        paid as (
          select s.test_mode,
            (array_agg(s.status order by s.created_at desc,s.reference desc))[1] status,
            max(r.valid_until) filter (where r.approved) valid_until
          from system.mp_subscriptions s
          left join system.mp_receipts r on r.reference=s.reference and r.owner_id=s.owner_id
          where s.owner_id=$1 group by s.test_mode
        ), manual as (
          select valid_until from system.premium_grants where owner_id=$1
        )
        select subject.legacy,
          coalesce((select valid_until>now() from manual),false) "manualActive",
          (select valid_until from manual) "manualUntil",
          coalesce((select jsonb_agg(jsonb_build_object(
            'testMode', test_mode, 'status', status, 'validUntil', valid_until,
            'active', coalesce(valid_until>now() and
              (case when test_mode then $2='test' else $2='live' end),false)
          ) order by test_mode) from paid),'[]'::jsonb) subscriptions
        from subject where subject.legacy is not null
      `,[account,process.env.MP_MODE ?? 'off']);
      if (!details) throw new NotFoundException('Código de conta não encontrado.');
      return { accountId:account, ...details };
    },{premiumAdmin:true});
  }

  manage(req: AccountRequest,account: string,input: GrantDuration) {
    if (!req.premiumAdmin) throw new ForbiddenException();
    return this.database.asUser(req.accountId, async db => {
      let validUntil: Date | null = null;
      try {
        if (input.days === 0) {
          const { rowCount } = await db.query('delete from system.premium_grants where owner_id=$1',[account]);
          if (!rowCount) return { validUntil };
        } else {
          const { rows: [grant] } = await db.query(`
            insert into system.premium_grants(owner_id,valid_until)
            values($1,now()+make_interval(days=>$2)) on conflict(owner_id)
            do update set valid_until=excluded.valid_until returning valid_until`,[account,input.days]);
          validUntil = grant.valid_until;
        }
      } catch (error) {
        if ((error as {code?:string}).code === '23503') throw new BadRequestException('Código de conta não encontrado.');
        throw error;
      }
      await db.query('insert into system.premium_audit(actor_id,target_id,valid_until) values($1,$2,$3)',
        [req.accountId,account,validUntil]);
      return { validUntil };
    },{premiumAdmin:true});
  }
}
