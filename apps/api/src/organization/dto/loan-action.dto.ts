import { ApiProperty } from '@nestjs/swagger';
import { IsIn } from 'class-validator';
import { loanActions } from './options.js';

export class LoanAction {
  @ApiProperty({ enum: loanActions }) @IsIn(loanActions) action!: typeof loanActions[number];
}
