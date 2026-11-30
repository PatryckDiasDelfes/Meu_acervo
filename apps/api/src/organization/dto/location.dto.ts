import { ApiProperty } from '@nestjs/swagger';
import { Shelf } from './shelf.dto.js';

export class Location {
  @ApiProperty({ type: Shelf, nullable: true }) declare shelf: Shelf | null;
  @ApiProperty() declare loaned: boolean;
}
