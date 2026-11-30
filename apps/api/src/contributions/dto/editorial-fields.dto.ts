import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsNotEmpty, IsOptional, IsString, MaxLength } from 'class-validator';
import { Transform } from 'class-transformer';
import { categories, type Category } from '../../catalog/catalog.constants.js';
import { clean } from './clean.js';

export class EditorialFields {
  @ApiProperty() @Transform(clean) @IsString() @IsNotEmpty() @MaxLength(250) title!: string;
  @ApiProperty({ enum: categories }) @IsIn(categories) category!: Category;
  @ApiProperty() @Transform(clean) @IsString() @IsNotEmpty() @MaxLength(120) label!: string;
  @ApiPropertyOptional() @Transform(clean) @IsOptional() @IsString() @MaxLength(160) publisher?: string;
  @ApiPropertyOptional() @Transform(clean) @IsOptional() @IsString() @MaxLength(32) isbn?: string;
}
