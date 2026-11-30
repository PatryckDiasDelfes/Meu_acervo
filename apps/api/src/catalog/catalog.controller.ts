import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { CatalogPage } from './dto/catalog-page.dto.js';
import { CatalogQuery } from './dto/catalog-query.dto.js';
import { CatalogService } from './catalog.service.js';
import { Controller, Get, Query, Req, UseGuards } from '@nestjs/common';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';

@ApiTags('Catálogo')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('catalog/editions')
export class CatalogController {
  constructor(private readonly catalog: CatalogService) {}

  @Get()
  @ApiOkResponse({ type: CatalogPage })
  search(@Req() request: AccountRequest, @Query() query: CatalogQuery) {
    return this.catalog.search(request.accountId, query);
  }
}
