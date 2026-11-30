import { ApiProperty } from '@nestjs/swagger';
import { IsNotEmpty, IsString, MaxLength } from 'class-validator';
import { Transform } from 'class-transformer';
import { Visibility } from './visibility.dto.js';
import { trim } from './trim.js';

export class PostInput extends Visibility {
  @ApiProperty() @Transform(trim) @IsString() @IsNotEmpty() @MaxLength(1800) caption!: string;
}
