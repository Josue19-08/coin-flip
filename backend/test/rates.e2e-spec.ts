import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';

describe('Rates (e2e)', () => {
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

  it('answers the sample USD rate without a session', async () => {
    const res = await request(app.getHttpServer())
      .get('/v1/rates/usd')
      .expect(200);

    expect(res.body).toEqual({
      currency: 'USD',
      buy: '512.40',
      sell: '518.90',
      changePercent: '0.3',
      updatedAt: expect.any(String) as string,
      sample: true,
    });
    expect(res.headers['cache-control']).toBe('public, max-age=60');
  });
});
