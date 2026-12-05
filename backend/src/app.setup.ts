import { HttpStatus, ValidationPipe } from '@nestjs/common';
import type { INestApplication } from '@nestjs/common';
import helmet from 'helmet';
import { Problem } from './common/problem';
import { ProblemFilter } from './common/problem.filter';
import { requestIdMiddleware } from './common/request-id.middleware';

/** Shared by main.ts and the e2e tests so both run the same app. */
export function configureApp(app: INestApplication): void {
  app.use(requestIdMiddleware);
  app.use(helmet());
  app.setGlobalPrefix('v1');
  app.useGlobalFilters(new ProblemFilter());
  // Only declared fields get in (no mass assignment).
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      exceptionFactory: () =>
        new Problem(HttpStatus.BAD_REQUEST, 'validation_failed'),
    }),
  );
  app.enableShutdownHooks();
}
