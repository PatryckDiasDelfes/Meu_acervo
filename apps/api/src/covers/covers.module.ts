import {
  BadRequestException, Body, Controller, Get, Header, Injectable, Module, NotFoundException,
  Param, ParseUUIDPipe, Put, Req, ServiceUnavailableException, StreamableFile, UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiProperty, ApiTags } from '@nestjs/swagger';
import { IsBase64, MaxLength } from 'class-validator';
import { randomUUID } from 'node:crypto';
import { mkdir, opendir, readFile, rename, rm, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';
import sharp from 'sharp';
import { type AccountRequest, AuthModule, SupabaseAuthGuard } from '../auth/auth.module.js';
import { Database, DatabaseModule } from '../database/database.module.js';
import { coverBodyCeiling, productConfig } from '../config/product.js';

const bucket = 'meu-acervo-covers';

class CoverInput {
  @ApiProperty({ format: 'byte' })
  @IsBase64() @MaxLength(4 * Math.ceil(coverBodyCeiling / 3))
  data!: string;
}

@Injectable()
export class Covers {
  constructor(private readonly database: Database) {}

  private async key(owner: string, edition: string): Promise<string> {
    return this.database.asUser(owner, async (db) => {
      const { rowCount } = await db.query('select 1 from catalog.editions where id=$1',[edition]);
      if (!rowCount) throw new NotFoundException('Edição indisponível.');
      return `${owner.toLowerCase()}/${edition.toLowerCase()}.webp`;
    });
  }

  private async storage(method: 'GET' | 'POST', key: string, body?: Buffer): Promise<Response> {
    const secret = process.env.SUPABASE_STORAGE_SERVICE_ROLE_KEY;
    const url = process.env.SUPABASE_URL?.replace(/\/$/, '');
    if (!secret || !url) throw new ServiceUnavailableException('Armazenamento de capas indisponível.');
    const route = method === 'GET' ? 'object/authenticated' : 'object';
    try {
      return await fetch(`${url}/storage/v1/${route}/${bucket}/${key}`, {
        method,
        headers: {
          apikey: secret,
          Authorization: `Bearer ${secret}`,
          ...(body ? { 'Content-Type': 'image/webp', 'x-upsert': 'true' } : {}),
        },
        body: body ? Uint8Array.from(body) : undefined,
        signal: AbortSignal.timeout(10000),
      });
    } catch {
      throw new ServiceUnavailableException('Não foi possível acessar o armazenamento.');
    }
  }

  async get(owner: string, edition: string): Promise<Buffer> {
    return this.readKey(await this.key(owner,edition));
  }

  private async readKey(key: string): Promise<Buffer> {
    const directory = process.env.COVERS_DIRECTORY;
    if (directory) {
      try {
        return await readFile(join(directory,key));
      } catch (error) {
        if ((error as NodeJS.ErrnoException).code === 'ENOENT') {
          throw new NotFoundException('Esta edição ainda não tem uma capa privada.');
        }
        throw new ServiceUnavailableException('Não foi possível ler a capa.');
      }
    }
    const response = await this.storage('GET',key);
    if (response.status === 404 || response.status === 400) {
      const details = await response.json().catch(() => null) as { statusCode?: string; error?: string } | null;
      if (response.status === 404 || details?.statusCode === '404' || details?.error === 'not_found') {
        throw new NotFoundException('Esta edição ainda não tem uma capa privada.');
      }
    }
    if (!response.ok) throw new ServiceUnavailableException('Não foi possível ler a capa.');
    return Buffer.from(await response.arrayBuffer());
  }

  async *accountImages(owner: string): AsyncGenerator<{name: string; bytes: Buffer}> {
    const prefix = owner.toLowerCase();
    const directory = process.env.COVERS_DIRECTORY;
    const validName = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\.webp$/;
    if (directory) {
      const entries = await opendir(join(directory,prefix)).catch(error => {
        if (error.code === 'ENOENT') return null;
        throw error;
      });
      if (!entries) return;
      for await (const entry of entries) {
        if (entry.isFile() && validName.test(entry.name)) {
          yield {name:entry.name, bytes:await this.readKey(`${prefix}/${entry.name}`)};
        }
      }
      return;
    }
    const secret = process.env.SUPABASE_STORAGE_SERVICE_ROLE_KEY;
    const url = process.env.SUPABASE_URL?.replace(/\/$/, '');
    if (!secret || !url) throw new ServiceUnavailableException('Armazenamento de capas indisponível.');
    const limit = 100;
    for (let offset = 0; ; offset += limit) {
      const response = await fetch(`${url}/storage/v1/object/list/${bucket}`, {
        method:'POST',
        headers:{apikey:secret, Authorization:`Bearer ${secret}`, 'Content-Type':'application/json'},
        body:JSON.stringify({prefix,limit,offset,sortBy:{column:'name',order:'asc'}}),
        signal:AbortSignal.timeout(10000),
      }).catch(() => null);
      if (!response?.ok) throw new ServiceUnavailableException('Não foi possível listar as capas privadas.');
      const files = await response.json() as {name:string}[];
      for (const file of files) {
        if (validName.test(file.name)) {
          yield {name:file.name, bytes:await this.readKey(`${prefix}/${file.name}`)};
        }
      }
      if (files.length < limit) return;
    }
  }

  async eraseAccount(owner: string): Promise<void> {
    const prefix = owner.toLowerCase();
    const directory = process.env.COVERS_DIRECTORY;
    if (directory) {
      await rm(join(directory,prefix),{recursive:true,force:true});
      return;
    }
    const secret = process.env.SUPABASE_STORAGE_SERVICE_ROLE_KEY;
    const url = process.env.SUPABASE_URL?.replace(/\/$/, '');
    if (!secret || !url) throw new ServiceUnavailableException('Armazenamento de capas indisponível.');
    const headers = { apikey:secret, Authorization:`Bearer ${secret}`, 'Content-Type':'application/json' };
    try {
      for (;;) {
        const list = await fetch(`${url}/storage/v1/object/list/${bucket}`, {
          method:'POST', headers, body:JSON.stringify({prefix,limit:100}), signal:AbortSignal.timeout(10000),
        });
        if (!list.ok) throw new Error('List failed');
        const files = await list.json() as {name:string}[];
        if (!files.length) return;
        const response = await fetch(`${url}/storage/v1/object/${bucket}`, {
          method:'DELETE', headers,
          body:JSON.stringify({prefixes:files.map(file => `${prefix}/${file.name}`)}),
          signal:AbortSignal.timeout(10000),
        });
        if (!response.ok) throw new Error('Delete failed');
      }
    } catch {
      throw new ServiceUnavailableException('Não foi possível excluir as capas privadas.');
    }
  }

  async save(owner: string, edition: string, input: CoverInput): Promise<{ saved: boolean }> {
    const source = Buffer.from(input.data,'base64');
    if (!source.length || source.length > productConfig().coverMaxBytes) {
      throw new BadRequestException('A imagem excede o limite de tamanho configurado para capas.');
    }
    let image: Buffer;
    try {
      const pipeline = sharp(source, { limitInputPixels: 24000000, failOn: 'error' });
      const { format } = await pipeline.metadata();
      if (format !== 'jpeg' && format !== 'png' && format !== 'webp') {
        throw new Error('Unsupported format');
      }
      image = await pipeline.autoOrient().resize(900,1250,{fit:'inside',withoutEnlargement:true})
        .webp({quality:82}).toBuffer();
    } catch {
      throw new BadRequestException('Escolha uma imagem JPG, PNG ou WebP válida com até 24 megapixels.');
    }

    return this.database.asUser(owner, async db => {
      const { rowCount } = await db.query('select 1 from catalog.editions where id=$1',[edition]);
      if (!rowCount) throw new NotFoundException('Edição indisponível.');
      const key = `${owner.toLowerCase()}/${edition.toLowerCase()}.webp`;
      const directory = process.env.COVERS_DIRECTORY;
      if (directory) {
        const destination = join(directory,key);
        const temporary = destination + '.' + randomUUID();
        try {
          await mkdir(dirname(destination),{recursive:true,mode:0o700});
          await writeFile(temporary,image,{mode:0o600,flag:'wx'});
          await rename(temporary,destination);
        } catch {
          throw new ServiceUnavailableException('Não foi possível salvar a capa.');
        } finally {
          await rm(temporary,{force:true}).catch(() => undefined);
        }
      } else {
        const response = await this.storage('POST',key,image);
        if (!response.ok) throw new ServiceUnavailableException('Não foi possível salvar a capa.');
      }
      return { saved: true };
    });
  }
}

@ApiTags('Capas privadas')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('catalog/editions/:edition/cover')
class CoversController {
  constructor(private readonly covers: Covers) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse({ schema:{ type:'string',format:'binary' } })
  async get(@Req() req: AccountRequest,@Param('edition',ParseUUIDPipe) edition: string) {
    return new StreamableFile(await this.covers.get(req.accountId,edition),{type:'image/webp'});
  }

  @Put()
  save(@Req() req: AccountRequest,@Param('edition',ParseUUIDPipe) edition: string,@Body() input: CoverInput) {
    return this.covers.save(req.accountId,edition,input);
  }
}

@ApiTags('Capas privadas')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('catalog/covers')
class CoverSettingsController {
  @Get('settings')
  settings() { return { maxBytes: productConfig().coverMaxBytes }; }
}

@Module({imports:[AuthModule,DatabaseModule],providers:[Covers],controllers:[CoversController,CoverSettingsController],exports:[Covers]})
export class CoversModule {}
