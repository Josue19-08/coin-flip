import {
  CanActivate,
  ExecutionContext,
  HttpStatus,
  Injectable,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import type { Request } from 'express';
import { Problem } from '../common/problem';
import { AuthService } from './auth.service';
import { REQUIRED_SCOPES } from './scopes';

export interface AuthenticatedRequest extends Request {
  userId?: string;
}

/** Lets a request through only with a live access token holding its scopes. */
@Injectable()
export class AccessTokenGuard implements CanActivate {
  constructor(
    private readonly auth: AuthService,
    private readonly reflector: Reflector,
  ) {}

  canActivate(context: ExecutionContext): boolean {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const [scheme, token] = request.header('authorization')?.split(' ') ?? [];
    if (scheme !== 'Bearer' || !token) {
      throw new Problem(HttpStatus.UNAUTHORIZED, 'invalid_token');
    }
    const session = this.auth.session(token, 'access');
    const required = this.reflector.getAllAndOverride<string[] | undefined>(
      REQUIRED_SCOPES,
      [context.getHandler(), context.getClass()],
    );
    if (required?.some((scope) => !session.scopes.includes(scope))) {
      throw new Problem(HttpStatus.FORBIDDEN, 'insufficient_scope');
    }
    request.userId = session.userId;
    return true;
  }
}
