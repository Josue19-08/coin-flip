import { randomUUID } from 'node:crypto';
import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { InMemoryStore } from '../src/store/in-memory.store';

describe('Beneficiaries, transfers and flags (e2e)', () => {
  let app: INestApplication<App>;
  let alex: string;
  let sam: string;

  const http = () => request(app.getHttpServer());
  const store = () => app.get(InMemoryStore).data;
  const balance = (id: string) =>
    store().accounts.find((a) => a.id === id)?.balanceMinor;

  async function tokenFor(username: string): Promise<string> {
    const res = await http()
      .post('/v1/auth/login')
      .send({ username, password: 'coinflip-demo' })
      .expect(200);
    return (res.body as { accessToken: string }).accessToken;
  }

  const send = (path: string, body: object, token = alex, key?: string) => {
    const req = http()
      .post(`/v1${path}`)
      .set('Authorization', `Bearer ${token}`);
    if (key) req.set('Idempotency-Key', key);
    return req.send(body);
  };
  const get = (path: string, token = alex) =>
    http().get(`/v1${path}`).set('Authorization', `Bearer ${token}`);

  const toSam = {
    fromAccountId: 'acc-alex-main',
    beneficiaryId: 'ben-alex-1',
    amount: '50.00',
  };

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

  describe('idempotency', () => {
    it('moves money once when the same key is sent twice', async () => {
      const key = randomUUID();

      const first = await send('/transfers', toSam, alex, key).expect(201);
      const retry = await send('/transfers', toSam, alex, key).expect(201);

      expect(retry.body).toEqual(first.body);
      expect(balance('acc-alex-main')).toBe(125040 - 5000);
      expect(balance('acc-sam-main')).toBe(54010 + 5000);
      expect(store().transfers).toHaveLength(1);
    });

    it('moves money again with a new key', async () => {
      await send('/transfers', toSam, alex, randomUUID()).expect(201);
      await send('/transfers', toSam, alex, randomUUID()).expect(201);

      expect(balance('acc-alex-main')).toBe(125040 - 10000);
    });

    it('refuses the same key with another amount', async () => {
      const key = randomUUID();
      await send('/transfers', toSam, alex, key).expect(201);

      const res = await send(
        '/transfers',
        { ...toSam, amount: '60.00' },
        alex,
        key,
      ).expect(422);

      expect(res.text).toContain('"code":"idempotency_key_reused"');
      expect(balance('acc-alex-main')).toBe(125040 - 5000);
    });

    it.each([
      ['no key', undefined],
      ['a key that is not a UUID', 'abc'],
    ])('refuses a transfer with %s', async (_, key) => {
      const res = await send('/transfers', toSam, alex, key).expect(400);

      expect(res.text).toContain('"code":"idempotency_key_required"');
    });
  });

  describe('validation', () => {
    it.each([
      ['zero', { ...toSam, amount: '0.00' }, 'invalid_amount'],
      ['over the 5,000 limit', { ...toSam, amount: '5000.01' }, 'over_limit'],
      [
        'the same account',
        {
          fromAccountId: 'acc-alex-main',
          toAccountId: 'acc-alex-main',
          amount: '1.00',
        },
        'same_account',
      ],
    ])('refuses %s', async (_, body, code) => {
      const res = await send('/transfers', body, alex, randomUUID()).expect(
        422,
      );

      expect(res.text).toContain(`"code":"${code}"`);
    });

    it('refuses a transfer with no destination', async () => {
      const res = await send(
        '/transfers',
        { fromAccountId: 'acc-alex-main', amount: '1.00' },
        alex,
        randomUUID(),
      ).expect(400);

      expect(res.text).toContain('"code":"validation_failed"');
    });

    it('refuses more than the balance', async () => {
      store().beneficiaries.push({
        id: 'ben-sam-1',
        userId: 'user-sam',
        name: 'Alex',
        accountNumber: 'CF000000000001',
      });

      const res = await send(
        '/transfers',
        {
          fromAccountId: 'acc-sam-main',
          beneficiaryId: 'ben-sam-1',
          amount: '540.11',
        },
        sam,
        randomUUID(),
      ).expect(422);

      expect(res.text).toContain('"code":"insufficient_funds"');
    });

    it.each([['1.234'], ['-5'], ['abc'], ['1,50']])(
      'refuses the amount %s',
      async (amount) => {
        await send(
          '/transfers',
          { ...toSam, amount },
          alex,
          randomUUID(),
        ).expect(400);
      },
    );

    it('moves money between own accounts', async () => {
      await send(
        '/transfers',
        {
          fromAccountId: 'acc-alex-main',
          toAccountId: 'acc-alex-savings',
          amount: '0.50',
        },
        alex,
        randomUUID(),
      ).expect(201);

      expect(balance('acc-alex-main')).toBe(125040 - 50);
      expect(balance('acc-alex-savings')).toBe(830000 + 50);
    });
  });

  describe('BOLA', () => {
    it("answers 404 for another user's account or beneficiary", async () => {
      await send(
        '/transfers',
        { ...toSam, fromAccountId: 'acc-sam-main' },
        alex,
        randomUUID(),
      ).expect(404);
      await send('/transfers', toSam, sam, randomUUID()).expect(404);
      await http()
        .delete('/v1/beneficiaries/ben-alex-1')
        .set('Authorization', `Bearer ${sam}`)
        .expect(404);
    });
  });

  describe('beneficiaries', () => {
    it('lists, adds and removes', async () => {
      const added = await send(
        '/beneficiaries',
        { name: ' Alex ', accountNumber: 'CF000000000001' },
        sam,
      ).expect(201);
      const id = (added.body as { id: string }).id;

      const list = await get('/beneficiaries', sam).expect(200);
      expect(list.body).toEqual({
        items: [{ id, name: 'Alex', accountNumber: 'CF000000000001' }],
      });

      await http()
        .delete(`/v1/beneficiaries/${id}`)
        .set('Authorization', `Bearer ${sam}`)
        .expect(204);
      expect((await get('/beneficiaries', sam)).body).toEqual({ items: [] });
    });

    it.each([
      ['an unknown account', 'CF999999999999', 422, 'unknown_account'],
      ['their own account', 'CF000000000001', 422, 'own_account'],
      ['one already saved', 'CF000000000003', 409, 'already_saved'],
    ])('refuses %s', async (_, accountNumber, status, code) => {
      const res = await send(
        '/beneficiaries',
        { name: 'X', accountNumber },
        alex,
      ).expect(status);

      expect(res.text).toContain(`"code":"${code}"`);
    });
  });

  describe('flags and scheduled transfers', () => {
    const later = { ...toSam, executeOn: '2099-01-01' };

    it('starts with scheduled transfers off, and the server refuses them', async () => {
      expect((await get('/flags')).body).toEqual({ scheduledTransfers: false });

      const res = await send('/transfers/scheduled', later).expect(403);
      expect(res.text).toContain('"code":"feature_disabled"');
    });

    it('schedules once the flag is on, for future days only', async () => {
      await http()
        .post('/v1/dev/flags')
        .send({ scheduledTransfers: true })
        .expect(204);

      await send('/transfers/scheduled', later).expect(201);
      const past = await send('/transfers/scheduled', {
        ...later,
        executeOn: '2020-01-01',
      }).expect(422);

      expect(past.text).toContain('"code":"date_not_in_future"');
      const list = (await get('/transfers/scheduled')).body as {
        items: unknown[];
      };
      expect(list.items).toHaveLength(1);
      expect(balance('acc-alex-main')).toBe(125040);
    });
  });
});
