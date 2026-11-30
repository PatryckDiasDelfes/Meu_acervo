import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { MODULE_METADATA } from '@nestjs/common/constants.js';
import { PortabilityModule } from './portability.module.js';

test('PortabilityModule registra os controllers e serviços', () => {
  const controllers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.CONTROLLERS, PortabilityModule);
  assert.deepEqual(controllers.map(controller => controller.name), ['PortabilityController']);
  const providers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.PROVIDERS, PortabilityModule);
  assert.deepEqual(providers.map(provider => provider.name).sort(), ['Portability']);
});
