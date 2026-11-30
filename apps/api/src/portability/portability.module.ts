import { AuthModule } from '../auth/auth.module.js';
import { DatabaseModule } from '../database/database.module.js';
import { Module } from '@nestjs/common';
import { Portability } from './portability.service.js';
import { PortabilityController } from './portability.controller.js';

@Module({ imports: [AuthModule, DatabaseModule], providers: [Portability], controllers: [PortabilityController] })
export class PortabilityModule {}
