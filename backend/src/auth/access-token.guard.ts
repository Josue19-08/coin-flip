import {
  CanActivate,
  ExecutionContext,
  HttpStatus,
  Injectable,
} from '@nestjs/common';
import type { Request } from 'express';
import { Problem } from '../common/problem';
import { AuthService } from './auth.service';

export interface AuthenticatedRequest extends Request {
  userId?: string;
}

/** Lets a request through only with a live access token. */
@Injectable()
export class AccessTokenGuard implements CanActivate {
  constructor(private readonly auth: AuthService) {}

  canActivate(context: ExecutionContext): boolean {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const [scheme, token] = request.header('authorization')?.split(' ') ?? [];
    if (scheme !== 'Bearer' || !token) {
      throw new Problem(HttpStatus.UNAUTHORIZED, 'invalid_token');
    }
    request.userId = this.auth.session(token, 'access').userId;
    return true;
  }
}
