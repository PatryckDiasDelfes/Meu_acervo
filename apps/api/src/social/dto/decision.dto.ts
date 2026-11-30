import { ApiProperty } from '@nestjs/swagger';
import { IsIn } from 'class-validator';

export class Decision {
  @ApiProperty({ enum: ['dismissed','hidden'] }) @IsIn(['dismissed','hidden']) decision!: 'dismissed' | 'hidden';
}
