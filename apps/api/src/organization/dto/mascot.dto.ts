import { ApiProperty } from '@nestjs/swagger';
import { MascotReward } from './mascot-reward.dto.js';
import { rewardIds, type RewardId } from './options.js';

export class Mascot {
  @ApiProperty() declare id: string;
  @ApiProperty() declare name: string;
  @ApiProperty() declare breed: string;
  @ApiProperty() declare coat: string;
  @ApiProperty() declare personality: string;
  @ApiProperty() declare xp: number;
  @ApiProperty() declare level: number;
  @ApiProperty() declare xpPerLevel: number;
  @ApiProperty({ enum: rewardIds, type: String, nullable: true }) declare equippedReward: RewardId | null;
  @ApiProperty({ type: [MascotReward] }) declare rewards: MascotReward[];
}
