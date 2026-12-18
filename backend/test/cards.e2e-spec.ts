import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { InMemoryStore } from '../src/store/in-memory.store';

describe('Cards (e2e)', () => {
  let app: INestApplication<App>;
  let alex: string;
  let sam: string;

  const http = () => request(app.getHttpServer());
  const blocked = (id: string) =>
    app.get(InMemoryStore).data.cards.find((c) => c.id === id)?.blocked;

  async function tokenFor(username: string): Promise<string> {
    const res = await http()
      .post('/v1/auth/login')
      .send({ username, password: 'coinflip-demo' })
      .expect(200);
    return (res.body as { accessToken: string }).accessToken;
  }

  beforeEach(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleFixture.createNestApplication();
    configureApp(app);
    await app.init();
    alex = await tokenFor('alex.demo');
    sam = await tokenFor('sam.demo');
  });

  afterEach(async () => {
    await app.close();
  });

  describe('signed in', () => {
    it('lists only the user’s cards, with the last 4 digits only', async () => {
      const res = await http()
        .get('/v1/cards')
        .set('Authorization', `Bearer ${alex}`)
        .expect(200);

      expect(res.body).toEqual({
        items: [
          {
            id: 'card-alex',
            accountId: 'acc-alex-main',
            last4: '1234',
            blocked: false,
          },
        ],
      });
      expect(res.text).not.toContain('0000000000001234');
    });

    it('blocks and unblocks', async () => {
      await http()
        .post('/v1/cards/card-alex/block')
        .set('Authorization', `Bearer ${alex}`)
        .expect(200);
      expect(blocked('card-alex')).toBe(true);

      await http()
        .post('/v1/cards/card-alex/unblock')
        .set('Authorization', `Bearer ${alex}`)
        .expect(200);
      expect(blocked('card-alex')).toBe(false);
    });

    it("answers 404 for another user's card", async () => {
      await http()
        .post('/v1/cards/card-alex/block')
        .set('Authorization', `Bearer ${sam}`)
        .expect(404);
      expect(blocked('card-alex')).toBe(false);
    });
  });
});
