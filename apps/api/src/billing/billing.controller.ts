import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Billing } from './billing.service.js';
import { BillingStatus } from './dto/billing-status.dto.js';
import { Body, Controller, Get, Header, Headers, HttpCode, Param, ParseUUIDPipe, Post, Put, Query, Req, UseGuards } from '@nestjs/common';
import { GrantDuration } from './dto/grant-duration.dto.js';
import { MercadoPago } from './mercado-pago.service.js';
import { PremiumAdminService } from './premium-admin.service.js';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';

@ApiTags('Premium')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('billing')
export class BillingController {
  constructor(private readonly billing: Billing) {}
  @Get('status') @ApiOkResponse({type:BillingStatus})
  status(@Req() account: AccountRequest) { return this.billing.status(account); }
  @Put('checkout')
  checkout(@Req() account: AccountRequest) { return this.billing.checkout(account); }
  @Put('cancel')
  cancel(@Req() account: AccountRequest) { return this.billing.cancel(account.accountId); }
}

@ApiTags('Administração Premium')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('billing/admin')
export class PremiumAdminController {
  constructor(private readonly premium: PremiumAdminService) {}

  @Get()
  overview(@Req() req: AccountRequest) {
    return this.premium.overview(req);
  }

  @Get('accounts/:account')
  @Header('Cache-Control', 'private, no-store')
  account(@Req() req: AccountRequest,@Param('account',ParseUUIDPipe) account: string) {
    return this.premium.account(req, account);
  }

  @Put('grants/:account')
  manage(@Req() req: AccountRequest,@Param('account',ParseUUIDPipe) account: string,@Body() input: GrantDuration) {
    return this.premium.manage(req, account, input);
  }
}

@ApiTags('Mercado Pago')
@Controller('billing/mercado-pago')
export class PaymentEventsController {
  constructor(private readonly provider: MercadoPago,private readonly billing: Billing) {}
  @Post('webhook') @HttpCode(200)
  async webhook(@Query('data.id') id: string | undefined,@Headers('x-request-id') sent: string | undefined,
    @Headers('x-signature') signature: string | undefined,@Body() body: { type?: unknown } | undefined) {
    const verified = this.provider.verifyWebhook(id,sent,signature);
    await this.billing.notification(body?.type,verified);
    return { received: true };
  }
}
