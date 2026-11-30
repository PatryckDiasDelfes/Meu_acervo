import { AuthModule } from '../auth/auth.module.js';
import { DatabaseModule } from '../database/database.module.js';
import { Module } from '@nestjs/common';
import { Social } from './social.service.js';
import { SocialController } from './social.controller.js';

@Module({ imports: [AuthModule, DatabaseModule], providers: [Social], controllers: [SocialController] })
export class SocialModule {}
