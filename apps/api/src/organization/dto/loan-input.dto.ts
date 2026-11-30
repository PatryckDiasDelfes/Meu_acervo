import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsISO8601, IsOptional, IsUUID, Matches } from 'class-validator';

export class LoanInput {
  @ApiProperty({ format: 'uuid' }) @IsUUID() borrowerId!: string;
  @ApiProperty({ format: 'uuid' }) @IsUUID() copyId!: string;
  @ApiPropertyOptional({ format: 'date-time' })
  @IsOptional() @IsISO8601({ strict: true, strictSeparator: true })
  @Matches(/(?:Z|[+-]\d{2}:\d{2})$/i)
  dueAt?: string;
}
