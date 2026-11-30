import { BadRequestException, ConflictException, Injectable, StreamableFile } from '@nestjs/common';
import { Covers } from '../covers/covers.service.js';
import { Database } from '../database/database.module.js';
import { DeletionConfirmation } from './dto/deletion-confirmation.dto.js';
import { Readable } from 'node:stream';
import { ZipFile } from 'yazl';
import { createReadStream, createWriteStream } from 'node:fs';
import { finished, pipeline } from 'node:stream/promises';
import { join } from 'node:path';
import { mkdtemp, rm, stat } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { type AccountRequest } from '../auth/auth.module.js';
import { type PoolClient } from 'pg';

@Injectable()
export class AccountService {
  constructor(private readonly database: Database, private readonly covers: Covers) {}

  erase(req: AccountRequest, input: DeletionConfirmation) {
    if (input.confirmation !== 'EXCLUIR') throw new BadRequestException('Confirme a exclusão da conta.');
    return this.database.asUser(req.accountId, async db => {
      const { rowCount } = await db.query(
        "select 1 from system.mp_subscriptions where status not in ('cancelled','failed')",
      );
      if (rowCount) throw new ConflictException('Cancele a renovação do Premium antes de excluir sua conta.');
      const { rowCount: activeLoans } = await db.query(
        "select 1 from loans.loans where owner_id=$1 and state not in ('returned','cancelled') limit 1",
        [req.accountId],
      );
      if (activeLoans) {
        throw new ConflictException('Existem empréstimos ativos. Resolva-os antes de excluir a conta.');
      }
      await this.covers.eraseAccount(req.accountId);
      await db.query('select system.erase_current_account()');
      return { deleted: true };
    });
  }

  export(req: AccountRequest) {
    return this.database.asUser(req.accountId, db => this.exportData(db, req));
  }

  async exportArchive(req: AccountRequest) {
    const directory = await mkdtemp(join(tmpdir(),'meu-acervo-export-'));
    const file = join(directory,'export.zip');
    const cleanup = () => rm(directory,{recursive:true,force:true});
    try {
      await this.database.asUser(req.accountId, async db => {
        const data = await this.exportData(db,req);
        const archive = new ZipFile();
        const destination = createWriteStream(file,{mode:0o600});
        const completion = pipeline(archive.outputStream,destination);
        void completion.catch(() => undefined);
        try {
          archive.addBuffer(Buffer.from(JSON.stringify({...data,email:req.email},null,2)),
            'dados-da-conta.json');
          for await (const {name,bytes} of this.covers.accountImages(req.accountId)) {
            const cover = Readable.from([bytes]);
            archive.addReadStream(cover,`capas/${name}`,{compress:false});
            await Promise.race([finished(cover,{cleanup:true}),completion]);
          }
          archive.end();
          await completion;
        } catch (error) {
          destination.destroy();
          await completion.catch(() => undefined);
          throw error;
        }
      });
      const { size } = await stat(file);
      const stream = createReadStream(file);
      stream.once('close', () => void cleanup().catch(() => undefined));
      return new StreamableFile(stream,{
        type:'application/zip', length:size, disposition:'attachment; filename="meu-acervo-dados-da-conta.zip"',
      });
    } catch (error) {
      await cleanup().catch(() => undefined);
      throw error;
    }
  }

  private async exportData(db: PoolClient, req: AccountRequest) {
    const { rows: [row] } = await db.query(`
      select jsonb_build_object(
        'acervos', (select coalesce(jsonb_agg(a), '[]') from collection.acervos a),
        'registrations', (select coalesce(jsonb_agg(r), '[]') from collection.registrations r),
        'copies', (select coalesce(jsonb_agg(c), '[]') from collection.copies c),
        'shelves', (select coalesce(jsonb_agg(s), '[]') from collection.shelves s),
        'locations', (select coalesce(jsonb_agg(l), '[]') from collection.copy_locations l),
        'chapterMarks', (select coalesce(jsonb_agg(m), '[]') from reading.chapter_marks m),
        'manualPages', (select coalesce(jsonb_agg(p), '[]') from reading.manual_pages p),
        'goals', (select coalesce(jsonb_agg(g), '[]') from reading.goals g),
        'mascot', (select to_jsonb(m) from gamification.account_mascots m),
        'profile', (select to_jsonb(p) - 'owner_id' from social.preferences p),
        'posts', (select coalesce(jsonb_agg(to_jsonb(a) - 'owner_id'), '[]')
          from social.activities a where a.owner_id=$1),
        'comments', (select coalesce(jsonb_agg(to_jsonb(c) - 'owner_id'), '[]')
          from social.comments c where c.owner_id=$1),
        'likes', (select coalesce(jsonb_agg(l.activity_id), '[]')
          from social.likes l where l.owner_id=$1),
        'rereads', (select coalesce(jsonb_agg(r), '[]') from reading.rereads r),
        'loans', (select coalesce(jsonb_agg(jsonb_build_object(
            'id', l.id, 'role', case when l.owner_id=$1 then 'lender' else 'borrower' end,
            'copyId', case when l.owner_id=$1 then l.copy_id end,
            'title', l.title, 'edition', l.edition, 'state', l.state,
            'dueAt', l.due_at, 'changedAt', l.changed_at
          ) order by l.changed_at desc,l.id), '[]') from loans.loans l
          where $1 in (l.owner_id,l.borrower_id))
      ) as data`, [req.accountId]);
    return { version: 1, accountId: req.accountId, data: row.data };
  }
}
