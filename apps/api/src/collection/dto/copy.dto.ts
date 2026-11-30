import { ApiProperty } from '@nestjs/swagger';
import { Edition } from '../../catalog/dto/edition.dto.js';

export class Copy {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare registrationId: string;
  @ApiProperty() declare ordinal: number;
  @ApiProperty() declare quantity: number;
  @ApiProperty({ type: Edition }) declare edition: Edition;
}
