import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { MODULE_METADATA } from '@nestjs/common/constants.js';
import { CollectionModule } from './collection.module.js';

test('CollectionModule registra os controllers e serviços', () => {
  const controllers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.CONTROLLERS, CollectionModule);
  assert.deepEqual(controllers.map(controller => controller.name), ['CollectionController']);
  const providers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.PROVIDERS, CollectionModule);
  assert.deepEqual(providers.map(provider => provider.name).sort(), ['CollectionService']);
});
