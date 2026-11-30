import { ApiProperty } from '@nestjs/swagger';
import { IsIn, ValidateIf } from 'class-validator';
import { rewardIds, type RewardId } from './options.js';

export class EquipReward {
  @ApiProperty({ enum: rewardIds, type: String, nullable: true })
  @ValidateIf((_,value: unknown) => value !== null) @IsIn(rewardIds)
  rewardId!: RewardId | null;
}
