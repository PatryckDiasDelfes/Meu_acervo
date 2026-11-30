import { ApiProperty } from '@nestjs/swagger';
import { EditorialFields } from './editorial-fields.dto.js';
import { IsUUID } from 'class-validator';

export class CorrectionInput extends EditorialFields {
  @ApiProperty({ format: 'uuid' }) @IsUUID() editionId!: string;
}
