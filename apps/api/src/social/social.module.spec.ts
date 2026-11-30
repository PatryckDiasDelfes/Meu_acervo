import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { MODULE_METADATA } from '@nestjs/common/constants.js';
import { SocialModule } from './social.module.js';

test('SocialModule registra os controllers e serviços', () => {
  const controllers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.CONTROLLERS, SocialModule);
  assert.deepEqual(controllers.map(controller => controller.name), ['SocialController']);
  const providers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.PROVIDERS, SocialModule);
  assert.deepEqual(providers.map(provider => provider.name).sort(), ['Social']);
});
