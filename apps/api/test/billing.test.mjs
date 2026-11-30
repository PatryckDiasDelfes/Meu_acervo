import assert from 'node:assert/strict';
import { createHmac, randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { decodeJwt, SignJWT } from 'jose';
import { createApplication } from '../dist/application.js';
import { MercadoPago } from '../dist/billing/mercado-pago.service.js';

const configured = Boolean(process.env.DATABASE_URL && process.env.SUPABASE_URL && process.env.SUPABASE_JWT_SECRET);
test('Mercado Pago só habilita Premium após pagamento confirmado e revoga no estorno', {skip: !configured}, async () => {
  let owner = randomUUID();
  if (process.env.TEST_LIVE_AUTH === '1') {
    const signup = await fetch(process.env.SUPABASE_URL+'/auth/v1/signup',{
      method:'POST',headers:{'Content-Type':'application/json'},
      body:JSON.stringify({email:`billing-${owner}@example.test`,password:randomUUID()}),
    });
    assert.equal(signup.status,200);
    owner = decodeJwt((await signup.json()).access_token).sub;
  }
  const secret = randomUUID();
  Object.assign(process.env, {
    MP_MODE:'test',MP_ACCESS_TOKEN:'TEST-' + randomUUID(),MP_WEBHOOK_SECRET:secret,
    MP_AMOUNT_CENTS:'1234',MP_FREQUENCY:'1',MP_FREQUENCY_UNIT:'months',
    MP_BACK_URL:'https://example.org/#/premium',
  });
  const access = await new SignJWT({role:'authenticated',email:'billing@example.org'})
    .setProtectedHeader({alg:'HS256'}).setSubject(owner).setAudience('authenticated')
    .setIssuer(process.env.SUPABASE_URL+'/auth/v1').setIssuedAt().setExpirationTime('5m')
    .sign(new TextEncoder().encode(process.env.SUPABASE_JWT_SECRET));
  const admin = await new SignJWT({role:'authenticated',app_metadata:{meu_acervo_premium_admin:true}})
    .setProtectedHeader({alg:'HS256'}).setSubject(randomUUID()).setAudience('authenticated')
    .setIssuer(process.env.SUPABASE_URL+'/auth/v1').setIssuedAt().setExpirationTime('5m')
    .sign(new TextEncoder().encode(process.env.SUPABASE_JWT_SECRET));
  const app = await createApplication(false);
  const provider = app.get(MercadoPago);
  const subscriptionId = randomUUID().replaceAll('-','');
  const now = new Date().toISOString();
  const invoiceId = '301234';
  const paymentId = String(Date.now());
  let external;
  let refunded = false;
  let calls = 0;
  let subscriptionStatus = 'pending';
  const remote = () => ({
    id:subscriptionId,status:subscriptionStatus,external_reference:external,
    init_point:`https://www.mercadopago.com.br/subscriptions/checkout?preapproval_id=${subscriptionId}`,
    last_modified:new Date(subscriptionStatus === 'pending' ? now : Date.parse(now)+1000).toISOString(),
  });
  provider.request = async (path,method='GET',body) => {
    if (path === '/preapproval' && method === 'POST') {
      calls++;
      assert.equal(body.auto_recurring.transaction_amount,12.34);
      assert.equal(body.auto_recurring.currency_id,'BRL');
      external = body.external_reference;
      return remote();
    }
    if (path === '/preapproval/' + subscriptionId) {
      if (method === 'PUT') {
        assert.equal(body.status,'cancelled');
        subscriptionStatus = 'cancelled';
      }
      return remote();
    }
    if (path === '/authorized_payments/' + invoiceId) {
      return {preapproval_id:subscriptionId,debit_date:now,payment:{id:paymentId}};
    }
    if (path === '/v1/payments/' + paymentId) {
      return {
        status:refunded?'refunded':'approved',currency_id:'BRL',live_mode:false,transaction_amount:12.34,
        transaction_amount_refunded:refunded?12.34:0,date_approved:now,
        date_last_updated:new Date(Date.parse(now)+(refunded?4000:2000)).toISOString(),
      };
    }
    throw new Error('Rota inesperada no Mercado Pago simulado');
  };

  try {
    await app.listen(0,'127.0.0.1');
    const base = await app.getUrl();
    async function api(path,method='GET') {
      return fetch(base + '/billing/' + path,{method,headers:{Authorization:`Bearer ${access}`}});
    }
    async function webhook(type,id,valid=true) {
      const requestId = randomUUID();
      const ts = String(Date.now());
      const signature = valid ? createHmac('sha256',secret).update(`id:${id};request-id:${requestId};ts:${ts};`).digest('hex')
        : '0'.repeat(64);
      return fetch(base + '/billing/mercado-pago/webhook?data.id='+id,{
        method:'POST',
        headers:{'Content-Type':'application/json','x-request-id':requestId,'x-signature':`ts=${ts},v1=${signature}`},
        body:JSON.stringify({type}),
      });
    }
    assert.equal((await (await api('status')).json()).premium,false);
    const checkout = await api('checkout','PUT');
    assert.equal(checkout.status,200);
    assert.ok((await checkout.json()).url.includes(subscriptionId));
    assert.equal((await api('checkout','PUT')).status,200);
    assert.equal(calls,1);
    // A changed product quote must not misrepresent a reserved checkout.
    process.env.MP_AMOUNT_CENTS='6789';
    process.env.MP_FREQUENCY='2';
    assert.equal((await (await api('status')).json()).amountCents,1234);
    assert.equal((await (await api('status')).json()).frequency,1);


    subscriptionStatus='authorized';
    assert.equal((await webhook('subscription_preapproval',subscriptionId)).status,200);
    assert.equal((await (await api('status')).json()).premium,false);
    assert.equal((await webhook('subscription_authorized_payment',invoiceId,false)).status,401);
    assert.equal((await webhook('subscription_authorized_payment',invoiceId)).status,200);
    const paid = await (await api('status')).json();
    assert.equal(paid.premium,true);
    assert.ok(paid.validUntil);
    const inspect = () => fetch(base+'/billing/admin/accounts/'+owner,{headers:{Authorization:`Bearer ${admin}`}});
    if (process.env.TEST_LIVE_AUTH === '1') {
      const lookup = await inspect();
      assert.equal(lookup.status,200);
      const { subscriptions } = await lookup.json();
      assert.equal(subscriptions.length,1);
      assert.partialDeepStrictEqual(subscriptions[0],{testMode:true,status:'authorized',active:true});
      assert.equal(new Date(subscriptions[0].validUntil).toISOString(),paid.validUntil);
    }
    assert.equal((await webhook('subscription_authorized_payment',invoiceId)).status,200);
    assert.equal((await (await api('status')).json()).validUntil,paid.validUntil);
    assert.equal((await api('cancel','PUT')).status,200);
    assert.equal((await (await api('status')).json()).premium,true);
    if (process.env.TEST_LIVE_AUTH === '1') {
      assert.partialDeepStrictEqual((await (await inspect()).json()).subscriptions[0],{
        status:'cancelled',active:true,
      });
    }
    refunded=true;
    assert.equal((await webhook('payment',paymentId)).status,200);
    assert.equal((await (await api('status')).json()).premium,false);
    if (process.env.TEST_LIVE_AUTH === '1') {
      assert.partialDeepStrictEqual((await (await inspect()).json()).subscriptions[0],{
        active:false,validUntil:null,
      });
    }
  } finally {
    await app.close();
  }
});
