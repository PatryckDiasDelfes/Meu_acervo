import { ApiProperty } from '@nestjs/swagger';
import { ArrayMaxSize, Equals, IsArray, IsOptional, IsString, ValidateNested } from 'class-validator';
import { TransferItem } from './transfer-item.dto.js';
import { Type } from 'class-transformer';

export class TransferFile {
  @ApiProperty({ enum: [1] }) @Equals(1) version!: number;
  @ApiProperty({ required: false }) @IsOptional() @IsString() acervo?: string;
  @ApiProperty({ type: [TransferItem], maxItems: 10000 })
  @IsArray() @ArrayMaxSize(10000) @ValidateNested({ each: true }) @Type(() => TransferItem)
  items!: TransferItem[];
}
