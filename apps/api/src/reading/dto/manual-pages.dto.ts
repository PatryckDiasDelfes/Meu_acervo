import { ApiProperty } from '@nestjs/swagger';
import { IsBoolean, IsInt, IsOptional, Max, Min } from 'class-validator';
import { ReadingDay } from './reading-day.dto.js';

export class ManualPages extends ReadingDay {
  @IsOptional() @IsBoolean() dailyTotal?: boolean;
  @ApiProperty({ minimum: 0, maximum: 1000000 })
  @IsInt() @Min(0) @Max(1000000)
  pages!: number;
}
