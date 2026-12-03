import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { InMemoryStore } from '../src/store/in-memory.store';

describe('Dev reset (e2e)', () => {
  let app: INestApplication<App>;
  const environment = process.env.NODE_ENV;

  beforeEach(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleFixture.createNestApplication();
    configureApp(app);
    await app.init();
  });

  afterEach(async () => {
    process.env.NODE_ENV = environment;
    await app.close();
  });

  it('POST /v1/dev/reset restores the seed', async () => {
    const store = app.get(InMemoryStore);
    const balance = store.data.accounts[0].balanceMinor;
    store.data.accounts[0].balanceMinor = 0;

    await request(app.getHttpServer()).post('/v1/dev/reset').expect(204);

    expect(store.data.accounts[0].balanceMinor).toBe(balance);
  });

  it('does not exist in production', async () => {
    process.env.NODE_ENV = 'production';

    await request(app.getHttpServer()).post('/v1/dev/reset').expect(404);
  });
});
