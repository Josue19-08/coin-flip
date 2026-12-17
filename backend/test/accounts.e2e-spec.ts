import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { InMemoryStore } from '../src/store/in-memory.store';

interface Page {
  items: { id: string; type: string; amount: string; occurredAt: string }[];
  nextCursor: string | null;
}

describe('Accounts and transactions (e2e)', () => {
  let app: INestApplication<App>;
  let alexToken: string;
  let samToken: string;

  const http = () => request(app.getHttpServer());

  async function tokenFor(username: string): Promise<string> {
    const res = await http()
      .post('/v1/auth/login')
      .send({ username, password: 'coinflip-demo' })
      .expect(200);
    return (res.body as { accessToken: string }).accessToken;
  }

  const get = (path: string, token = alexToken) =>
    http().get(`/v1${path}`).set('Authorization', `Bearer ${token}`);

  beforeEach(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleFixture.createNestApplication();
    configureApp(app);
    await app.init();
    alexToken = await tokenFor('alex.demo');
    samToken = await tokenFor('sam.demo');
  });

  afterEach(async () => {
    await app.close();
  });

  it('lists only the signed-in user’s accounts, with money as decimal strings', async () => {
    const res = await get('/accounts').expect(200);

    expect(res.body).toEqual({
      items: [
        {
          id: 'acc-alex-main',
          name: 'Everyday',
          number: 'CF000000000001',
          balance: '1250.40',
          currency: 'USD',
        },
        {
          id: 'acc-alex-savings',
          name: 'Savings',
          number: 'CF000000000002',
          balance: '8300.00',
          currency: 'USD',
        },
      ],
    });
  });

  it('needs a token', async () => {
    await http().get('/v1/accounts').expect(401);
  });

  describe('BOLA', () => {
    it.each([
      ['the account', '/accounts/acc-alex-main'],
      ['its transactions', '/accounts/acc-alex-main/transactions'],
    ])('answers 404 when another user asks for %s', async (_, path) => {
      const res = await get(path, samToken).expect(404);

      expect(res.text).toContain('"code":"not_found"');
    });

    it('answers the same 404 for an account that does not exist', async () => {
      const missing = await get('/accounts/acc-nope', samToken).expect(404);
      const other = await get('/accounts/acc-alex-main', samToken).expect(404);

      expect(missing.text).toBe(
        other.text.replace(/acc-alex-main/g, 'acc-nope'),
      );
    });
  });

  describe('pagination', () => {
    async function allPages(query = ''): Promise<Page[]> {
      const pages: Page[] = [];
      let cursor: string | null = null;
      do {
        const suffix: string = cursor ? `&cursor=${cursor}` : '';
        const res = await get(
          `/accounts/acc-alex-main/transactions?limit=20${query}${suffix}`,
        ).expect(200);
        const page = res.body as Page;
        pages.push(page);
        cursor = page.nextCursor;
      } while (cursor);
      return pages;
    }

    it('walks every transaction once, newest first', async () => {
      const pages = await allPages();
      const ids = pages.flatMap((page) => page.items.map((t) => t.id));
      const dates = pages.flatMap((page) =>
        page.items.map((t) => t.occurredAt),
      );

      expect(pages.map((page) => page.items.length)).toEqual([20, 20, 5]);
      expect(new Set(ids).size).toBe(45);
      expect([...dates].sort().reverse()).toEqual(dates);
      expect(pages.at(-1)?.nextCursor).toBeNull();
    });

    it('stays stable when a newer transaction arrives between pages', async () => {
      const first = (
        await get('/accounts/acc-alex-main/transactions?limit=20').expect(200)
      ).body as Page;
      app.get(InMemoryStore).data.transactions.push({
        id: 'txn-new',
        accountId: 'acc-alex-main',
        type: 'debit',
        amountMinor: 100,
        description: 'Coffee',
        occurredAt: '2026-02-01T09:00:00.000Z',
      });

      const second = (
        await get(
          `/accounts/acc-alex-main/transactions?limit=20&cursor=${first.nextCursor}`,
        ).expect(200)
      ).body as Page;

      const firstIds = new Set(first.items.map((t) => t.id));
      expect(second.items.some((t) => firstIds.has(t.id))).toBe(false);
      expect(second.items[0].id).toBe('txn-acc-alex-main-21');
    });

    it.each([['0'], ['51'], ['abc']])('rejects limit=%s', async (limit) => {
      await get(`/accounts/acc-alex-main/transactions?limit=${limit}`).expect(
        400,
      );
    });

    it('rejects a cursor it did not make', async () => {
      const res = await get(
        '/accounts/acc-alex-main/transactions?cursor=not-ours',
      ).expect(400);

      expect(res.text).toContain('"code":"invalid_cursor"');
    });
  });

  describe('filters', () => {
    it('keeps only credits', async () => {
      const res = await get(
        '/accounts/acc-alex-main/transactions?type=credit&limit=50',
      ).expect(200);
      const page = res.body as Page;

      expect(page.items.length).toBe(9);
      expect(page.items.every((t) => t.type === 'credit')).toBe(true);
    });

    it('keeps a date range, both ends included', async () => {
      const res = await get(
        '/accounts/acc-alex-main/transactions?from=2026-01-25T12:00:00Z&to=2026-01-31T12:00:00Z',
      ).expect(200);

      expect((res.body as Page).items.length).toBe(7);
    });

    it('rejects a type it does not know', async () => {
      await get('/accounts/acc-alex-main/transactions?type=refund').expect(400);
    });
  });
});
