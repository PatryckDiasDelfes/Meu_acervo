import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Body, Controller, Get, Param, ParseUUIDPipe, Put, Req, UseGuards } from '@nestjs/common';
import { EquipReward } from './dto/equip-reward.dto.js';
import { Loan } from './dto/loan.dto.js';
import { LoanAction } from './dto/loan-action.dto.js';
import { LoanEvent } from './dto/loan-event.dto.js';
import { LoanInput } from './dto/loan-input.dto.js';
import { Location } from './dto/location.dto.js';
import { Mascot } from './dto/mascot.dto.js';
import { MoveInput } from './dto/move-input.dto.js';
import { Organization } from './organization.service.js';
import { Shelf } from './dto/shelf.dto.js';
import { ShelfInput } from './dto/shelf-input.dto.js';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';

@ApiTags('Estantes')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('collection/acervos/:acervo')
export class ShelvesController {
  constructor(private readonly organization: Organization) {}
  @Get('shelves') @ApiOkResponse({ type: [Shelf] })
  list(@Req() req: AccountRequest, @Param('acervo', ParseUUIDPipe) acervo: string) {
    return this.organization.shelves(req.accountId, acervo);
  }
  @Put('shelves/:id') @ApiOkResponse({ type: Shelf })
  create(@Req() req: AccountRequest, @Param('acervo', ParseUUIDPipe) acervo: string,
    @Param('id', ParseUUIDPipe) id: string, @Body() input: ShelfInput) {
    return this.organization.createShelf(req.accountId, acervo, id, input.name);
  }
  @Get('copies/:copy/location') @ApiOkResponse({ type: Location })
  location(@Req() req: AccountRequest, @Param('acervo', ParseUUIDPipe) acervo: string,
    @Param('copy', ParseUUIDPipe) copy: string) {
    return this.organization.location(req.accountId, acervo, copy);
  }
  @Put('copies/:copy/location') @ApiOkResponse({ type: Location })
  move(@Req() req: AccountRequest, @Param('acervo', ParseUUIDPipe) acervo: string,
    @Param('copy', ParseUUIDPipe) copy: string, @Body() input: MoveInput) {
    return this.organization.move(req.accountId, acervo, copy, input);
  }
}

@ApiTags('Empréstimos')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('loans')
export class LoansController {
  constructor(private readonly organization: Organization) {}
  @Get() @ApiOkResponse({ type: [Loan] })
  list(@Req() req: AccountRequest) { return this.organization.listLoans(req.accountId); }
  @Get('notifications') @ApiOkResponse({ type: [LoanEvent] })
  inbox(@Req() req: AccountRequest) { return this.organization.inbox(req.accountId); }
  @Put('notifications/:id')
  read(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.organization.readEvent(req.accountId, id);
  }
  @Put(':id') @ApiOkResponse({ type: Loan })
  lend(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string, @Body() input: LoanInput) {
    return this.organization.lend(req.accountId, id, input);
  }
  @Put(':id/state') @ApiOkResponse({ type: Loan })
  transition(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string, @Body() input: LoanAction) {
    return this.organization.transition(req.accountId, id, input.action);
  }
}

@ApiTags('Mascote')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('mascot')
export class MascotController {
  constructor(private readonly organization: Organization) {}
  @Put() @ApiOkResponse({ type: Mascot })
  mascot(@Req() req: AccountRequest) { return this.organization.mascot(req.accountId); }
  @Put('equipment') @ApiOkResponse({ type: Mascot })
  equip(@Req() req: AccountRequest,@Body() input: EquipReward) {
    return this.organization.equip(req.accountId,input.rewardId);
  }
}
