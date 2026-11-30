import { Injectable, ServiceUnavailableException, UnauthorizedException } from '@nestjs/common';
import { createHmac, timingSafeEqual } from 'node:crypto';

export type FrequencyUnit = 'days' | 'months';

export type ProviderState = 'pending' | 'authorized' | 'paused' | 'cancelled';

type Plan = { amount: number; frequency: number; unit: FrequencyUnit; test: boolean; back: string };

export type ProviderSubscription = {
  id?: string; status?: string; init_point?: string; external_reference?: string; last_modified?: string;
};

export type ProviderInvoice = { preapproval_id?: string; debit_date?: string; payment?: { id?: number | string } };

export type ProviderPayment = {
  status?: string; date_approved?: string; date_last_updated?: string; transaction_amount?: number;
  transaction_amount_refunded?: number; currency_id?: string; live_mode?: boolean;
};

export const providerStates: readonly string[] = ['pending','authorized','paused','cancelled'];

export const idFormat = /^[a-z0-9_-]{1,100}$/i;

export class ProviderError extends ServiceUnavailableException {
  constructor(readonly statusCode?: number) {
    super('Não foi possível consultar o Mercado Pago.');
  }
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
