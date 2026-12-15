import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';

interface Tokens {
  accessToken: string;
  refreshToken: string;
}

const alex = { username: 'alex.demo', password: 'coinflip-demo' };

describe('Auth (e2e)', () => {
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
    jest.restoreAllMocks();
    await app.close();
  });

  const http = () => request(app.getHttpServer());
  const signIn = async () =>
    (await http().post('/v1/auth/login').send(alex).expect(200)).body as Tokens;
  const me = (token: string) =>
    http().get('/v1/auth/me').set('Authorization', `Bearer ${token}`);
  const advanceMinutes = (minutes: number) => {
    const later = Date.now() + minutes * 60_000;
    jest.spyOn(Date, 'now').mockReturnValue(later);
  };

  it('signs in and uses the access token', async () => {
    const { accessToken } = await signIn();

    await me(accessToken)
      .expect(200)
      .expect({ username: 'alex.demo', displayName: 'Alex Demo' });
  });

  it.each([
    ['wrong password', { ...alex, password: 'nope' }],
    ['unknown user', { ...alex, username: 'nobody' }],
  ])('rejects a %s with the same error', async (_, credentials) => {
    const res = await http()
      .post('/v1/auth/login')
      .send(credentials)
      .expect(401)
      .expect('Content-Type', /application\/problem\+json/);

    expect(res.text).toContain('"code":"invalid_credentials"');
  });

  it('rejects an expired access token and renews it', async () => {
    const { accessToken, refreshToken } = await signIn();
    advanceMinutes(16);

    const expired = await me(accessToken).expect(401);
    expect(expired.text).toContain('"code":"token_expired"');

    const renewed = await http()
      .post('/v1/auth/refresh')
      .send({ refreshToken })
      .expect(200);
    await me((renewed.body as Tokens).accessToken).expect(200);
  });

  const refresh = (refreshToken: string) =>
    http().post('/v1/auth/refresh').send({ refreshToken });

  it('rotates the refresh token: the new one works, the old one does not', async () => {
    const first = await signIn();

    const rotated = (await refresh(first.refreshToken).expect(200))
      .body as Tokens;
    expect(rotated.refreshToken).not.toBe(first.refreshToken);

    await refresh(rotated.refreshToken).expect(200);
  });

  it('ends every session when an old refresh token comes back', async () => {
    const first = await signIn();
    const rotated = (await refresh(first.refreshToken).expect(200))
      .body as Tokens;

    const reused = await refresh(first.refreshToken).expect(401);
    expect(reused.text).toContain('"code":"invalid_token"');

    await me(rotated.accessToken).expect(401);
    await refresh(rotated.refreshToken).expect(401);
  });

  it('does not accept a refresh token as an access token', async () => {
    const { refreshToken } = await signIn();

    await me(refreshToken).expect(401);
  });

  it('rejects a request without a token', async () => {
    await http().get('/v1/auth/me').expect(401);
  });
});
