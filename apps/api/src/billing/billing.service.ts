import { BadRequestException, ConflictException, Injectable, ServiceUnavailableException } from '@nestjs/common';
import { BillingStatus } from './dto/billing-status.dto.js';
import { Database } from '../database/database.module.js';
import { MercadoPago, ProviderError, idFormat, providerStates, type FrequencyUnit, type ProviderInvoice, type ProviderPayment, type ProviderState, type ProviderSubscription } from './mercado-pago.service.js';
import { productConfig } from '../config/product.js';
import { type AccountRequest } from '../auth/auth.module.js';

type Subscription = {
  reference: string; owner_id: string; provider_id: string | null; checkout_url: string | null;
  amount_cents: number; frequency: number; frequency_unit: FrequencyUnit; test_mode: boolean;
  status: 'creating' | 'failed' | ProviderState;
};

const systemActor = '00000000-0000-0000-0000-000000000000';

const uuid = '[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}';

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
