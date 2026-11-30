import { ApiProperty } from '@nestjs/swagger';

export class PageTotals {
  @ApiProperty() declare catalogued: number;
  @ApiProperty() declare automatic: number;
  @ApiProperty() declare manual: number;
  @ApiProperty() declare today: number;
  @ApiProperty() declare manualToday: number;
  @ApiProperty() declare dailyTotal: boolean;
  @ApiProperty() declare automaticToday: number;
  @ApiProperty() declare rereadToday: number;
  @ApiProperty() declare history: { day: string; pages: number }[];
  @ApiProperty({ type: Number, nullable: true }) declare goal: number | null;
}
