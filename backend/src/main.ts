import { Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { configureApp } from './app.setup';
import { JsonLogger } from './common/json-logger';

async function bootstrap(): Promise<void> {
  const app = await NestFactory.create(AppModule, { logger: new JsonLogger() });
  configureApp(app);
  const port = app.get(ConfigService).get<number>('PORT', 8080);
  await app.listen(port);
  Logger.log(`Coin Flip mock API listening on port ${port}`, 'Bootstrap');
}

void bootstrap();
