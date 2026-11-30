import {
  BadRequestException, Body, ConflictException, Controller, Get, Injectable, Logger, Module,
  NotFoundException, type OnModuleDestroy, type OnModuleInit, Param, ParseUUIDPipe, Put, Req, UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import { IsIn, IsISO8601, IsNotEmpty, IsOptional, IsString, IsUUID, Matches, MaxLength, ValidateIf } from 'class-validator';
import type { PoolClient } from 'pg';
import { type AccountRequest, AuthModule, SupabaseAuthGuard } from '../auth/auth.module.js';
import { Database, DatabaseModule } from '../database/database.module.js';
import { productConfig } from '../config/product.js';

class ShelfInput {
  @ApiProperty() @Transform(({ value }) => typeof value === 'string' ? value.trim() : value)
  @IsString() @IsNotEmpty() @MaxLength(120) name!: string;
}
class Shelf {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare name: string;
}
class MoveInput {
  @ApiProperty({ format: 'uuid' }) @IsUUID() shelfId!: string;
  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  @ValidateIf((_, value: unknown) => value !== null) @IsUUID() expectedShelfId!: string | null;
}
class Location {
  @ApiProperty({ type: Shelf, nullable: true }) declare shelf: Shelf | null;
  @ApiProperty() declare loaned: boolean;
}
class LoanInput {
  @ApiProperty({ format: 'uuid' }) @IsUUID() borrowerId!: string;
  @ApiProperty({ format: 'uuid' }) @IsUUID() copyId!: string;
  @ApiPropertyOptional({ format: 'date-time' })
  @IsOptional() @IsISO8601({ strict: true, strictSeparator: true })
  @Matches(/(?:Z|[+-]\d{2}:\d{2})$/i)
  dueAt?: string;
}
const transitions = {
  received: { from: 'pending_receipt', to: 'borrowed', actor: 'borrower_id' },
  request_return: { from: 'borrowed', to: 'return_requested', actor: 'borrower_id' },
  confirm_return: { from: 'return_requested', to: 'returned', actor: 'owner_id' },
  request_cancellation: { from: 'pending_receipt', to: 'cancel_requested', actor: 'owner_id' },
  confirm_cancellation: { from: 'cancel_requested', to: 'cancelled', actor: 'borrower_id' },
} as const;
const actions = Object.keys(transitions);
class LoanAction {
  @ApiProperty({ enum: actions }) @IsIn(actions) action!: keyof typeof transitions;
}
class Loan {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare copyId: string;
  @ApiProperty() declare title: string;
  @ApiProperty() declare edition: string;
  @ApiProperty() declare state: string;
  @ApiProperty() declare isLender: boolean;
  @ApiProperty({ type: String, format: 'date-time', nullable: true }) declare dueAt: Date | null;
}
const rewardIds = ['bronze_paw','blue_scarf','golden_crown'] as const;
type RewardId = typeof rewardIds[number];

class MascotReward {
  @ApiProperty({ enum: rewardIds }) declare id: RewardId;
  @ApiProperty() declare name: string;
  @ApiProperty() declare level: number;
  @ApiProperty() declare unlocked: boolean;
}

class EquipReward {
  @ApiProperty({ enum: rewardIds, type: String, nullable: true })
  @ValidateIf((_,value: unknown) => value !== null) @IsIn(rewardIds)
  rewardId!: RewardId | null;
}

class Mascot {
  @ApiProperty() declare id: string;
  @ApiProperty() declare name: string;
  @ApiProperty() declare breed: string;
  @ApiProperty() declare coat: string;
  @ApiProperty() declare personality: string;
  @ApiProperty() declare xp: number;
  @ApiProperty() declare level: number;
  @ApiProperty() declare xpPerLevel: number;
  @ApiProperty({ enum: rewardIds, type: String, nullable: true }) declare equippedReward: RewardId | null;
  @ApiProperty({ type: [MascotReward] }) declare rewards: MascotReward[];
}

class LoanEvent {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare kind: string;
  @ApiProperty() declare title: string;
  @ApiProperty() declare read: boolean;
}

const loanView = `id, copy_id "copyId", title, edition, state, due_at "dueAt",
 owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid "isLender"`;

@Injectable()
class Organization {
  constructor(private readonly database: Database) {}

  private async ensureAcervo(db: PoolClient, acervo: string) {
    const own = await db.query('select id from collection.acervos where id=$1', [acervo]);
    if (!own.rowCount) throw new NotFoundException('Acervo não encontrado.');
  }

  private async lockCopy(db: PoolClient, copy: string) {
    await db.query('select pg_advisory_xact_lock(hashtextextended($1, 1879))', [copy.toLowerCase()]);
  }

  shelves(owner: string, acervo: string): Promise<Shelf[]> {
    return this.database.asUser(owner, async (db) => {
      await this.ensureAcervo(db, acervo);
      return (await db.query<Shelf>(
        'select id,name from collection.shelves where acervo_id=$1 order by name,id', [acervo],
      )).rows;
    });
  }

  createShelf(owner: string, acervo: string, id: string, name: string): Promise<Shelf> {
    return this.database.asUser(owner, async (db) => {
      await this.ensureAcervo(db, acervo);
      await db.query('insert into collection.shelves(id,acervo_id,name) values($1,$2,$3) on conflict do nothing',
        [id, acervo, name]);
      const { rows: [shelf] } = await db.query<Shelf>(
        'select id,name from collection.shelves where id=$1 and acervo_id=$2', [id, acervo]);
      if (!shelf || shelf.name !== name) throw new ConflictException('Identificador de estante em uso.');
      return shelf;
    });
  }

  private async readLocation(db: PoolClient, acervo: string, copy: string): Promise<Location> {
    const { rows: [location] } = await db.query<Location>(
      `select case when s.id is null then null else json_build_object('id',s.id,'name',s.name) end shelf,
         exists(select 1 from loans.loans l where l.copy_id=c.id and l.state not in ('returned','cancelled')) loaned
       from collection.copies c join collection.registrations r on r.id=c.registration_id
       left join collection.copy_locations m on m.copy_id=c.id
       left join collection.shelves s on s.id=m.shelf_id
       where c.id=$1 and r.acervo_id=$2`, [copy, acervo]);
    if (!location) throw new NotFoundException('Exemplar não encontrado neste acervo.');
    return location;
  }

  location(owner: string, acervo: string, copy: string) {
    return this.database.asUser(owner, (db) => this.readLocation(db, acervo, copy));
  }

  move(owner: string, acervo: string, copy: string, input: MoveInput): Promise<Location> {
    return this.database.asUser(owner, async (db) => {
      await this.lockCopy(db, copy);
      const location = await this.readLocation(db, acervo, copy);
      const destination = input.shelfId.toLowerCase();
      const current = location.shelf?.id ?? null;
      if (current === destination) return location;
      if (current !== (input.expectedShelfId?.toLowerCase() ?? null)) {
        throw new ConflictException('A localização mudou. Atualize antes de mover.');
      }
      if (location.loaned) throw new ConflictException('Exemplar indisponível durante o empréstimo.');
      const { rows: [shelf] } = await db.query<Shelf>(
        'select id,name from collection.shelves where id=$1 and acervo_id=$2', [destination, acervo]);
      if (!shelf) throw new NotFoundException('Estante não encontrada neste acervo.');
      await db.query(`insert into collection.copy_locations(copy_id,shelf_id) values($1,$2)
        on conflict(copy_id) do update set shelf_id=excluded.shelf_id`, [copy, destination]);
      return { shelf, loaned: false };
    });
  }

  listLoans(owner: string): Promise<Loan[]> {
    return this.database.asUser(owner, async (db) =>
      (await db.query<Loan>(`select ${loanView} from loans.loans order by changed_at desc,id`)).rows);
  }

  lend(owner: string, id: string, input: LoanInput): Promise<Loan> {
    return this.database.asUser(owner, async (db) => {
      const recipient = input.borrowerId.toLowerCase();
      if (owner.toLowerCase() === recipient) throw new BadRequestException('Escolha outra conta.');
      await this.lockCopy(db, input.copyId);
      const { rows: [copy] } = await db.query<{ title: string; edition: string }>(
        `select w.title,e.label edition from collection.copies c
          join collection.registrations r on r.id=c.registration_id
          join catalog.editions e on e.id=r.edition_id join catalog.works w on w.id=e.work_id
          where c.id=$1`, [input.copyId]);
      if (!copy) throw new NotFoundException('Exemplar não encontrado.');
      const { rows: [{ found }] } = await db.query<{ found: boolean }>(
        'select loans.account_exists($1) found', [recipient]);
      if (!found) throw new NotFoundException('Conta destinatária não encontrada.');
      const dueAt = input.dueAt ? new Date(input.dueAt) : null;
      const { rows: [existing] } = await db.query<Loan>(
        `select ${loanView} from loans.loans where id=$1 and borrower_id=$2 and copy_id=$3`,
        [id, recipient, input.copyId]);
      if (existing?.isLender) {
        if (existing.dueAt?.getTime() !== dueAt?.getTime()) {
          throw new ConflictException('O vencimento desse empréstimo já foi registrado.');
        }
        return existing;
      }
      if (dueAt && (!Number.isFinite(dueAt.getTime()) || dueAt.getTime() <= Date.now())) {
        throw new BadRequestException('Escolha um vencimento no futuro.');
      }
      const { rows: [loan] } = await db.query<Loan>(
        `insert into loans.loans(id,borrower_id,copy_id,title,edition,due_at)
          values($1,$2,$3,$4,$5,$6) on conflict do nothing returning ${loanView}`,
        [id, recipient, input.copyId, copy.title, copy.edition, dueAt]);
      if (!loan) throw new ConflictException('Já existe um empréstimo aberto para este exemplar.');
      return loan;
    });
  }

  transition(owner: string, id: string, action: LoanAction['action']): Promise<Loan> {
    return this.database.asUser(owner, async (db) => {
      const { from, to, actor } = transitions[action];
      const { rows: [loan] } = await db.query<Loan>(
        `update loans.loans set state=$2, changed_at=now()
          where id=$1 and state=$3 and ${actor}=$4 returning ${loanView}`, [id, to, from, owner]);
      if (loan) return loan;
      const { rows: [current] } = await db.query<Loan>(
        `select ${loanView} from loans.loans where id=$1 and ${actor}=$2`, [id, owner]);
      if (!current) throw new NotFoundException('Empréstimo não encontrado para esta ação.');
      if (current.state !== to) throw new ConflictException('O empréstimo já está em outra etapa.');
      return current;
    });
  }

  async inbox(owner: string): Promise<LoanEvent[]> {
    return this.database.asUser(owner, async (db) => (await db.query<LoanEvent>(
      'select id,kind,title,read_at is not null as read from notifications.loan_events order by created_at desc,id',
    )).rows);
  }

  async readEvent(owner: string, id: string) {
    return this.database.asUser(owner, async (db) => {
      const result = await db.query(
        'update notifications.loan_events set read_at=coalesce(read_at,now()) where id=$1', [id],
      );
      if (!result.rowCount) throw new NotFoundException('Notificação não encontrada.');
      return { read: true };
    });
  }

  private async mascotInTransaction(db: PoolClient): Promise<Mascot> {
    await db.query(`insert into gamification.account_mascots(mascot_id)
      select id from gamification.mascots where is_active and is_available_for_assignment
      order by random() limit 1 on conflict(owner_id) do nothing`);
    const config = productConfig();
    const { rows: [mascot] } = await db.query<Omit<Mascot,'rewards'>>(
      `select m.id,m.name,m.breed,m.coat,m.personality,t.chapters*$1::float8 xp,
         1+floor(t.chapters*$1::float8/$2::float8) level, $2::integer "xpPerLevel",
         a.equipped_reward "equippedReward"
       from gamification.account_mascots a cross join
       (select count(*)::float8 chapters from gamification.chapter_xp) t
       join gamification.mascots m on m.id=a.mascot_id`,[config.xpPerChapter,config.xpPerLevel]);
    if (!mascot) throw new NotFoundException('Nenhum mascote disponível.');

    const milestones = [
      { id: 'bronze_paw', name: 'Patinha de bronze', level: config.mascotBadgeLevel },
      { id: 'blue_scarf', name: 'Lenço azul', level: config.mascotScarfLevel },
      { id: 'golden_crown', name: 'Coroa dourada', level: config.mascotCrownLevel },
    ] as const;
    const rewards = milestones.map(reward => ({ ...reward, unlocked: mascot.level >= reward.level }));
    const equippedReward = rewards.some(reward => reward.id === mascot.equippedReward && reward.unlocked)
      ? mascot.equippedReward : null;
    return { ...mascot, rewards, equippedReward };
  }

  mascot(owner: string): Promise<Mascot> {
    return this.database.asUser(owner, (db) => this.mascotInTransaction(db));
  }

  equip(owner: string, reward: RewardId | null): Promise<Mascot> {
    return this.database.asUser(owner, async (db) => {
      const mascot = await this.mascotInTransaction(db);
      if (reward !== null && !mascot.rewards.some(item => item.id === reward && item.unlocked)) {
        throw new ConflictException('Esta recompensa ainda está bloqueada.');
      }
      await db.query('update gamification.account_mascots set equipped_reward=$1',[reward]);
      return { ...mascot, equippedReward: reward };
    });
  }

}

@Injectable()
class LoanReminderWorker implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(LoanReminderWorker.name);
  private timer?: NodeJS.Timeout;
  private active = false;
  private pending?: Promise<void>;

  constructor(private readonly database: Database) {}

  onModuleInit() {
    if (!process.env.DATABASE_URL) return;
    this.active = true;
    this.poll();
    this.timer = setInterval(() => this.poll(), 60_000);
    this.timer.unref();
  }

  async onModuleDestroy() {
    this.active = false;
    if (this.timer) clearInterval(this.timer);
    await this.pending;
  }

  private poll() {
    if (!this.active || this.pending) return;
    this.pending = this.database.asUser('00000000-0000-0000-0000-000000000000', async db => {
      await db.query('select notifications.enqueue_overdue_loan_events($1)',
        [productConfig().loanReminderDelayHours]);
    }).catch(() => {
      this.logger.warn('Falha ao processar lembretes de empréstimo.');
    }).finally(() => {
      this.pending = undefined;
    });
  }
}

@ApiTags('Estantes')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('collection/acervos/:acervo')
class ShelvesController {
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
class LoansController {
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
class MascotController {
  constructor(private readonly organization: Organization) {}
  @Put() @ApiOkResponse({ type: Mascot })
  mascot(@Req() req: AccountRequest) { return this.organization.mascot(req.accountId); }
  @Put('equipment') @ApiOkResponse({ type: Mascot })
  equip(@Req() req: AccountRequest,@Body() input: EquipReward) {
    return this.organization.equip(req.accountId,input.rewardId);
  }
}

@Module({ imports: [AuthModule, DatabaseModule], providers: [Organization, LoanReminderWorker],
  controllers: [ShelvesController, LoansController, MascotController] })
export class OrganizationModule {}
