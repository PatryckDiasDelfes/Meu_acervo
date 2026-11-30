import { ApiProperty } from '@nestjs/swagger';

export class TransferResult {
  @ApiProperty() declare newItems: number;
  @ApiProperty() declare existingItems: number;
}
