import type { Data, Transaction, User } from './models';
import { hashPassword } from './password';

/** Public on purpose: it only opens fictional data in a local mock. */
export const DEMO_PASSWORD = 'coinflip-demo';

// Fixed date so every start and every test sees the same history.
const NEWEST_TRANSACTION = Date.UTC(2026, 0, 31, 12);
const ONE_DAY = 24 * 60 * 60 * 1000;

const DESCRIPTIONS = [
  'Groceries',
  'Salary',
  'Coffee',
  'Transport',
  'Utilities',
];

function user(id: string, username: string, displayName: string): User {
  const passwordSalt = `salt-${id}`;
  return {
    id,
    username,
    displayName,
    passwordSalt,
    passwordHash: hashPassword(DEMO_PASSWORD, passwordSalt),
  };
}

function history(accountId: string, count: number): Transaction[] {
  return Array.from({ length: count }, (_, index) => {
    const description = DESCRIPTIONS[index % DESCRIPTIONS.length];
    return {
      id: `txn-${accountId}-${index + 1}`,
      accountId,
      type: description === 'Salary' ? 'credit' : 'debit',
      amountMinor: description === 'Salary' ? 150000 : 450 + index * 25,
      description,
      occurredAt: new Date(NEWEST_TRANSACTION - index * ONE_DAY).toISOString(),
    };
  });
}

/** Builds a new copy on every call, so changes never leak into the next reset. */
export function createSeed(): Data {
  return {
    users: [
      user('user-alex', 'alex.demo', 'Alex Demo'),
      user('user-sam', 'sam.demo', 'Sam Sample'),
    ],
    accounts: [
      {
        id: 'acc-alex-main',
        userId: 'user-alex',
        name: 'Everyday',
        number: 'CF000000000001',
        currency: 'USD',
        balanceMinor: 125040,
      },
      {
        id: 'acc-alex-savings',
        userId: 'user-alex',
        name: 'Savings',
        number: 'CF000000000002',
        currency: 'USD',
        balanceMinor: 830000,
      },
      {
        id: 'acc-sam-main',
        userId: 'user-sam',
        name: 'Everyday',
        number: 'CF000000000003',
        currency: 'USD',
        balanceMinor: 54010,
      },
    ],
    cards: [
      {
        id: 'card-alex',
        userId: 'user-alex',
        accountId: 'acc-alex-main',
        number: '0000000000001234',
        blocked: false,
      },
      {
        id: 'card-sam',
        userId: 'user-sam',
        accountId: 'acc-sam-main',
        number: '0000000000005678',
        blocked: false,
      },
    ],
    transactions: [
      ...history('acc-alex-main', 45),
      ...history('acc-alex-savings', 5),
      ...history('acc-sam-main', 10),
    ],
    sessions: [],
    transfers: [],
    scheduledTransfers: [],
    idempotency: [],
    // Off until switched on (ADR-003): `POST /v1/dev/flags` in development.
    flags: { scheduledTransfers: false },
    beneficiaries: [
      {
        id: 'ben-alex-1',
        userId: 'user-alex',
        name: 'Sam Sample',
        accountNumber: 'CF000000000003',
      },
    ],
  };
}
