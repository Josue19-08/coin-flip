import { HttpStatus, Injectable } from '@nestjs/common';
import { createHash, randomBytes } from 'node:crypto';
import { Problem } from '../common/problem';
import { InMemoryStore } from '../store/in-memory.store';
import type { Session, User } from '../store/models';
import { hashPassword, verifyPassword } from '../store/password';
import type { TokenResponse } from './auth.dto';
import { SCOPES } from './scopes';

export const ACCESS_TOKEN_SECONDS = 15 * 60;
export const REFRESH_TOKEN_SECONDS = 7 * 24 * 60 * 60;

// Checked when the user does not exist, so both failures take the same time.
const UNKNOWN_USER_HASH = hashPassword('unknown', 'unknown');

@Injectable()
export class AuthService {
  constructor(private readonly store: InMemoryStore) {}

  login(username: string, password: string): TokenResponse {
    const user = this.store.data.users.find((u) => u.username === username);
    const matches = verifyPassword(
      password,
      user?.passwordSalt ?? 'unknown',
      user?.passwordHash ?? UNKNOWN_USER_HASH,
    );
    if (!user || !matches) {
      throw new Problem(HttpStatus.UNAUTHORIZED, 'invalid_credentials');
    }
    return {
      accessToken: this.issue(user.id, 'access', ACCESS_TOKEN_SECONDS),
      refreshToken: this.issue(user.id, 'refresh', REFRESH_TOKEN_SECONDS),
      expiresIn: ACCESS_TOKEN_SECONDS,
    };
  }

  /**
   * Rotation: every refresh returns a new refresh token and the old one stops working.
   * An old one coming back means someone copied it, so every session of that user ends.
   */
  refresh(refreshToken: string): TokenResponse {
    const session = this.session(refreshToken, 'refresh');
    session.usedAt = Date.now();
    return {
      accessToken: this.issue(session.userId, 'access', ACCESS_TOKEN_SECONDS),
      refreshToken: this.issue(
        session.userId,
        'refresh',
        REFRESH_TOKEN_SECONDS,
      ),
      expiresIn: ACCESS_TOKEN_SECONDS,
    };
  }

  /** The live session behind a token, or a 401 that says what is wrong. */
  session(token: string, kind: Session['kind']): Session {
    const tokenHash = hashToken(token);
    const session = this.store.data.sessions.find(
      (s) => s.tokenHash === tokenHash && s.kind === kind,
    );
    if (!session) {
      throw new Problem(HttpStatus.UNAUTHORIZED, 'invalid_token');
    }
    if (session.usedAt !== undefined) {
      this.endAllSessions(session.userId);
      throw new Problem(HttpStatus.UNAUTHORIZED, 'invalid_token');
    }
    if (session.expiresAt <= Date.now()) {
      throw new Problem(HttpStatus.UNAUTHORIZED, 'token_expired');
    }
    return session;
  }

  user(userId: string): User {
    const user = this.store.data.users.find((u) => u.id === userId);
    if (!user) {
      throw new Problem(HttpStatus.UNAUTHORIZED, 'invalid_token');
    }
    return user;
  }

  private endAllSessions(userId: string): void {
    const sessions = this.store.data.sessions;
    const kept = sessions.filter((s) => s.userId !== userId);
    sessions.splice(0, sessions.length, ...kept);
  }

  private issue(
    userId: string,
    kind: Session['kind'],
    seconds: number,
  ): string {
    const token = randomBytes(32).toString('base64url');
    this.store.data.sessions.push({
      userId,
      kind,
      scopes: [...SCOPES],
      tokenHash: hashToken(token),
      expiresAt: Date.now() + seconds * 1000,
    });
    return token;
  }
}

function hashToken(token: string): string {
  return createHash('sha256').update(token).digest('hex');
}
