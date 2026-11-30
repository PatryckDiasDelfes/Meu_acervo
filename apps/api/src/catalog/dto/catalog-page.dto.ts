import { ApiProperty } from '@nestjs/swagger';
import { Edition } from './edition.dto.js';

export class CatalogPage {
  @ApiProperty({ type: [Edition] }) declare items: Edition[];
  @ApiProperty({ type: Number, nullable: true }) declare nextOffset: number | null;
}
