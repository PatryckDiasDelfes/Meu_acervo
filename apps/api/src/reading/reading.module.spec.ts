import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { MODULE_METADATA } from '@nestjs/common/constants.js';
import { ReadingModule } from './reading.module.js';

test('ReadingModule registra os controllers e serviços', () => {
  const controllers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.CONTROLLERS, ReadingModule);
  assert.deepEqual(controllers.map(controller => controller.name), ['ReadingController']);
  const providers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.PROVIDERS, ReadingModule);
  assert.deepEqual(providers.map(provider => provider.name).sort(), ['Reading']);
});
