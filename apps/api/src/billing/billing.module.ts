import {
  ConflictException, Controller, Get, Headers, HttpCode, Injectable, Module,
  Post, Put, Query, Req, ServiceUnavailableException, UnauthorizedException, UseGuards,
  Body, BadRequestException, ForbiddenException, Header, NotFoundException, Param, ParseUUIDPipe,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiProperty, ApiTags } from '@nestjs/swagger';
import { IsInt, Max, Min } from 'class-validator';
import { createHmac, timingSafeEqual } from 'node:crypto';
import { type AccountRequest, AuthModule, SupabaseAuthGuard } from '../auth/auth.module.js';
import { productConfig } from '../config/product.js';
import { Database, DatabaseModule } from '../database/database.module.js';

type FrequencyUnit = 'days' | 'months';
type ProviderState = 'pending' | 'authorized' | 'paused' | 'cancelled';
type Subscription = {
  reference: string; owner_id: string; provider_id: string | null; checkout_url: string | null;
  amount_cents: number; frequency: number; frequency_unit: FrequencyUnit; test_mode: boolean;
  status: 'creating' | 'failed' | ProviderState;
};
type Plan = { amount: number; frequency: number; unit: FrequencyUnit; test: boolean; back: string };
type ProviderSubscription = {
  id?: string; status?: string; init_point?: string; external_reference?: string; last_modified?: string;
};
type ProviderInvoice = { preapproval_id?: string; debit_date?: string; payment?: { id?: number | string } };
type ProviderPayment = {
  status?: string; date_approved?: string; date_last_updated?: string; transaction_amount?: number;
  transaction_amount_refunded?: number; currency_id?: string; live_mode?: boolean;
};

const systemActor = '00000000-0000-0000-0000-000000000000';
const providerStates: readonly string[] = ['pending','authorized','paused','cancelled'];
const idFormat = /^[a-z0-9_-]{1,100}$/i;
const uuid = '[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}';

class ProviderError extends ServiceUnavailableException {
  constructor(readonly statusCode?: number) {
    super('Não foi possível consultar o Mercado Pago.');
  }
}

class BillingStatus {
  @ApiProperty() declare premium: boolean;
  @ApiProperty({ type: String, nullable: true }) declare validUntil: string | null;
  @ApiProperty({ type: String, nullable: true }) declare subscription: string | null;
  @ApiProperty() declare checkoutEnabled: boolean;
  @ApiProperty({ type: Number, nullable: true }) declare amountCents: number | null;
  @ApiProperty({ type: Number, nullable: true }) declare frequency: number | null;
  @ApiProperty({ type: String, nullable: true }) declare frequencyUnit: FrequencyUnit | null;
  @ApiProperty() declare testMode: boolean;
}

@Injectable()
export class MercadoPago {
  plan(): Plan | null {
    const token = process.env.MP_ACCESS_TOKEN;
    const mode = process.env.MP_MODE;
    const secret = process.env.MP_WEBHOOK_SECRET;
    const amount = Number(process.env.MP_AMOUNT_CENTS);
    const frequency = Number(process.env.MP_FREQUENCY);
    const unit = process.env.MP_FREQUENCY_UNIT;
    const back = process.env.MP_BACK_URL;
    if (!token || !secret || !back || (mode !== 'test' && mode !== 'live')) return null;
    if (mode === 'test' && !token.startsWith('TEST-')) return null;
    if (mode === 'live' && (process.env.MP_ENABLE_LIVE !== 'true' || !token.startsWith('APP_USR-'))) return null;
    if (!Number.isSafeInteger(amount) || amount <= 0 || !Number.isSafeInteger(frequency) ||
        frequency <= 0 || frequency > 365 || (unit !== 'days' && unit !== 'months')) return null;
    try {
      if (new URL(back).protocol !== 'https:') return null;
    } catch {
      return null;
    }
    return {amount,frequency,unit,test: mode === 'test',back};
  }

  async request<T>(path: string, method: 'GET' | 'POST' | 'PUT' = 'GET',
    body?: Record<string,unknown>, idempotencyKey?: string): Promise<T> {
    const token = process.env.MP_ACCESS_TOKEN;
    if (!token) throw new ProviderError();
    let response: Response;
    try {
      response = await fetch('https://api.mercadopago.com' + path,{
        method,
        headers: {
          Authorization: `Bearer ${token}`,
          ...(body ? {'Content-Type':'application/json'} : {}),
          ...(idempotencyKey ? {'X-Idempotency-Key':idempotencyKey} : {}),
        },
        body: body ? JSON.stringify(body) : undefined,
        signal: AbortSignal.timeout(6000),
      });
    } catch {
      throw new ProviderError();
    }
    if (!response.ok) throw new ProviderError(response.status);
    try {
      return await response.json() as T;
    } catch {
      throw new ProviderError();
    }
  }

