import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { AppModule } from './app.module.js';
import { configureApplication } from './application.js';
import { productConfig } from './config/product.js';

async function start(): Promise<void> {
  productConfig();
  const app = await NestFactory.create<NestExpressApplication>(AppModule);
  configureApplication(app);
  await app.listen(Number(process.env.PORT ?? 3000), process.env.HOST ?? '127.0.0.1');
}

void start().catch((error: unknown) => {
  console.error(error);
  process.exitCode = 1;
});
