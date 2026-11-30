import {
  Controller, Get, Injectable, Module, Query, Req, UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';
import { type AccountRequest, AuthModule, SupabaseAuthGuard } from '../auth/auth.module.js';
import { Database, DatabaseModule } from '../database/database.module.js';

export const categories = ['book', 'manga', 'comic'] as const;
export type Category = typeof categories[number];

export class PageQuery {
  @ApiPropertyOptional({ type: Number, default: 0 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(0)
  @Max(2147483647)
  offset = 0;

  @ApiPropertyOptional({ enum: categories })
  @IsOptional()
  @IsIn(categories)
  category?: Category;
}

class CatalogQuery extends PageQuery {
  @ApiPropertyOptional({ maxLength: 200 })
  @IsOptional()
  @IsString()
  @MaxLength(200)
  q?: string;
}

export class Edition {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare workId: string;
  @ApiProperty() declare title: string;
  @ApiProperty({ enum: categories }) declare category: Category;
  @ApiProperty() declare label: string;
  @ApiProperty() declare isPrivate: boolean;
  @ApiProperty({ type: String, nullable: true }) declare publisher: string | null;
  @ApiProperty({ type: String, nullable: true }) declare isbn: string | null;
}

class CatalogPage {
  @ApiProperty({ type: [Edition] }) declare items: Edition[];
  @ApiProperty({ type: Number, nullable: true }) declare nextOffset: number | null;
}

export const PAGE_SIZE = 30;

@Injectable()
class CatalogService {
  constructor(private readonly database: Database) {}

  search(accountId: string, query: CatalogQuery): Promise<CatalogPage> {
    return this.database.asUser(accountId, async (client) => {
      const { rows } = await client.query<Edition>(
        `select e.id, w.id as "workId", w.title, w.category, e.label, e.publisher, e.isbn, w.publication='private' as "isPrivate"
           from catalog.editions e join catalog.works w on w.id = e.work_id
          where ($1::text is null or w.category = $1)
            and (
              $2 = '' or strpos(lower(w.title), lower($2)) > 0
              or strpos(lower(e.label), lower($2)) > 0
              or strpos(lower(e.publisher), lower($2)) > 0
              or ($3 <> '' and strpos(upper(regexp_replace(coalesce(e.isbn, ''), '[^0-9Xx]', '', 'g')), $3) > 0)
            )
          order by w.title, e.label, e.id
          limit $4 offset $5`,
        [query.category ?? null, query.q?.trim() ?? '',
          /^[0-9Xx -]+$/.test(query.q ?? '') ? query.q!.replace(/[^0-9Xx]/g, '').toUpperCase() : '',
          PAGE_SIZE + 1, query.offset],
      );
      return {
        items: rows.slice(0, PAGE_SIZE),
        nextOffset: rows.length > PAGE_SIZE ? query.offset + PAGE_SIZE : null,
      };
    });
  }
}

@ApiTags('Catálogo')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('catalog/editions')
class CatalogController {
  constructor(private readonly catalog: CatalogService) {}

  @Get()
  @ApiOkResponse({ type: CatalogPage })
  search(@Req() request: AccountRequest, @Query() query: CatalogQuery) {
    return this.catalog.search(request.accountId, query);
  }
}

@Module({ imports: [AuthModule, DatabaseModule], controllers: [CatalogController], providers: [CatalogService] })
export class CatalogModule {}
