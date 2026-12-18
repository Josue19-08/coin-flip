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

  describe('without a session', () => {
    const block = (body: object) => http().post('/v1/cards/block').send(body);

    it('blocks when the username and the last 4 digits match', async () => {
      const res = await block({ username: 'alex.demo', last4: '1234' }).expect(
        202,
      );

      expect(res.body).toEqual({ status: 'received' });
      expect(blocked('card-alex')).toBe(true);
    });

    it('answers exactly the same when nothing matches, and blocks nothing', async () => {
      const match = await block({
        username: 'alex.demo',
        last4: '1234',
      }).expect(202);
      app.get(InMemoryStore).reset();

      const wrongDigits = await block({
        username: 'alex.demo',
        last4: '9999',
      }).expect(202);
      const noUser = await block({ username: 'nobody', last4: '1234' }).expect(
        202,
      );

      expect(wrongDigits.text).toBe(match.text);
      expect(noUser.text).toBe(match.text);
      expect(blocked('card-alex')).toBe(false);
    });

    it('allows five tries a minute', async () => {
      for (let i = 0; i < 5; i++) {
        await block({ username: 'nobody', last4: '0000' }).expect(202);
      }

      const res = await block({ username: 'alex.demo', last4: '1234' }).expect(
        429,
      );

      expect(res.text).toContain('"code":"too_many_requests"');
      expect(blocked('card-alex')).toBe(false);
    });

    it('never unblocks', async () => {
      await block({ username: 'alex.demo', last4: '1234' }).expect(202);

      await http().post('/v1/cards/card-alex/unblock').expect(401);
      await http()
        .post('/v1/cards/unblock')
        .send({ username: 'alex.demo', last4: '1234' })
        .expect(404);

      expect(blocked('card-alex')).toBe(true);
    });

    it.each([
      ['three digits', '123'],
      ['letters', 'abcd'],
    ])('refuses %s', async (_, last4) => {
      await block({ username: 'alex.demo', last4 }).expect(400);
    });
  });
});
