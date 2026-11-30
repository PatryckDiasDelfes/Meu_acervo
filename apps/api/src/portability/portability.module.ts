import {
  BadRequestException, Body, ConflictException, Controller, Get, Header, Injectable,
  Module, NotFoundException, Param, ParseUUIDPipe, Put, Req, UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiProperty, ApiTags } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { ArrayMaxSize, Equals, IsArray, IsOptional, IsString, IsUUID, ValidateNested } from 'class-validator';
import type { PoolClient } from 'pg';
import { type AccountRequest, AuthModule, SupabaseAuthGuard } from '../auth/auth.module.js';
import { Database, DatabaseModule } from '../database/database.module.js';

class TransferItem {
  @ApiProperty({ format: 'uuid' }) @IsUUID() id!: string;
  @ApiProperty({ format: 'uuid' }) @IsUUID() editionId!: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() title?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() edition?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() category?: string;
}

class TransferFile {
  @ApiProperty({ enum: [1] }) @Equals(1) version!: number;
  @ApiProperty({ required: false }) @IsOptional() @IsString() acervo?: string;
  @ApiProperty({ type: [TransferItem], maxItems: 10000 })
  @IsArray() @ArrayMaxSize(10000) @ValidateNested({ each: true }) @Type(() => TransferItem)
  items!: TransferItem[];
}

class TransferResult {
  @ApiProperty() declare newItems: number;
  @ApiProperty() declare existingItems: number;
}

@Injectable()
class Portability {
  constructor(private readonly database: Database) {}

  private async name(db: PoolClient, acervoId: string): Promise<string> {
    const { rows: [acervo] } = await db.query<{ name: string }>(
      'select name from collection.acervos where id=$1', [acervoId]);
    if (!acervo) throw new NotFoundException('Acervo não encontrado.');
    return acervo.name;
  }

  export(owner: string, acervoId: string): Promise<TransferFile> {
    return this.database.asUser(owner, async (db) => {
      const acervo = await this.name(db, acervoId);
      const { rows } = await db.query<TransferItem>(
        `select c.id,r.edition_id "editionId",w.title,e.label edition,w.category
           from collection.copies c join collection.registrations r on r.id=c.registration_id
           join catalog.editions e on e.id=r.edition_id join catalog.works w on w.id=e.work_id
           where r.acervo_id=$1 order by w.title,e.label,r.id,c.ordinal`, [acervoId]);
      return { version: 1, acervo, items: rows };
    });
  }

  merge(owner: string, acervoId: string, file: TransferFile, preview: boolean): Promise<TransferResult> {
    const ids = file.items.map((item) => item.id.toLowerCase());
    if (new Set(ids).size !== ids.length) throw new BadRequestException('O arquivo repete identificadores.');
    return this.database.asUser(owner, async (db) => {
      await this.name(db, acervoId);
      await db.query('select pg_advisory_xact_lock(hashtextextended($1, 9811))',
        [`${owner}:${acervoId.toLowerCase()}`]);
      const { rows } = await db.query<{ source: string; edition: string; known: boolean; existing: string | null }>(
        `with supplied as (select * from unnest($2::uuid[],$3::uuid[]) as i(source,edition)),
         local_copies as (
           select c.id,r.edition_id from collection.copies c
           join collection.registrations r on r.id=c.registration_id where r.acervo_id=$1
         )
         select i.source,i.edition,e.id is not null known,
           coalesce(direct.edition_id,imported.edition_id) existing from supplied i
         left join catalog.editions e on e.id=i.edition
         left join collection.imported_copy_origins o on o.acervo_id=$1 and o.original_id=i.source
         left join local_copies direct on direct.id=i.source
         left join local_copies imported on imported.id=o.copy_id`,
        [acervoId, ids, file.items.map((item) => item.editionId)]);
      if (rows.some((row) => !row.known)) throw new BadRequestException('O arquivo contém edições ausentes deste catálogo.');
      if (rows.some((row) => row.existing !== null && row.existing !== row.edition)) {
        throw new ConflictException('O arquivo conflita com exemplares existentes.');
      }
      const additions = rows.filter((row) => row.existing === null);
      if (!preview && additions.length) {
        await db.query(
          `with supplied as materialized (
             select source,edition,gen_random_uuid() reg,gen_random_uuid() copy
             from unnest($2::uuid[],$3::uuid[]) i(source,edition)
           ), registrations as (
             insert into collection.registrations(id,acervo_id,edition_id,quantity)
             select reg,$1,edition,1 from supplied returning id
           ), copies as (
             insert into collection.copies(id,registration_id,ordinal)
             select s.copy,s.reg,1 from supplied s join registrations r on r.id=s.reg returning id
           )
           insert into collection.imported_copy_origins(acervo_id,original_id,copy_id)
           select $1,s.source,c.id from supplied s join copies c on c.id=s.copy`,
          [acervoId, additions.map((row) => row.source), additions.map((row) => row.edition)]);
      }
      return { newItems: additions.length, existingItems: rows.length - additions.length };
    });
  }
}

function csvCell(value: string | undefined) {
  const text = value ?? '';
  const safe = /^\s*[=+@\-]|^[\t\r\n]/.test(text) ? "'" + text : text;
  return '"' + safe.replaceAll('"', '""') + '"';
}

@ApiTags('Importação e exportação')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('collection/acervos/:id/transfer')
class PortabilityController {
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

@Module({ imports: [AuthModule, DatabaseModule], providers: [Portability], controllers: [PortabilityController] })
export class PortabilityModule {}
