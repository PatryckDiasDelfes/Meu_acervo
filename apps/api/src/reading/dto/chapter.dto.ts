import { ApiProperty } from '@nestjs/swagger';

export class Chapter {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare label: string;
  @ApiProperty({ type: Number, nullable: true }) declare pages: number | null;
  @ApiProperty() declare read: boolean;
}
