import { ApiPropertyOptional } from '@nestjs/swagger';
import { FeedQuery } from './feed-query.dto.js';
import { IsIn, IsOptional } from 'class-validator';

export class SocialFeedQuery extends FeedQuery {
  @ApiPropertyOptional({ enum: ['following'] })
  @IsOptional() @IsIn(['following']) scope?: 'following';
}
