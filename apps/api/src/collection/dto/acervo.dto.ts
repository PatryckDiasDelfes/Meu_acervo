import { ApiProperty } from '@nestjs/swagger';

export class Acervo {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare name: string;
}
