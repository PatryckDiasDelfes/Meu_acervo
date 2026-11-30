import { ApiProperty } from '@nestjs/swagger';
import { IsInt, Max, Min } from 'class-validator';

export class GrantDuration {
  @ApiProperty({ minimum: 0, maximum: 365, description: 'Use zero para revogar a concessão manual.' })
  @IsInt() @Min(0) @Max(365) days!: number;
}
