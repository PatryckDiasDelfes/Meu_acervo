import { ApiProperty } from '@nestjs/swagger';

export class LoanEvent {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare kind: string;
  @ApiProperty() declare title: string;
  @ApiProperty() declare read: boolean;
}