  verifyWebhook(id: string | undefined, requestId: string | undefined, signature: string | undefined) {
    const secret = process.env.MP_WEBHOOK_SECRET;
    if (!secret || !id || !idFormat.test(id) || !requestId || !/^[\w-]{1,100}$/.test(requestId) || !signature) {
      throw new UnauthorizedException('Notificação inválida.');
    }
    const parts = new Map(signature.split(',').map(part => {
      const [key,value] = part.trim().split('=',2);
      return [key,value];
    }));
    const ts = parts.get('ts');
    const hash = parts.get('v1');
    if (!ts || !/^\d{10,13}$/.test(ts) || !hash || !/^[0-9a-f]{64}$/i.test(hash)) {
      throw new UnauthorizedException('Notificação inválida.');
    }
    const expected = createHmac('sha256',secret)
      .update(`id:${id.toLowerCase()};request-id:${requestId};ts:${ts};`).digest();
    if (!timingSafeEqual(expected,Buffer.from(hash,'hex'))) throw new UnauthorizedException('Notificação inválida.');
    return id;
  }
}

function dateValue(value?: string): string | null {
  if (!value || !Number.isFinite(Date.parse(value))) return null;
  return new Date(value).toISOString();
}

function checkoutLink(raw?: string): string | null {
  if (!raw) return null;
  try {
    const url = new URL(raw);
    return url.protocol === 'https:' && !url.username && !url.password &&
      ['www.mercadopago.com.br','mercadopago.com.br','sandbox.mercadopago.com.br',
       'www.mercadopago.com','sandbox.mercadopago.com'].includes(url.hostname) &&
      url.pathname.startsWith('/subscriptions/checkout') ? url.toString() : null;
  } catch {
    return null;
  }
}

@Injectable()
export class Billing {
  constructor(private readonly database: Database,private readonly provider: MercadoPago) {}

  async access(owner: string): Promise<Date | null> {
    return this.database.asUser(owner,async db => (await db.query<{ until: Date | null }>(
      `select greatest(
        (select max(valid_until) from system.premium_grants where valid_until>now()),
        (select max(r.valid_until) from system.mp_receipts r
         join system.mp_subscriptions s on s.reference=r.reference
         where $2 and r.approved and r.valid_until>now() and s.test_mode=$1)
      ) until`, [process.env.MP_MODE !== 'live', ['test','live'].includes(process.env.MP_MODE ?? '')],
    )).rows[0].until);
  }

  async status(account: AccountRequest): Promise<BillingStatus> {
    const [until,subscription] = await Promise.all([
      this.access(account.accountId),
      this.database.asUser(account.accountId,async db => (await db.query<Pick<Subscription,'status'|'amount_cents'|'frequency'|'frequency_unit'>>(
        'select status,amount_cents,frequency,frequency_unit from system.mp_subscriptions where test_mode=$1 order by created_at desc limit 1',
        [process.env.MP_MODE !== 'live'],
      )).rows[0]),
    ]);
    const plan = this.provider.plan();
    const existingQuote = subscription && !['cancelled','failed'].includes(subscription.status) ? subscription : null;
    return {
      premium: account.premium || until !== null, validUntil: until?.toISOString() ?? null,
      subscription: subscription?.status ?? null, checkoutEnabled: plan !== null,
      amountCents: existingQuote?.amount_cents ?? plan?.amount ?? productConfig().premiumAmountCents,
      frequency: existingQuote?.frequency ?? plan?.frequency ?? 1,
      frequencyUnit: existingQuote?.frequency_unit ?? plan?.unit ?? 'months',
      testMode: plan?.test ?? true,
    };
  }

