import { ApiProperty } from '@nestjs/swagger';
import { IsBase64, MaxLength } from 'class-validator';
import { coverBodyCeiling } from '../../config/product.js';

export class CoverInput {
  @ApiProperty({ format: 'byte' })
  @IsBase64() @MaxLength(4 * Math.ceil(coverBodyCeiling / 3))
  data!: string;
}
