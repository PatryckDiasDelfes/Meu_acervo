import { ApiProperty } from '@nestjs/swagger';

export class Shelf {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare name: string;
}
