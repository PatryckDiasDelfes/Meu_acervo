import { ApiProperty } from '@nestjs/swagger';
import { IsBoolean } from 'class-validator';
import { ReadingDay } from './reading-day.dto.js';

export class MarkVolume extends ReadingDay {
  @ApiProperty() @IsBoolean() read!: boolean;
}
