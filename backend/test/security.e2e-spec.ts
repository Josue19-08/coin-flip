import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { InMemoryStore } from '../src/store/in-memory.store';

const alex = { username: 'alex.demo', password: 'coinflip-demo' };

describe('Security controls (e2e)', () => {
  let app: INestApplication<App>;

  beforeEach(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleFixture.createNestApplication();
    configureApp(app);
    await app.init();
  });

  afterEach(async () => {
    await app.close();
  });

  const http = () => request(app.getHttpServer());
  const login = (body: object) => http().post('/v1/auth/login').send(body);

  it('blocks the sixth login attempt in a minute', async () => {
    for (let attempt = 0; attempt < 5; attempt++) {
      await login({ ...alex, password: 'nope' }).expect(401);
    }

    const res = await login(alex).expect(429);

    expect(res.text).toContain('"code":"too_many_requests"');
  });

  it.each([
    ['a missing field', { username: 'alex.demo' }],
    ['a wrong type', { ...alex, password: 123 }],
    ['an unknown field', { ...alex, admin: true }],
    ['a too long value', { ...alex, password: 'x'.repeat(129) }],
  ])('rejects %s', async (_, body) => {
    const res = await login(body).expect(400);

    expect(res.text).toContain('"code":"validation_failed"');
  });

  it('rejects a token without the required scope', async () => {
    const res = await login(alex).expect(200);
    const { accessToken } = res.body as { accessToken: string };
    for (const session of app.get(InMemoryStore).data.sessions) {
      session.scopes = [];
    }

    await http()
      .get('/v1/auth/me')
      .set('Authorization', `Bearer ${accessToken}`)
      .expect(403);
  });

  it('sends security headers and no framework banner', async () => {
    const res = await http().get('/v1/health').expect(200);

    expect(res.headers['strict-transport-security']).toBeDefined();
    expect(res.headers['x-content-type-options']).toBe('nosniff');
    expect(res.headers['x-powered-by']).toBeUndefined();
  });
});