  async checkout(account: AccountRequest): Promise<{ url: string }> {
    const plan = this.provider.plan();
    if (!plan) throw new ServiceUnavailableException('A contratação no Mercado Pago ainda não está habilitada.');
    if (!account.email) throw new BadRequestException('A conta precisa de um e-mail para iniciar a assinatura.');
    if (account.premium || await this.access(account.accountId)) throw new ConflictException('A conta já tem acesso Premium.');
    const reserved = await this.database.asUser(account.accountId,async db => {
      await db.query('select pg_advisory_xact_lock(hashtextextended($1,6880))',[account.accountId]);
      const current = (await db.query<Subscription>(
        "select * from system.mp_subscriptions where status not in ('cancelled','failed') and test_mode=$1",
        [plan.test],
      )).rows[0];
      if (current) return { subscription: current, created: false };
      const { rows: [subscription] } = await db.query<Subscription>(
        `insert into system.mp_subscriptions(amount_cents,frequency,frequency_unit,test_mode)
         values($1,$2,$3,$4) returning *`,[plan.amount,plan.frequency,plan.unit,plan.test]);
      return { subscription, created: true };
    });
    const { subscription } = reserved;
    if (!reserved.created) {
      if (subscription.test_mode === plan.test && subscription.status === 'pending' && subscription.checkout_url) {
        return { url: subscription.checkout_url };
      }
      throw new ConflictException('Já existe uma contratação aberta. Atualize o status antes de tentar novamente.');
    }

    let remote: ProviderSubscription;
    try {
      remote = await this.provider.request('/preapproval','POST',{
        reason: 'Meu Acervo Premium',
        external_reference: 'meu-acervo:' + subscription.reference,
        payer_email: account.email,
        auto_recurring: {frequency:plan.frequency,frequency_type:plan.unit,transaction_amount:plan.amount/100,currency_id:'BRL'},
        back_url:plan.back,status:'pending',
      },subscription.reference);
    } catch (error) {
      if (error instanceof ProviderError && [400,401,403,422].includes(error.statusCode ?? 0)) {
        await this.database.asUser(systemActor,async db => {
          await db.query("update system.mp_subscriptions set status='failed' where reference=$1 and status='creating'",
            [subscription.reference]);
        },{billingWebhook:true});
      }
      throw error;
    }
    const updated = await this.synchronize(remote);
    if (!updated?.checkout_url) throw new ServiceUnavailableException('A assinatura aguarda confirmação do provedor.');
    return {url:updated.checkout_url};
  }

  private synchronize(remote: ProviderSubscription): Promise<Subscription | undefined> {
    const reference = remote.external_reference?.match(new RegExp('^meu-acervo:(' + uuid + ')$','i'))?.[1];
    const id = remote.id;
    const status = remote.status;
    const stamp = dateValue(remote.last_modified);
    if (!reference || !id || !idFormat.test(id) || !status || !providerStates.includes(status) || !stamp) {
      return Promise.resolve(undefined);
    }
    const url = checkoutLink(remote.init_point);
    return this.database.asUser(systemActor,async db => {
      const { rows: [subscription] } = await db.query<Subscription>(
        `update system.mp_subscriptions set provider_id=$2,checkout_url=coalesce($3,checkout_url),
           status=$4,provider_updated_at=$5 where reference=$1 and (provider_id is null or provider_id=$2)
           and test_mode=$6 and (provider_updated_at is null or provider_updated_at <= $5)
         returning *`,[reference,id,url,status,stamp,process.env.MP_MODE !== 'live']);
      if (subscription) return subscription;
      return (await db.query<Subscription>(
        'select * from system.mp_subscriptions where reference=$1 and provider_id=$2 and test_mode=$3',
        [reference,id,process.env.MP_MODE !== 'live'],
      )).rows[0];
    },{billingWebhook:true});
  }

  async cancel(owner: string) {
    const plan = this.provider.plan();
    if (!plan) throw new ServiceUnavailableException('A gestão de assinaturas ainda não está habilitada.');
    const subscription = await this.database.asUser(owner,async db => (await db.query<Subscription>(
      "select * from system.mp_subscriptions where status not in ('cancelled','failed') and test_mode=$1",
      [plan.test],
    )).rows[0]);
    if (!subscription?.provider_id) throw new ConflictException('A assinatura ainda não tem confirmação do provedor.');
    const remote = await this.provider.request<ProviderSubscription>(
      '/preapproval/' + subscription.provider_id,'PUT',{status:'cancelled'});
    const updated = await this.synchronize(remote);
    if (updated?.status !== 'cancelled') throw new ServiceUnavailableException('O cancelamento aguarda confirmação.');
    return { cancelled:true };
  }

