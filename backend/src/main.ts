import { Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { configureApp } from './app.setup';
import { httpsOptions } from './common/https-options';
import { JsonLogger } from './common/json-logger';

async function bootstrap(): Promise<void> {
  // Read before Nest starts: HTTPS is chosen when the server is created.
  const tls = httpsOptions(process.env.TLS_CERT_PATH, process.env.TLS_KEY_PATH);
  const app = await NestFactory.create(AppModule, {
    logger: new JsonLogger(),
    httpsOptions: tls,
  });
  configureApp(app);
  const port = app.get(ConfigService).get<number>('PORT', 8080);
  await app.listen(port);
  Logger.log(
    `Coin Flip mock API listening on port ${port} (${tls ? 'https' : 'http'})`,
    'Bootstrap',
  );
}

void bootstrap();
