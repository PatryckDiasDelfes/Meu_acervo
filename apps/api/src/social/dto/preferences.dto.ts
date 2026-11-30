import { ApiProperty } from '@nestjs/swagger';
import { IsBoolean, IsNotEmpty, IsString, MaxLength } from 'class-validator';
import { Transform } from 'class-transformer';
import { trim } from './trim.js';

export class Preferences {
  @ApiProperty() @Transform(trim) @IsString() @IsNotEmpty() @MaxLength(60) displayName!: string;
  @ApiProperty() @IsBoolean() automatic!: boolean;
}
