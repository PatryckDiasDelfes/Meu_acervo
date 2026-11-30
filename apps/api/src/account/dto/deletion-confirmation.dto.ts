import { ApiProperty } from '@nestjs/swagger';
import { Equals } from 'class-validator';

export class DeletionConfirmation {
  @ApiProperty({ enum: ['EXCLUIR'] })
  @Equals('EXCLUIR')
  confirmation!: 'EXCLUIR';
}
