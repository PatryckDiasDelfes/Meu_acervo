import { ApiProperty } from '@nestjs/swagger';
import { Copy } from './copy.dto.js';

export class CopiesPage {
  @ApiProperty({ type: [Copy] }) declare items: Copy[];
  @ApiProperty({ type: Number, nullable: true }) declare nextOffset: number | null;
}
