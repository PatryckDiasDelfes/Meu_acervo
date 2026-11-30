import { ApiProperty } from '@nestjs/swagger';
import { IsIn } from 'class-validator';
import { visibility } from './visibility-values.js';

export class Visibility {
  @ApiProperty({ enum: visibility }) @IsIn(visibility) visibility!: typeof visibility[number];
}
