import { HttpException, HttpStatus } from '@nestjs/common';

/** An error with a stable `code` that the app translates (RFC 9457). */
export class Problem extends HttpException {
  constructor(
    status: HttpStatus,
    readonly code: string,
  ) {
    super(code, status);
  }
}
