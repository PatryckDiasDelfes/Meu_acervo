import { Controller, Get, Module } from '@nestjs/common';
import { ApiOkResponse, ApiTags } from '@nestjs/swagger';

import { CatalogModule } from './catalog/catalog.module.js';
import { CollectionModule } from './collection/collection.module.js';
import { ReadingModule } from './reading/reading.module.js';
import { OrganizationModule } from './organization/organization.module.js';
import { PortabilityModule } from './portability/portability.module.js';
import { ContributionsModule } from './contributions/contributions.module.js';
import { SocialModule } from './social/social.module.js';
import { CoversModule } from './covers/covers.module.js';
import { BillingModule } from './billing/billing.module.js';
import { AccountModule } from './account/account.module.js';

@ApiTags('Operação')
@Controller('health')
class HealthController {
  @Get()
  @ApiOkResponse({
    description: 'O processo da API está respondendo.',
    schema: {
      type: 'object',
      required: ['status'],
      properties: { status: { type: 'string', enum: ['ok'] } },
    },
  })
  check(): { status: 'ok' } {
    return { status: 'ok' };
  }
}

@Module({ imports: [CatalogModule, CollectionModule, ReadingModule, OrganizationModule, PortabilityModule, ContributionsModule, SocialModule, CoversModule, BillingModule, AccountModule], controllers: [HealthController] })
export class AppModule {}
