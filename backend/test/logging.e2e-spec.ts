import { INestApplication, LoggerService } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { InMemoryStore } from '../src/store/in-memory.store';

/** Keeps every line the app logs, at any level. */
class CapturingLogger implements LoggerService {
  readonly lines: string[] = [];
  private readonly keep = (...parts: unknown[]) =>
    void this.lines.push(JSON.stringify(parts));
  log = this.keep;
  error = this.keep;
  warn = this.keep;
  debug = this.keep;
  verbose = this.keep;
}

describe('Logs (e2e)', () => {
  let app: INestApplication<App>;
  let logger: CapturingLogger;

  beforeEach(async () => {
    logger = new CapturingLogger();
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleFixture.createNestApplication({ logger });
    configureApp(app);
    await app.init();
  });

  afterEach(async () => {
    await app.close();
  });

  it('never hold passwords, tokens or account numbers', async () => {
    const http = () => request(app.getHttpServer());
    const password = 'coinflip-demo';
    await http()
      .post('/v1/auth/login')
      .send({ username: 'alex.demo', password: 'wrong-password' })
      .expect(401);
    const login = await http()
      .post('/v1/auth/login')
      .send({ username: 'alex.demo', password })
      .expect(200);
    const { accessToken, refreshToken } = login.body as {
      accessToken: string;
      refreshToken: string;
    };
    const number = '9876543210123456';
    const bearer = `Bearer ${accessToken}`;
    await http()
      .post('/v1/beneficiaries')
      .set('Authorization', bearer)
      .send({ name: 'Sam', accountNumber: number });
    await http()
      .get(`/v1/accounts?token=${refreshToken}`)
      .set('Authorization', bearer);
    await http().post('/v1/auth/refresh').send({ refreshToken }).expect(200);

    const logs = logger.lines.join('\n');
    // The requests were logged, so an empty log is not what makes this pass.
    expect(logs).toContain('/v1/auth/login');
    const numbers = app.get(InMemoryStore).data.accounts.map((a) => a.number);
    for (const secret of [
      password,
      'wrong-password',
      accessToken,
      refreshToken,
      number,
      ...numbers,
    ]) {
      expect(logs).not.toContain(secret);
    }
  });
});
