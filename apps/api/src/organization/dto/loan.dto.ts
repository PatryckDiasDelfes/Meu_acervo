import { ApiProperty } from '@nestjs/swagger';

export class Loan {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare copyId: string;
  @ApiProperty() declare title: string;
  @ApiProperty() declare edition: string;
  @ApiProperty() declare state: string;
  @ApiProperty() declare isLender: boolean;
  @ApiProperty({ type: String, format: 'date-time', nullable: true }) declare dueAt: Date | null;
}
