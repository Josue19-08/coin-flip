import { Logger } from '@nestjs/common';
import type { NextFunction, Request, Response } from 'express';
import { randomUUID } from 'node:crypto';
import { AsyncResource } from 'node:async_hooks';
import { runWithRequestId } from './request-context';

export const REQUEST_ID_HEADER = 'X-Request-Id';
const VALID_REQUEST_ID = /^[A-Za-z0-9-]{8,64}$/;
const logger = new Logger('HTTP');

/** Reuses a valid incoming id (sent by the app) or creates one. Rejects anything else to avoid log injection. */
export function resolveRequestId(header: string | undefined): string {
  return header && VALID_REQUEST_ID.test(header) ? header : randomUUID();
}

/**
 * Gives every request an id, returns it in the response header and keeps it
 * available to the logger. Logs method, path (no query), status and duration.
 */
export function requestIdMiddleware(
  req: Request,
  res: Response,
  next: NextFunction,
): void {
  const requestId = resolveRequestId(req.header(REQUEST_ID_HEADER));
  res.setHeader(REQUEST_ID_HEADER, requestId);
  const startedAt = process.hrtime.bigint();

  runWithRequestId(requestId, () => {
    res.on(
      'finish',
      AsyncResource.bind(() => {
        const ms = Number(process.hrtime.bigint() - startedAt) / 1_000_000;
        const path = req.originalUrl.split('?')[0];
        logger.log(
          `${req.method} ${path} ${res.statusCode} ${ms.toFixed(1)}ms`,
        );
      }),
    );
    next();
  });
}
