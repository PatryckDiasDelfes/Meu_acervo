import { ApiProperty } from '@nestjs/swagger';
import { type FrequencyUnit } from '../mercado-pago.service.js';

export class BillingStatus {
  @ApiProperty() declare premium: boolean;
  @ApiProperty({ type: String, nullable: true }) declare validUntil: string | null;
  @ApiProperty({ type: String, nullable: true }) declare subscription: string | null;
  @ApiProperty() declare checkoutEnabled: boolean;
  @ApiProperty({ type: Number, nullable: true }) declare amountCents: number | null;
  @ApiProperty({ type: Number, nullable: true }) declare frequency: number | null;
  @ApiProperty({ type: String, nullable: true }) declare frequencyUnit: FrequencyUnit | null;
  @ApiProperty() declare testMode: boolean;
}
