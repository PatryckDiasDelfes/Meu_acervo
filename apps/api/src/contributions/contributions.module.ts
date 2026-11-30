import {
  BadRequestException, Body, ConflictException, Controller, ForbiddenException, Get, Injectable,
  Module, NotFoundException, Param, ParseUUIDPipe, Put, Req, UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import { IsIn, IsNotEmpty, IsOptional, IsString, IsUUID, MaxLength } from 'class-validator';
import type { PoolClient } from 'pg';
import { type AccountRequest, AuthModule, SupabaseAuthGuard } from '../auth/auth.module.js';
import { Edition } from '../catalog/dto/edition.dto.js';
import { type Category } from '../catalog/catalog.constants.js';
import { categories } from '../catalog/catalog.constants.js';
import { Database, DatabaseModule } from '../database/database.module.js';

function clean({ value }: { value: unknown }) {
  return typeof value === 'string' ? value.trim() : value;
}

class EditorialFields {
  @ApiProperty() @Transform(clean) @IsString() @IsNotEmpty() @MaxLength(250) title!: string;
  @ApiProperty({ enum: categories }) @IsIn(categories) category!: Category;
  @ApiProperty() @Transform(clean) @IsString() @IsNotEmpty() @MaxLength(120) label!: string;
  @ApiPropertyOptional() @Transform(clean) @IsOptional() @IsString() @MaxLength(160) publisher?: string;
  @ApiPropertyOptional() @Transform(clean) @IsOptional() @IsString() @MaxLength(32) isbn?: string;
}

class ManualEdition extends EditorialFields {
  @ApiProperty({ format: 'uuid' }) @IsUUID() editionId!: string;
}

class CorrectionInput extends EditorialFields {
  @ApiProperty({ format: 'uuid' }) @IsUUID() editionId!: string;
}

class Correction {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare editionId: string;
  @ApiProperty({ type: EditorialFields }) declare previous: EditorialFields;
  @ApiProperty({ type: EditorialFields }) declare proposed: EditorialFields;
  @ApiProperty() declare status: string;
}

class Review {
  @ApiProperty({ enum: ['approved','rejected'] }) @IsIn(['approved','rejected'])
  status!: 'approved' | 'rejected';
}

class Submission {
  @ApiProperty({ format: 'uuid' }) declare workId: string;
  @ApiProperty() declare title: string;
  @ApiProperty({ enum: categories }) declare category: Category;
  @ApiProperty({ enum: ['pending','approved','rejected'] }) declare status: string;
  @ApiProperty({ type: [Edition] }) declare editions: Edition[];
}

const editorialFields = "jsonb_build_object('title',w.title,'category',w.category,'label',e.label,'publisher',e.publisher,'isbn',e.isbn)";
const correctionFields = 'id,edition_id "editionId",previous,proposed,status';

const editionsView = `e.id,w.id "workId",w.title,w.category,e.label,e.publisher,e.isbn,w.publication='private' "isPrivate"`;

@Injectable()
class Contributions {
  constructor(private readonly database: Database) {}

  create(owner: string, work: string, input: ManualEdition): Promise<Edition> {
    return this.database.asUser(owner, async (db) => {
      const id = input.editionId.toLowerCase();
      const publisher = input.publisher || null;
      const isbn = input.isbn || null;
      await db.query(`insert into catalog.works(id,title,category,owner_id,publication)
         values($1,$2,$3,$4,'private') on conflict do nothing`, [work, input.title, input.category, owner]);
      const found = await db.query(
        'select 1 from catalog.works where id=$1 and owner_id=$2 and title=$3 and category=$4',
        [work, owner, input.title, input.category]);
      if (!found.rowCount) throw new ConflictException('Já existe outro cadastro com este identificador.');
      const select = `select ${editionsView} from catalog.editions e
        join catalog.works w on w.id=e.work_id where e.id=$1 and w.id=$2`;
      let { rows: [edition] } = await db.query<Edition>(select,[id, work]);
      if (!edition) {
        await db.query(`insert into catalog.editions(id,work_id,label,publisher,isbn)
          values($1,$2,$3,$4,$5) on conflict do nothing`, [id, work, input.label, publisher, isbn]);
        ({ rows: [edition] } = await db.query<Edition>(select,[id, work]));
      }
      if (!edition || edition.label !== input.label || edition.publisher !== publisher || edition.isbn !== isbn) {
        throw new ConflictException('Já existe outra edição com este identificador.');
      }
      return edition;
    });
  }

  private async list(db: PoolClient, queue: boolean): Promise<Submission[]> {
    const { rows } = await db.query<Submission>(
      `select r.work_id "workId",w.title,w.category,r.status,
              json_agg(json_build_object('id',e.id,'workId',w.id,'title',w.title,'category',w.category,
                'label',e.label,'publisher',e.publisher,'isbn',e.isbn,'isPrivate',w.publication='private') order by e.label,e.id) editions
         from catalog.publication_requests r join catalog.works w on w.id=r.work_id
         join catalog.editions e on e.work_id=w.id
        where ($1::boolean and r.status='pending') or
              (not $1::boolean and r.owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid)
        group by r.work_id,w.id order by r.submitted_at desc,r.work_id`, [queue]);
    return rows;
  }

  submissions(owner: string, queue: boolean): Promise<Submission[]> {
    return this.database.asUser(owner, (db) => this.list(db, queue), queue ? { catalogModerator: true } : undefined);
  }

  submit(owner: string, work: string) {
    return this.database.asUser(owner, async (db) => {
      const { rows: [candidate] } = await db.query<{ publication: string }>(
        'select publication from catalog.works where id=$1 and owner_id=$2', [work, owner]);
      if (!candidate) throw new NotFoundException('Cadastro próprio não encontrado.');
      if (candidate.publication === 'private') {
        await db.query('insert into catalog.publication_requests(work_id) values($1) on conflict do nothing',[work]);
      }
      const { rows: [request] } = await db.query<{ status: string }>(
        'select status from catalog.publication_requests where work_id=$1',[work]);
      if (!request) throw new NotFoundException('Solicitação não encontrada.');
      return request;
    });
  }

  corrections(owner: string, queue: boolean): Promise<Correction[]> {
    return this.database.asUser(owner, async (db) => (await db.query<Correction>(
      `select ${correctionFields} from catalog.correction_requests
       where ($1::boolean and status='pending') or (not $1::boolean and owner_id=$2)
       order by submitted_at desc,id`, [queue,owner],
    )).rows, queue ? { catalogModerator: true } : undefined);
  }

  proposeCorrection(owner: string, id: string, input: CorrectionInput): Promise<Correction> {
    return this.database.asUser(owner, async (db) => {
      const proposal = { title: input.title, category: input.category, label: input.label,
        publisher: input.publisher || null, isbn: input.isbn || null };
      const { rows: [edition] } = await db.query<{ previous: EditorialFields; changed: boolean }>(
        `select ${editorialFields} previous, ${editorialFields} <> $2::jsonb changed
         from catalog.editions e join catalog.works w on w.id=e.work_id
         where e.id=$1 and w.publication='published'`, [input.editionId,proposal]);
      if (!edition) throw new NotFoundException('Edição publicada não encontrada.');
      if (edition.changed) {
        await db.query(`insert into catalog.correction_requests(id,edition_id,previous,proposed)
          values($1,$2,$3,$4) on conflict do nothing`, [id,input.editionId,edition.previous,proposal]);
      }
      const { rows: [stored] } = await db.query<Correction>(
        `select ${correctionFields} from catalog.correction_requests
         where id=$1 and edition_id=$2 and proposed=$3::jsonb`, [id,input.editionId,proposal]);
      if (stored) return stored;
      if (!edition.changed) throw new BadRequestException('Altere ao menos um dado da edição.');
      throw new ConflictException('Identificador de sugestão em uso.');
    });
  }

  reviewCorrection(reviewer: string, id: string, input: Review): Promise<Correction> {
    return this.database.asUser(reviewer, async (db) => {
      const { rows: [base] } = await db.query<{ workId: string }>(
        `select e.work_id "workId" from catalog.correction_requests r
         join catalog.editions e on e.id=r.edition_id where r.id=$1`, [id]);
      if (!base) throw new NotFoundException('Sugestão não encontrada.');
      await db.query('select pg_advisory_xact_lock(hashtextextended($1,5841))', [base.workId]);
      const { rows: [request] } = await db.query<Correction>(
        `select ${correctionFields} from catalog.correction_requests where id=$1`, [id]);
      if (request.status === input.status) return request;
      if (request.status !== 'pending') throw new ConflictException('A sugestão já foi analisada.');
      if (input.status === 'approved') {
        const unchanged = await db.query(
          `select 1 from catalog.editions e join catalog.works w on w.id=e.work_id
           where e.id=$1 and w.publication='published' and ${editorialFields}=$2::jsonb
           for update of w,e`, [request.editionId,request.previous]);
        if (!unchanged.rowCount) throw new ConflictException('Os dados mudaram após o envio. Solicite uma sugestão atualizada.');
        const fields = request.proposed;
        await db.query('update catalog.works set title=$2,category=$3 where id=$1',
          [base.workId,fields.title,fields.category]);
        await db.query('update catalog.editions set label=$2,publisher=$3,isbn=$4 where id=$1',
          [request.editionId,fields.label,fields.publisher,fields.isbn]);
      }
      const { rows: [result] } = await db.query<Correction>(
        `update catalog.correction_requests set status=$2,reviewed_at=now(),reviewer_id=$3
         where id=$1 returning ${correctionFields}`, [id,input.status,reviewer]);
      return result;
    }, { catalogModerator: true });
  }

  review(reviewer: string, work: string, input: Review) {
    return this.database.asUser(reviewer, async (db) => {
      const updated = await db.query(
        `update catalog.publication_requests set status=$2, reviewed_at=now(), reviewer_id=$3
          where work_id=$1 and status='pending'`, [work, input.status, reviewer]);
      if (!updated.rowCount) {
        const { rows: [existing] } = await db.query<{ status: string }>(
          'select status from catalog.publication_requests where work_id=$1',[work]);
        if (existing?.status === input.status) return { status: input.status };
        if (existing) throw new ConflictException('A solicitação já foi analisada.');
        throw new NotFoundException('Solicitação não encontrada.');
      }
      if (input.status === 'approved') {
        const publication = await db.query("update catalog.works set publication='published' where id=$1",[work]);
        if (!publication.rowCount) throw new ConflictException('O título já mudou de estado.');
      }
      return { status: input.status };
    }, { catalogModerator: true });
  }
}

@ApiTags('Cadastros e moderação')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('catalog/contributions')
class ContributionsController {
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
@Module({ imports: [AuthModule, DatabaseModule], providers: [Contributions], controllers: [ContributionsController] })
export class ContributionsModule {}
