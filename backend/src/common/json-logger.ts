import { LoggerService } from '@nestjs/common';
import { currentRequestId } from './request-context';

type Level = 'info' | 'error' | 'warn' | 'debug' | 'verbose' | 'fatal';

/**
 * Writes one JSON object per line with the current request id.
 * Never pass tokens, passwords, PINs or full account numbers to it.
 */
export class JsonLogger implements LoggerService {
  log(message: unknown, ...params: unknown[]): void {
    this.write('info', message, params);
  }

  error(message: unknown, ...params: unknown[]): void {
    this.write('error', message, params);
  }

  warn(message: unknown, ...params: unknown[]): void {
    this.write('warn', message, params);
  }

  debug(message: unknown, ...params: unknown[]): void {
    this.write('debug', message, params);
  }

  verbose(message: unknown, ...params: unknown[]): void {
    this.write('verbose', message, params);
  }

  fatal(message: unknown, ...params: unknown[]): void {
    this.write('fatal', message, params);
  }

  private write(level: Level, message: unknown, params: unknown[]): void {
    const strings = params.filter((p): p is string => typeof p === 'string');
    const context =
      strings.length > 0 ? strings[strings.length - 1] : undefined;
    const trace =
      level === 'error' && strings.length > 1 ? strings[0] : undefined;
    const line = {
      time: new Date().toISOString(),
      level,
      context,
      requestId: currentRequestId(),
      message,
      ...(trace ? { trace } : {}),
    };
    process.stdout.write(`${JSON.stringify(line)}\n`);
  }
}
