import { ApiProperty } from '@nestjs/swagger';
import { IsUUID, ValidateIf } from 'class-validator';

export class MoveInput {
  @ApiProperty({ format: 'uuid' }) @IsUUID() shelfId!: string;
  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  @ValidateIf((_, value: unknown) => value !== null) @IsUUID() expectedShelfId!: string | null;
}
