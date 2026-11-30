import { ApiProperty } from '@nestjs/swagger';
import { EditorialFields } from './editorial-fields.dto.js';

export class Correction {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare editionId: string;
  @ApiProperty({ type: EditorialFields }) declare previous: EditorialFields;
  @ApiProperty({ type: EditorialFields }) declare proposed: EditorialFields;
  @ApiProperty() declare status: string;
}
