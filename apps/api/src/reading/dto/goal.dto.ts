import { ApiProperty } from '@nestjs/swagger';
import { IsInt, Max, Min } from 'class-validator';

export class Goal {
  @ApiProperty({ minimum: 0, maximum: 1000000 })
  @IsInt() @Min(0) @Max(1000000)
  pages!: number;
}
