import { ApiProperty } from '@nestjs/swagger';
import { Edition } from '../../catalog/dto/edition.dto.js';
import { categories, type Category } from '../../catalog/catalog.constants.js';

export class Submission {
  @ApiProperty({ format: 'uuid' }) declare workId: string;
  @ApiProperty() declare title: string;
  @ApiProperty({ enum: categories }) declare category: Category;
  @ApiProperty({ enum: ['pending','approved','rejected'] }) declare status: string;
  @ApiProperty({ type: [Edition] }) declare editions: Edition[];
}
