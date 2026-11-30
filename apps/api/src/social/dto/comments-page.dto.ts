import { ApiProperty } from '@nestjs/swagger';
import { Comment } from './comment.dto.js';

export class CommentsPage {
  @ApiProperty({ type: [Comment] }) declare items: Comment[];
  @ApiProperty({ type: Number, nullable: true }) declare nextOffset: number | null;
}
