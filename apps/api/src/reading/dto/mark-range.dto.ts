import { ApiProperty } from '@nestjs/swagger';
import { IsUUID } from 'class-validator';
import { MarkVolume } from './mark-volume.dto.js';

export class MarkRange extends MarkVolume {
  @ApiProperty({ format: 'uuid' }) @IsUUID() firstChapterId!: string;
  @ApiProperty({ format: 'uuid' }) @IsUUID() lastChapterId!: string;
}
