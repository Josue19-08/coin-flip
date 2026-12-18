import { InMemoryStore } from './in-memory.store';
import { verifyPassword } from './password';
import { createSeed, DEMO_PASSWORD } from './seed';

describe('InMemoryStore', () => {
  it('restores the seed after changes', () => {
    const store = new InMemoryStore();
    store.data.accounts[0].balanceMinor = 0;
    store.data.cards[0].blocked = true;
    store.data.beneficiaries.pop();

    store.reset();

    expect(store.data).toEqual(createSeed());
  });
});

describe('seed data', () => {
  const seed = createSeed();
  const userIds = seed.users.map((user) => user.id);
  const accountIds = seed.accounts.map((account) => account.id);

  it('links every record to an existing owner', () => {
    for (const record of [...seed.accounts, ...seed.cards]) {
      expect(userIds).toContain(record.userId);
    }
    for (const beneficiary of seed.beneficiaries) {
      expect(userIds).toContain(beneficiary.userId);
    }
    for (const record of [...seed.cards, ...seed.transactions]) {
      expect(accountIds).toContain(record.accountId);
    }
  });

  it('uses unique ids and whole minor units', () => {
    const ids = Object.values(seed)
      .filter((value): value is { id: string }[] => Array.isArray(value))
      .flatMap((list) => list.map((record) => record.id));
    expect(new Set(ids).size).toBe(ids.length);
    for (const account of seed.accounts) {
      expect(Number.isInteger(account.balanceMinor)).toBe(true);
    }
  });

  it('stores password hashes, never the password', () => {
    for (const user of seed.users) {
      expect(JSON.stringify(user)).not.toContain(DEMO_PASSWORD);
      expect(
        verifyPassword(DEMO_PASSWORD, user.passwordSalt, user.passwordHash),
      ).toBe(true);
      expect(
        verifyPassword('wrong', user.passwordSalt, user.passwordHash),
      ).toBe(false);
    }
  });
});
