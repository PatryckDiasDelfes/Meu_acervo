import { ApiProperty } from '@nestjs/swagger';
import { IsBoolean } from 'class-validator';

export class Block {
  @ApiProperty() @IsBoolean() active!: boolean;
}
