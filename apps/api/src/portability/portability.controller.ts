import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Body, Controller, Get, Header, Param, ParseUUIDPipe, Put, Req, UseGuards } from '@nestjs/common';
import { Portability, csvCell } from './portability.service.js';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';
import { TransferFile } from './dto/transfer-file.dto.js';
import { TransferResult } from './dto/transfer-result.dto.js';

@ApiTags('Importação e exportação')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('collection/acervos/:id/transfer')
export class PortabilityController {
  constructor(private readonly portability: Portability) {}

  @Get('json') @ApiOkResponse({ type: TransferFile })
  json(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.portability.export(req.accountId, id);
  }

  @Get('csv')
  @Header('Content-Type', 'text/csv; charset=utf-8')
  @ApiOkResponse({ schema: { type: 'string' } })
  async csv(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string) {
    const file = await this.portability.export(req.accountId, id);
    return ['exemplar_id,edicao_id,titulo,edicao,categoria', ...file.items.map((row) =>
      [row.id, row.editionId, row.title, row.edition, row.category].map(csvCell).join(','))].join('\r\n') + '\r\n';
  }

  @Put('preview') @ApiOkResponse({ type: TransferResult })
  preview(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string, @Body() file: TransferFile) {
    return this.portability.merge(req.accountId, id, file, true);
  }

  @Put('merge') @ApiOkResponse({ type: TransferResult })
  merge(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string, @Body() file: TransferFile) {
    return this.portability.merge(req.accountId, id, file, false);
  }
}
