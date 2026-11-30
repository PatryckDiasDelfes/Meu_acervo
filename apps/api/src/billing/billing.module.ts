import { AuthModule } from '../auth/auth.module.js';
import { Billing } from './billing.service.js';
import { BillingController, PaymentEventsController, PremiumAdminController } from './billing.controller.js';
import { DatabaseModule } from '../database/database.module.js';
import { MercadoPago } from './mercado-pago.service.js';
import { Module } from '@nestjs/common';
import { PremiumAdminService } from './premium-admin.service.js';

@Module({imports:[AuthModule,DatabaseModule],providers:[Billing,MercadoPago,PremiumAdminService],
  controllers:[BillingController,PremiumAdminController,PaymentEventsController],exports:[Billing]})
export class BillingModule {}
