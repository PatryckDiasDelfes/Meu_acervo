import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Body, Controller, ForbiddenException, Get, Param, ParseUUIDPipe, Put, Req, UseGuards } from '@nestjs/common';
import { Contributions } from './contributions.service.js';
import { Correction } from './dto/correction.dto.js';
import { CorrectionInput } from './dto/correction-input.dto.js';
import { Edition } from '../catalog/dto/edition.dto.js';
import { ManualEdition } from './dto/manual-edition.dto.js';
import { Review } from './dto/review.dto.js';
import { Submission } from './dto/submission.dto.js';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';

@ApiTags('Cadastros e moderação')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('catalog/contributions')
export class ContributionsController {
  constructor(private readonly contributions: Contributions) {}

  @Get()
  @ApiOkResponse({ type: [Submission] })
  own(@Req() req: AccountRequest) {
    return this.contributions.submissions(req.accountId, false);
  }

  @Get('moderation')
  @ApiOkResponse({ type: [Submission] })
  queue(@Req() req: AccountRequest) {
    if (!req.catalogModerator) throw new ForbiddenException('Acesso de moderação necessário.');
    return this.contributions.submissions(req.accountId, true);
  }

  @Get('corrections') @ApiOkResponse({ type: [Correction] })
  corrections(@Req() req: AccountRequest) { return this.contributions.corrections(req.accountId,false); }

  @Get('moderation/corrections') @ApiOkResponse({ type: [Correction] })
  correctionQueue(@Req() req: AccountRequest) {
    if (!req.catalogModerator) throw new ForbiddenException('Acesso de moderação necessário.');
    return this.contributions.corrections(req.accountId,true);
  }

  @Put('corrections/:id') @ApiOkResponse({ type: Correction })
  propose(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: CorrectionInput) {
    return this.contributions.proposeCorrection(req.accountId,id,input);
  }

  @Put('corrections/:id/review') @ApiOkResponse({ type: Correction })
  reviewCorrection(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: Review) {
    if (!req.catalogModerator) throw new ForbiddenException('Acesso de moderação necessário.');
    return this.contributions.reviewCorrection(req.accountId,id,input);
  }

  @Put(':work')
  @ApiOkResponse({ type: Edition })
  create(@Req() req: AccountRequest, @Param('work', ParseUUIDPipe) work: string, @Body() input: ManualEdition) {
    return this.contributions.create(req.accountId, work, input);
  }

  @Put(':work/publication')
  submit(@Req() req: AccountRequest, @Param('work', ParseUUIDPipe) work: string) {
    return this.contributions.submit(req.accountId, work);
  }

  @Put(':work/review')
  review(@Req() req: AccountRequest, @Param('work', ParseUUIDPipe) work: string, @Body() input: Review) {
    if (!req.catalogModerator) throw new ForbiddenException('Acesso de moderação necessário.');
    return this.contributions.review(req.accountId, work, input);
  }
}
