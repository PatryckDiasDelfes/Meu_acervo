import { ApiProperty } from '@nestjs/swagger';
import { IsNotEmpty, IsString, MaxLength } from 'class-validator';
import { Transform } from 'class-transformer';
import { trim } from './trim.js';

export class CommentInput {
  @ApiProperty() @Transform(trim) @IsString() @IsNotEmpty() @MaxLength(1000) message!: string;
}
