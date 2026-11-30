import { ApiProperty } from '@nestjs/swagger';
import { rewardIds, type RewardId } from './options.js';

export class MascotReward {
  @ApiProperty({ enum: rewardIds }) declare id: RewardId;
  @ApiProperty() declare name: string;
  @ApiProperty() declare level: number;
  @ApiProperty() declare unlocked: boolean;
}
