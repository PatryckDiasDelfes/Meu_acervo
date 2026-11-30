import { ApiProperty } from '@nestjs/swagger';
import { FeedActivity } from './feed-activity.dto.js';

export class Feed {
  @ApiProperty({ type: [FeedActivity] }) declare items: FeedActivity[];
  @ApiProperty({ type: Number, nullable: true }) declare nextOffset: number | null;
}
