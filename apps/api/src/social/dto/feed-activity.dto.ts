import { ApiProperty } from '@nestjs/swagger';
import { visibility } from './visibility-values.js';

export class FeedActivity {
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
