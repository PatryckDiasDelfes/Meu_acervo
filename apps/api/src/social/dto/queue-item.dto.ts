import { ApiProperty } from '@nestjs/swagger';

export class QueueItem {
  @ApiProperty({ format: 'uuid' }) declare activityId: string;
  @ApiProperty({ format: 'uuid' }) declare reporterId: string;
  @ApiProperty() declare reason: string;
  @ApiProperty() declare caption: string;
  @ApiProperty() declare createdAt: string;
}
