import { ApiProperty } from '@nestjs/swagger';
import { EditorialFields } from './editorial-fields.dto.js';
import { IsUUID } from 'class-validator';

export class ManualEdition extends EditorialFields {
  @ApiProperty({ format: 'uuid' }) @IsUUID() editionId!: string;
}
