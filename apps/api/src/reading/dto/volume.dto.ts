import { ApiProperty } from '@nestjs/swagger';

export class Volume {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare label: string;
  @ApiProperty() declare edition: string;
  @ApiProperty() declare completed: boolean;
}
