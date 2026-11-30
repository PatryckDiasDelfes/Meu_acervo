import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { MODULE_METADATA } from '@nestjs/common/constants.js';
import { BillingModule } from './billing.module.js';

test('BillingModule registra os controllers e serviços', () => {
  const controllers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.CONTROLLERS, BillingModule);
  assert.deepEqual(controllers.map(controller => controller.name), ['BillingController', 'PremiumAdminController', 'PaymentEventsController']);
  const providers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.PROVIDERS, BillingModule);
  assert.deepEqual(providers.map(provider => provider.name).sort(), ['Billing', 'MercadoPago', 'PremiumAdminService']);
});
