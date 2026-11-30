import { ApiProperty } from '@nestjs/swagger';

export class Comment {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare author: string;
  @ApiProperty() declare message: string;
  @ApiProperty() declare own: boolean;
  @ApiProperty() declare createdAt: string;
}
