import 'reflect-metadata';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { AppModule } from './app.module.js';
import { productConfig } from './config/product.js';

export async function createApplication(logging = true): Promise<INestApplication> {
  productConfig();
  const app = await NestFactory.create<NestExpressApplication>(AppModule, { logger: logging ? undefined : false });
  configureApplication(app);
  return app;
}

export function configureApplication(app: NestExpressApplication): void {
  app.useBodyParser('json', { limit: '8mb' });
  app.useGlobalPipes(new ValidationPipe({ transform: true, whitelist: true, forbidNonWhitelisted: true }));
  const origins = process.env.CLIENT_ORIGINS?.split(',').map((value) => value.trim()).filter(Boolean);
  if (origins?.length) {
    app.enableCors({ origin: origins });
  }
}

export function createOpenApiDocument(app: INestApplication) {
  const configuration = new DocumentBuilder()
    .setTitle('Meu Acervo API')
    .setVersion('0.9.0')
    .addBearerAuth()
    .build();

  return SwaggerModule.createDocument(app, configuration);
}
