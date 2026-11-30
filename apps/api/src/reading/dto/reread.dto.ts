import { IsBoolean } from 'class-validator';
import { ReadingDay } from './reading-day.dto.js';

export class Reread extends ReadingDay {
  @IsBoolean() recorded!: boolean;
}
