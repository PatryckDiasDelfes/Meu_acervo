import {
  BadRequestException, Body, ConflictException, Controller, ForbiddenException, Get, Injectable, Module,
  NotFoundException, Param, ParseUUIDPipe, Put, Query, Req, UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { Transform, Type } from 'class-transformer';
import { IsBoolean, IsIn, IsInt, IsNotEmpty, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';
import { type AccountRequest, AuthModule, SupabaseAuthGuard } from '../auth/auth.module.js';
import { Database, DatabaseModule } from '../database/database.module.js';

const visibility = ['private', 'community'] as const;
function trim({ value }: { value: unknown }) { return typeof value === 'string' ? value.trim() : value; }

class FeedQuery {
  @ApiPropertyOptional() @IsOptional() @Type(() => Number) @IsInt() @Min(0) @Max(2147483600) offset = 0;
}
class SocialFeedQuery extends FeedQuery {
  @ApiPropertyOptional({ enum: ['following'] })
  @IsOptional() @IsIn(['following']) scope?: 'following';
}
class CommentInput {
  @ApiProperty() @Transform(trim) @IsString() @IsNotEmpty() @MaxLength(1000) message!: string;
}
class Comment {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare author: string;
  @ApiProperty() declare message: string;
  @ApiProperty() declare own: boolean;
  @ApiProperty() declare createdAt: string;
}
class CommentsPage {
  @ApiProperty({ type: [Comment] }) declare items: Comment[];
  @ApiProperty({ type: Number, nullable: true }) declare nextOffset: number | null;
}
class Visibility {
  @ApiProperty({ enum: visibility }) @IsIn(visibility) visibility!: typeof visibility[number];
}
class PostInput extends Visibility {
  @ApiProperty() @Transform(trim) @IsString() @IsNotEmpty() @MaxLength(1800) caption!: string;
}
class Preferences {
  @ApiProperty() @Transform(trim) @IsString() @IsNotEmpty() @MaxLength(60) displayName!: string;
  @ApiProperty() @IsBoolean() automatic!: boolean;
}
class Block {
  @ApiProperty() @IsBoolean() active!: boolean;
}
class Report {
  @ApiProperty() @Transform(trim) @IsString() @IsNotEmpty() @MaxLength(500) reason!: string;
}
class Decision {
  @ApiProperty({ enum: ['dismissed','hidden'] }) @IsIn(['dismissed','hidden']) decision!: 'dismissed' | 'hidden';
}
class FeedActivity {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare authorId: string;
  @ApiProperty() declare author: string;
  @ApiProperty({ enum: ['manual','reading'] }) declare kind: string;
  @ApiProperty() declare caption: string;
  @ApiProperty({ enum: visibility }) declare visibility: string;
  @ApiProperty() declare own: boolean;
  @ApiProperty() declare liked: boolean;
  @ApiProperty() declare following: boolean;
  @ApiProperty() declare likeCount: number;
  @ApiProperty() declare commentCount: number;
  @ApiProperty() declare createdAt: string;
}
class Feed {
  @ApiProperty({ type: [FeedActivity] }) declare items: FeedActivity[];
  @ApiProperty({ type: Number, nullable: true }) declare nextOffset: number | null;
}
class QueueItem {
  @ApiProperty({ format: 'uuid' }) declare activityId: string;
  @ApiProperty({ format: 'uuid' }) declare reporterId: string;
  @ApiProperty() declare reason: string;
  @ApiProperty() declare caption: string;
  @ApiProperty() declare createdAt: string;
}

@Injectable()
class Social {
  constructor(private readonly database: Database) {}

  feed(owner: string, query: SocialFeedQuery): Promise<Feed> {
    return this.database.asUser(owner, async (db) => {
      const { rows } = await db.query<FeedActivity>(
        `select a.id,a.owner_id "authorId",coalesce(social.visible_display_name(a.owner_id,a.visibility),'Leitor') author,
           a.kind,a.caption,a.visibility,a.owner_id=$1 own,a.created_at "createdAt",
           exists(select 1 from social.likes l where l.activity_id=a.id and l.owner_id=$1) liked,
           f.followed_id is not null following,
           (select count(*)::float8 from social.likes l where l.activity_id=a.id) "likeCount",
           (select count(*)::float8 from social.comments c where c.activity_id=a.id) "commentCount"
         from social.activities a left join social.follows f on f.followed_id=a.owner_id
         where (not $3::boolean or f.followed_id is not null or a.owner_id=$1)
         order by a.created_at desc,a.id limit 31 offset $2`, [owner,query.offset,query.scope === 'following']);
      return { items: rows.slice(0,30), nextOffset: rows.length > 30 ? query.offset + 30 : null };
    });
  }

  comments(owner: string, post: string, offset: number): Promise<CommentsPage> {
    return this.database.asUser(owner, async (db) => {
      const activity = await db.query('select 1 from social.activities where id=$1',[post]);
      if (!activity.rowCount) throw new NotFoundException('Atividade indisponível.');
      const { rows } = await db.query<Comment>(
        `select c.id,coalesce(social.visible_display_name(c.owner_id,'community'),'Leitor') author,
           c.message,c.owner_id=$2 own,c.created_at "createdAt" from social.comments c
         where c.activity_id=$1 order by c.created_at desc,c.id limit 31 offset $3`,[post,owner,offset]);
      return { items: rows.slice(0,30), nextOffset: rows.length > 30 ? offset + 30 : null };
    });
  }

  addComment(owner: string, post: string, id: string, input: CommentInput) {
    return this.database.asUser(owner, async (db) => {
      const activity = await db.query('select 1 from social.activities where id=$1',[post]);
      if (!activity.rowCount) throw new NotFoundException('Atividade indisponível.');
      await db.query('insert into social.comments(id,activity_id,message) values($1,$2,$3) on conflict do nothing',
        [id,post,input.message]);
      const { rowCount } = await db.query(
        'select 1 from social.comments where id=$1 and activity_id=$2 and owner_id=$3 and message=$4',
        [id,post,owner,input.message]);
      if (!rowCount) throw new ConflictException('Identificador de comentário em uso.');
      return { id };
    });
  }

  removeComment(owner: string, post: string, id: string) {
    return this.database.asUser(owner, async (db) => {
      await db.query('delete from social.comments where id=$1 and activity_id=$2 and owner_id=$3',[id,post,owner]);
      return { removed: true };
    });
  }

  like(owner: string, post: string, active: boolean) {
    return this.database.asUser(owner, async (db) => {
      const activity = await db.query('select 1 from social.activities where id=$1',[post]);
      if (!activity.rowCount) throw new NotFoundException('Atividade indisponível.');
      await db.query(active
        ? 'insert into social.likes(activity_id) values($1) on conflict do nothing'
        : 'delete from social.likes where activity_id=$1', [post]);
      return { active };
    });
  }

  following(owner: string) {
    return this.database.asUser(owner, async (db) => (await db.query<{ id:string; name:string | null }>(
      `select followed_id id,social.visible_display_name(followed_id,'community') name
       from social.follows order by name nulls last,followed_id`,
    )).rows);
  }

  follow(owner: string, target: string, active: boolean) {
    if (owner.toLowerCase() === target.toLowerCase()) throw new BadRequestException('Escolha outra conta.');
    return this.database.asUser(owner, async (db) => {
      if (active) {
        const { rows: [account] } = await db.query<{ visible: boolean }>(
          "select loans.account_exists($1) and social.can_read_activity($1,'community') visible",[target]);
        if (!account.visible) throw new NotFoundException('Conta indisponível.');
        await db.query('insert into social.follows(followed_id) values($1) on conflict do nothing',[target]);
      } else {
        await db.query('delete from social.follows where followed_id=$1',[target]);
      }
      return { active };
    });
  }

  preferences(owner: string): Promise<Preferences> {
    return this.database.asUser(owner, async (db) => {
      const { rows: [prefs] } = await db.query<Preferences>(
        'select display_name "displayName",automatic from social.preferences');
      return prefs ?? { displayName: 'Leitor', automatic: false };
    });
  }

  savePreferences(owner: string, input: Preferences) {
    return this.database.asUser(owner, async (db) => {
      await db.query(`insert into social.preferences(display_name,automatic) values($1,$2)
        on conflict(owner_id) do update set display_name=excluded.display_name,automatic=excluded.automatic`,
        [input.displayName,input.automatic]);
      return input;
    });
  }

  publish(owner: string, id: string, input: PostInput) {
    return this.database.asUser(owner, async (db) => {
      await db.query(`insert into social.activities(id,kind,caption,visibility)
        values($1,'manual',$2,$3) on conflict do nothing`, [id,input.caption,input.visibility]);
      const { rows: [post] } = await db.query<{ caption: string; visibility: string }>(
        'select caption,visibility from social.activities where id=$1 and owner_id=$2 and kind=\'manual\'',
        [id,owner]);
      if (!post || post.caption !== input.caption || post.visibility !== input.visibility) {
        throw new ConflictException('Identificador de publicação em uso.');
      }
      return { id };
    });
  }

  changeVisibility(owner: string, id: string, input: Visibility) {
    return this.database.asUser(owner, async (db) => {
      const updated = await db.query('update social.activities set visibility=$2 where id=$1 and owner_id=$3',
        [id,input.visibility,owner]);
      if (!updated.rowCount) throw new NotFoundException('Atividade própria não encontrada.');
      return input;
    });
  }

  blocks(owner: string) {
    return this.database.asUser(owner, async (db) => (await db.query<{ id: string }>(
      'select blocked_id id from social.blocks order by blocked_id',
    )).rows.map(({id}) => id));
  }

  block(owner: string, id: string, input: Block) {
    if (owner.toLowerCase() === id.toLowerCase()) throw new BadRequestException('Você já controla sua própria atividade.');
    return this.database.asUser(owner, async (db) => {
      if (input.active) {
        const { rows: [account] } = await db.query<{ exists: boolean }>('select loans.account_exists($1) exists',[id]);
        if (!account.exists) throw new NotFoundException('Conta não encontrada.');
        await db.query('insert into social.blocks(blocked_id) values($1) on conflict do nothing',[id]);
      } else {
        await db.query('delete from social.blocks where blocked_id=$1',[id]);
      }
      return input;
    });
  }

  report(owner: string, id: string, input: Report) {
    return this.database.asUser(owner, async (db) => {
      const post = await db.query('select 1 from social.activities where id=$1 and owner_id<>$2',[id,owner]);
      if (!post.rowCount) throw new NotFoundException('Atividade não encontrada para denúncia.');
      await db.query('insert into social.reports(activity_id,reason) values($1,$2) on conflict do nothing',
        [id,input.reason]);
      return { received: true };
    });
  }

  queue(moderator: string): Promise<QueueItem[]> {
    return this.database.asUser(moderator, async (db) => (await db.query<QueueItem>(
      `select r.activity_id "activityId",r.owner_id "reporterId",r.reason,r.created_at "createdAt",a.caption
       from social.reports r join social.activities a on a.id=r.activity_id
       where r.state='pending' order by r.created_at,r.activity_id,r.owner_id limit 100`,
    )).rows, { socialModerator: true });
  }

  moderate(moderator: string, id: string, reporter: string, input: Decision) {
    return this.database.asUser(moderator, async (db) => {
      await db.query('select pg_advisory_xact_lock(hashtextextended($1,1240))',[id.toLowerCase()]);
      const { rows: [report] } = await db.query<{ state: string }>(
        'select state from social.reports where activity_id=$1 and owner_id=$2',[id,reporter]);
      if (!report) throw new NotFoundException('Denúncia não encontrada.');
      if (report.state !== 'pending') {
        if (report.state === input.decision) return input;
        throw new ConflictException('Esta denúncia já foi analisada.');
      }

      if (input.decision === 'hidden') {
        const hidden = await db.query('update social.activities set hidden_at=now() where id=$1',[id]);
        if (!hidden.rowCount) throw new NotFoundException('Atividade indisponível.');
      }
      await db.query(
        `update social.reports set state=$3,reviewer_id=$4,reviewed_at=now()
         where activity_id=$1 and state='pending' and ($3='hidden' or owner_id=$2)`,
        [id,reporter,input.decision,moderator]);
      return input;
    }, { socialModerator: true });
  }
}

@ApiTags('Social')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('social')
class SocialController {
  constructor(private readonly social: Social) {}
  @Get('feed') @ApiOkResponse({ type: Feed })
  feed(@Req() req: AccountRequest, @Query() query: SocialFeedQuery) {
    return this.social.feed(req.accountId,query);
  }
  @Get('posts/:id/comments') @ApiOkResponse({ type: CommentsPage })
  comments(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Query() page: FeedQuery) {
    return this.social.comments(req.accountId,id,page.offset);
  }
  @Put('posts/:id/comments/:comment')
  addComment(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,
    @Param('comment',ParseUUIDPipe) comment: string,@Body() input: CommentInput) {
    return this.social.addComment(req.accountId,id,comment,input);
  }
  @Put('posts/:id/comments/:comment/removal')
  removeComment(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,
    @Param('comment',ParseUUIDPipe) comment: string) {
    return this.social.removeComment(req.accountId,id,comment);
  }
  @Put('posts/:id/like')
  like(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: Block) {
    return this.social.like(req.accountId,id,input.active);
  }
  @Get('following')
  following(@Req() req: AccountRequest) { return this.social.following(req.accountId); }

  @Put('following/:id')
  follow(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: Block) {
    return this.social.follow(req.accountId,id,input.active);
  }
  @Get('preferences') @ApiOkResponse({ type: Preferences })
  preferences(@Req() req: AccountRequest) { return this.social.preferences(req.accountId); }
  @Put('preferences') @ApiOkResponse({ type: Preferences })
  save(@Req() req: AccountRequest,@Body() input: Preferences) { return this.social.savePreferences(req.accountId,input); }
  @Put('posts/:id')
  publish(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: PostInput) {
    return this.social.publish(req.accountId,id,input);
  }
  @Put('posts/:id/visibility')
  visibility(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: Visibility) {
    return this.social.changeVisibility(req.accountId,id,input);
  }
  @Get('blocks')
  blocks(@Req() req: AccountRequest) { return this.social.blocks(req.accountId); }
  @Put('blocks/:id')
  block(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: Block) {
    return this.social.block(req.accountId,id,input);
  }
  @Put('posts/:id/report')
  report(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: Report) {
    return this.social.report(req.accountId,id,input);
  }
  @Get('moderation') @ApiOkResponse({ type: [QueueItem] })
  queue(@Req() req: AccountRequest) {
    if (!req.socialModerator) throw new ForbiddenException('Acesso de moderação necessário.');
    return this.social.queue(req.accountId);
  }
  @Put('moderation/:id/:reporter')
  review(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,
    @Param('reporter',ParseUUIDPipe) reporter: string,@Body() input: Decision) {
    if (!req.socialModerator) throw new ForbiddenException('Acesso de moderação necessário.');
    return this.social.moderate(req.accountId,id,reporter,input);
  }
}

@Module({ imports: [AuthModule, DatabaseModule], providers: [Social], controllers: [SocialController] })
export class SocialModule {}
