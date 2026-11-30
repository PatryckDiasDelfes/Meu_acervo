import { AuthModule } from '../auth/auth.module.js';
import { BillingModule } from '../billing/billing.module.js';
import { DatabaseModule } from '../database/database.module.js';
import { Module } from '@nestjs/common';
import { Reading } from './reading.service.js';
import { ReadingController } from './reading.controller.js';

@Module({ imports: [AuthModule, DatabaseModule, BillingModule], providers: [Reading], controllers: [ReadingController] })
export class ReadingModule {}