  async notification(type: unknown,id: string) {
    if (!this.provider.plan()) throw new ServiceUnavailableException('Recebimento do Mercado Pago indisponível.');
    if (type === 'subscription_preapproval') {
      await this.synchronize(await this.provider.request<ProviderSubscription>('/preapproval/' + id));
      return;
    }
    if (type === 'subscription_authorized_payment') {
      const invoice = await this.provider.request<ProviderInvoice>('/authorized_payments/' + id);
      const providerId = invoice.preapproval_id;
      const paymentId = String(invoice.payment?.id ?? '');
      if (!providerId || !idFormat.test(providerId) || !/^\d{1,30}$/.test(paymentId)) return;
      const subscription = await this.synchronize(
        await this.provider.request<ProviderSubscription>('/preapproval/' + providerId),
      );
      if (!subscription || subscription.provider_id !== providerId) return;
      const payment = await this.provider.request<ProviderPayment>('/v1/payments/' + paymentId);
      await this.applyReceipt(subscription,paymentId,payment,dateValue(invoice.debit_date));
      return;
    }
    if (type === 'payment' && /^\d{1,30}$/.test(id)) {
      const approved = await this.database.asUser(systemActor,async db =>
        (await db.query(`select 1 from system.mp_receipts r join system.mp_subscriptions s on s.reference=r.reference
          where r.payment_id=$1 and s.test_mode=$2`,[id,process.env.MP_MODE !== 'live'])).rowCount,
      {billingWebhook:true});
      if (!approved) return;
      const payment = await this.provider.request<ProviderPayment>('/v1/payments/' + id);
      const modified = dateValue(payment.date_last_updated);
      if (modified && payment.live_mode === (process.env.MP_MODE === 'live') && (payment.status === 'refunded' || payment.status === 'charged_back' ||
          Number(payment.transaction_amount_refunded ?? 0) > 0)) {
        await this.database.asUser(systemActor,async db => {
          await db.query(`update system.mp_receipts set approved=false,provider_updated_at=$2
            where payment_id=$1 and provider_updated_at <= $2`,[id,modified]);
        },{billingWebhook:true});
      }
    }
  }

  private async applyReceipt(subscription: Subscription, paymentId: string, payment: ProviderPayment, debit: string | null) {
    const modified = dateValue(payment.date_last_updated);
    const paid = dateValue(payment.date_approved);
    if (!modified || payment.live_mode !== !subscription.test_mode) return;
    const approved = payment.status === 'approved' && payment.currency_id === 'BRL' &&
      payment.transaction_amount != null && Math.round(payment.transaction_amount * 100) === subscription.amount_cents &&
      !Number(payment.transaction_amount_refunded ?? 0) && paid !== null;
    await this.database.asUser(systemActor,async db => {
      if (!approved) {
        await db.query(`update system.mp_receipts set approved=false,provider_updated_at=$3 where payment_id=$1
          and reference=$2 and provider_updated_at <= $3`,[paymentId,subscription.reference,modified]);
        return;
      }
      await db.query(
        `insert into system.mp_receipts(payment_id,reference,owner_id,valid_until,approved,provider_updated_at)
         values($1,$2,$3,$4::timestamptz + case when $5='days' then make_interval(days=>$6)
              else make_interval(months=>$6) end,true,$7)
         on conflict(payment_id) do update set approved=excluded.approved,provider_updated_at=excluded.provider_updated_at
         where system.mp_receipts.reference=excluded.reference
           and system.mp_receipts.provider_updated_at < excluded.provider_updated_at`,
        [paymentId,subscription.reference,subscription.owner_id,debit ?? paid,subscription.frequency_unit,
          subscription.frequency,modified],
      );
    },{billingWebhook:true});
  }
}

@ApiTags('Premium')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('billing')
class BillingController {
  constructor(private readonly billing: Billing) {}
  @Get('status') @ApiOkResponse({type:BillingStatus})
  status(@Req() account: AccountRequest) { return this.billing.status(account); }
  @Put('checkout')
  checkout(@Req() account: AccountRequest) { return this.billing.checkout(account); }
  @Put('cancel')
  cancel(@Req() account: AccountRequest) { return this.billing.cancel(account.accountId); }
}

class GrantDuration {
  @ApiProperty({ minimum: 0, maximum: 365, description: 'Use zero para revogar a concessão manual.' })
  @IsInt() @Min(0) @Max(365) days!: number;
}

@ApiTags('Administração Premium')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('billing/admin')
class PremiumAdminController {
  constructor(private readonly database: Database) {}

  @Get()
  overview(@Req() req: AccountRequest) {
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

  @Get('accounts/:account')
  @Header('Cache-Control', 'private, no-store')
  account(@Req() req: AccountRequest,@Param('account',ParseUUIDPipe) account: string) {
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

  @Put('grants/:account')
  manage(@Req() req: AccountRequest,@Param('account',ParseUUIDPipe) account: string,@Body() input: GrantDuration) {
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

@ApiTags('Mercado Pago')
@Controller('billing/mercado-pago')
class PaymentEventsController {
  constructor(private readonly provider: MercadoPago,private readonly billing: Billing) {}
  @Post('webhook') @HttpCode(200)
  async webhook(@Query('data.id') id: string | undefined,@Headers('x-request-id') sent: string | undefined,
    @Headers('x-signature') signature: string | undefined,@Body() body: { type?: unknown } | undefined) {
    const verified = this.provider.verifyWebhook(id,sent,signature);
    await this.billing.notification(body?.type,verified);
    return { received: true };
  }
}

@Module({imports:[AuthModule,DatabaseModule],providers:[Billing,MercadoPago],
  controllers:[BillingController,PremiumAdminController,PaymentEventsController],exports:[Billing]})
export class BillingModule {}
