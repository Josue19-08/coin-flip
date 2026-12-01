import { NestFactory } from '@nestjs/core';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { stringify } from 'yaml';
import { AppModule } from './app.module';
import { configureApp } from './app.setup';

/**
 * Builds the OpenAPI document from the controllers and DTOs.
 * Used by `npm run openapi:generate` and by the contract test, so the
 * committed file and the code are always compared on the same output.
 */
export async function buildOpenApiYaml(): Promise<string> {
  const app = await NestFactory.create(AppModule, { logger: false });
  configureApp(app);
  const config = new DocumentBuilder()
    .setTitle('Coin Flip API')
    .setDescription(
      'Mock banking API for the Coin Flip iOS app (fictional data).',
    )
    .setVersion('1.0.0')
    .addBearerAuth()
    .build();
  const document = SwaggerModule.createDocument(app, config);
  await app.close();
  return stringify(document);
}
