import { ApiProperty } from '@nestjs/swagger';
import { Chapter } from './chapter.dto.js';
import { Volume } from './volume.dto.js';

export class Progress {
  @ApiProperty({ type: [Chapter] }) declare chapters: Chapter[];
  @ApiProperty({ type: [Volume] }) declare volumes: Volume[];
}
