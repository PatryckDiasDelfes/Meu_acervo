import { AuthModule } from '../auth/auth.module.js';
import { CollectionController } from './collection.controller.js';
import { CollectionService } from './collection.service.js';
import { DatabaseModule } from '../database/database.module.js';
import { Module } from '@nestjs/common';

@Module({ imports: [AuthModule, DatabaseModule], controllers: [CollectionController], providers: [CollectionService] })
export class CollectionModule {}
