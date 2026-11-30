import {
  Body, ConflictException, Controller, Get, Injectable, Module, NotFoundException,
  Param, ParseUUIDPipe, Put, Query, Req, UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiProperty, ApiTags } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import { IsInt, IsNotEmpty, IsString, IsUUID, Max, MaxLength, Min } from 'class-validator';
import { type AccountRequest, AuthModule, SupabaseAuthGuard } from '../auth/auth.module.js';
import { PAGE_SIZE } from '../catalog/catalog.constants.js';
import { PageQuery } from '../catalog/dto/page-query.dto.js';
import { Edition } from '../catalog/dto/edition.dto.js';
import { Database, DatabaseModule } from '../database/database.module.js';

class Acervo {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare name: string;
}

class AcervoInput {
  @ApiProperty({ minLength: 1, maxLength: 120 })
  @Transform(({ value }) => typeof value === 'string' ? value.trim() : value)
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  name!: string;
}

class RegistrationInput {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  editionId!: string;

  @ApiProperty({ minimum: 1, maximum: 1000 })
  @IsInt()
  @Min(1)
  @Max(1000)
  quantity!: number;
}

class Registration extends RegistrationInput {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare acervoId: string;
}

class Copy {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare registrationId: string;
  @ApiProperty() declare ordinal: number;
  @ApiProperty() declare quantity: number;
  @ApiProperty({ type: Edition }) declare edition: Edition;
}

class CopiesPage {
  @ApiProperty({ type: [Copy] }) declare items: Copy[];
  @ApiProperty({ type: Number, nullable: true }) declare nextOffset: number | null;
}

@Injectable()
class CollectionService {
  constructor(private readonly database: Database) {}

  list(accountId: string): Promise<Acervo[]> {
    return this.database.asUser(accountId, async (client) => {
      const { rows } = await client.query<Acervo>(
        'select id, name from collection.acervos order by name, id',
      );
      return rows;
    });
  }

  create(accountId: string, id: string, input: AcervoInput): Promise<Acervo> {
    return this.database.asUser(accountId, async (client) => {
      await client.query(
        'insert into collection.acervos(id, name) values ($1, $2) on conflict (id) do nothing',
        [id, input.name],
      );
      const { rows: [acervo] } = await client.query<Acervo>(
        'select id, name from collection.acervos where id = $1', [id],
      );
      if (!acervo || acervo.name !== input.name) {
        throw new ConflictException('Identificador de acervo em uso.');
      }
      return acervo;
    });
  }

  register(accountId: string, acervoId: string, id: string, input: RegistrationInput): Promise<Registration> {
    return this.database.asUser(accountId, async (client) => {
      const [acervo, edition] = [
        await client.query('select 1 from collection.acervos where id = $1', [acervoId]),
        await client.query('select 1 from catalog.editions where id = $1', [input.editionId]),
      ];
      if (!acervo.rowCount || !edition.rowCount) {
        throw new NotFoundException('Acervo ou edição não encontrado.');
      }

      const inserted = await client.query(
        `insert into collection.registrations(id, acervo_id, edition_id, quantity)
         values ($1, $2, $3, $4) on conflict (id) do nothing`,
        [id, acervoId, input.editionId, input.quantity],
      );
      const { rows: [registration] } = await client.query<Registration>(
        `select id, acervo_id as "acervoId", edition_id as "editionId", quantity
           from collection.registrations where id = $1`, [id],
      );
      if (!registration || registration.acervoId !== acervoId.toLowerCase() ||
          registration.editionId !== input.editionId.toLowerCase() ||
          registration.quantity !== input.quantity) {
        throw new ConflictException('Identificador de cadastro em uso.');
      }

      if (inserted.rowCount) {
        await client.query(
          `insert into collection.copies(registration_id, ordinal)
           select $1, ordinal from generate_series(1, $2::integer) as ordinal`,
          [id, input.quantity],
        );
      }
      return registration;
    });
  }

  copies(accountId: string, acervoId: string, query: PageQuery): Promise<CopiesPage> {
    return this.database.asUser(accountId, async (client) => {
      const acervo = await client.query('select 1 from collection.acervos where id = $1', [acervoId]);
      if (!acervo.rowCount) {
        throw new NotFoundException('Acervo não encontrado.');
      }

      const { rows } = await client.query<Copy>(
        `select c.id, c.registration_id as "registrationId", c.ordinal, r.quantity,
                json_build_object('id', e.id, 'workId', w.id, 'title', w.title,
                  'category', w.category, 'label', e.label, 'publisher', e.publisher,
                  'isbn', e.isbn, 'isPrivate', w.publication='private') as edition
           from collection.copies c
           join collection.registrations r on r.id = c.registration_id
           join catalog.editions e on e.id = r.edition_id
           join catalog.works w on w.id = e.work_id
          where r.acervo_id = $1 and ($2::text is null or w.category = $2)
          order by w.title, e.label, r.id, c.ordinal
          limit $3 offset $4`,
        [acervoId, query.category ?? null, PAGE_SIZE + 1, query.offset],
      );
      return {
        items: rows.slice(0, PAGE_SIZE),
        nextOffset: rows.length > PAGE_SIZE ? query.offset + PAGE_SIZE : null,
      };
    });
  }
}

@ApiTags('Acervo')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('collection/acervos')
class CollectionController {
  constructor(private readonly collection: CollectionService) {}

  @Get()
  @ApiOkResponse({ type: [Acervo] })
  list(@Req() request: AccountRequest) {
    return this.collection.list(request.accountId);
  }

  @Put(':acervoId')
  @ApiOkResponse({ type: Acervo })
  create(@Req() request: AccountRequest, @Param('acervoId', ParseUUIDPipe) id: string, @Body() input: AcervoInput) {
    return this.collection.create(request.accountId, id, input);
  }

  @Get(':acervoId/copies')
  @ApiOkResponse({ type: CopiesPage })
  copies(@Req() request: AccountRequest, @Param('acervoId', ParseUUIDPipe) id: string, @Query() query: PageQuery) {
    return this.collection.copies(request.accountId, id, query);
  }

  @Put(':acervoId/registrations/:registrationId')
  @ApiOkResponse({ type: Registration })
  register(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) acervoId: string,
    @Param('registrationId', ParseUUIDPipe) id: string,
    @Body() input: RegistrationInput,
  ) {
    return this.collection.register(request.accountId, acervoId, id, input);
  }
}

@Module({ imports: [AuthModule, DatabaseModule], controllers: [CollectionController], providers: [CollectionService] })
export class CollectionModule {}
