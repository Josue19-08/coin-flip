import type { INestApplication } from '@nestjs/common';
import { requestIdMiddleware } from './common/request-id.middleware';

/** Shared by main.ts and the e2e tests so both run the same app. */
export function configureApp(app: INestApplication): void {
  app.use(requestIdMiddleware);
  app.setGlobalPrefix('v1');
  app.enableShutdownHooks();
}
