import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { MODULE_METADATA } from '@nestjs/common/constants.js';
import { ContributionsModule } from './contributions.module.js';

test('ContributionsModule registra os controllers e serviços', () => {
  const controllers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.CONTROLLERS, ContributionsModule);
  assert.deepEqual(controllers.map(controller => controller.name), ['ContributionsController']);
  const providers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.PROVIDERS, ContributionsModule);
  assert.deepEqual(providers.map(provider => provider.name).sort(), ['Contributions']);
});
