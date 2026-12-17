import { HttpStatus, Injectable } from '@nestjs/common';
import { Problem } from '../common/problem';
import type { Account, Transaction } from '../store/models';
import { InMemoryStore } from '../store/in-memory.store';
import type {
  AccountResponse,
  TransactionPageResponse,
  TransactionQuery,
  TransactionResponse,
} from './accounts.dto';

export const DEFAULT_PAGE_SIZE = 20;
export const MAX_PAGE_SIZE = 50;

/** Where the previous page ended: the last item's date and id (dates can repeat). */
interface Cursor {
  occurredAt: string;
  id: string;
}

@Injectable()
export class AccountsService {
  constructor(private readonly store: InMemoryStore) {}

  list(userId: string): AccountResponse[] {
    return this.store.data.accounts
      .filter((account) => account.userId === userId)
      .map(toAccountResponse);
  }

  get(userId: string, accountId: string): AccountResponse {
    return toAccountResponse(this.owned(userId, accountId));
  }

  transactions(
    userId: string,
    accountId: string,
    query: TransactionQuery,
  ): TransactionPageResponse {
    const account = this.owned(userId, accountId);
    const limit = pageSize(query.limit);
    const after = query.cursor ? decodeCursor(query.cursor) : undefined;
    const from = query.from ? Date.parse(query.from) : -Infinity;
    const to = query.to ? Date.parse(query.to) : Infinity;

    const matching = this.store.data.transactions
      .filter((t) => t.accountId === account.id)
      .filter((t) => !query.type || t.type === query.type)
      .filter((t) => {
        const at = Date.parse(t.occurredAt);
        return at >= from && at <= to;
      })
      .sort(newestFirst)
      .filter((t) => !after || newestFirst(t, after) > 0);

    const page = matching.slice(0, limit);
    const last = page.at(-1);
    return {
      items: page.map((t) => toTransactionResponse(t, account.currency)),
      nextCursor:
        matching.length > limit && last
          ? encodeCursor({ occurredAt: last.occurredAt, id: last.id })
          : null,
    };
  }

  /**
   * BOLA check: the account must belong to the signed-in user. Someone else's account and a
   * missing one look the same (404), so the answer never confirms that an id exists.
   */
  private owned(userId: string, accountId: string): Account {
    const account = this.store.data.accounts.find(
      (a) => a.id === accountId && a.userId === userId,
    );
    if (!account) throw new Problem(HttpStatus.NOT_FOUND, 'not_found');
    return account;
  }
}

/** Newest first; the id breaks ties so the order is always the same. */
function newestFirst(a: Cursor, b: Cursor): number {
  if (a.occurredAt !== b.occurredAt)
    return a.occurredAt < b.occurredAt ? 1 : -1;
  return a.id < b.id ? 1 : a.id > b.id ? -1 : 0;
}

function pageSize(limit: string | undefined): number {
  if (limit === undefined) return DEFAULT_PAGE_SIZE;
  const value = Number(limit);
  if (value < 1 || value > MAX_PAGE_SIZE) {
    throw new Problem(HttpStatus.BAD_REQUEST, 'validation_failed');
  }
  return value;
}

function encodeCursor(cursor: Cursor): string {
  return Buffer.from(JSON.stringify(cursor)).toString('base64url');
}

function decodeCursor(text: string): Cursor {
  try {
    const value: unknown = JSON.parse(
      Buffer.from(text, 'base64url').toString(),
    );
    if (
      typeof value === 'object' &&
      value !== null &&
      typeof (value as Cursor).occurredAt === 'string' &&
      typeof (value as Cursor).id === 'string'
    ) {
      return value as Cursor;
    }
  } catch {
    // Falls through to the error below.
  }
  throw new Problem(HttpStatus.BAD_REQUEST, 'invalid_cursor');
}

/** Integer cents to a decimal string, without floating point: 125040 → "1250.40". */
export function formatMinor(minor: number): string {
  const units = Math.trunc(Math.abs(minor) / 100);
  const cents = String(Math.abs(minor) % 100).padStart(2, '0');
  return `${minor < 0 ? '-' : ''}${units}.${cents}`;
}

function toAccountResponse(account: Account): AccountResponse {
  return {
    id: account.id,
    name: account.name,
    number: account.number,
    balance: formatMinor(account.balanceMinor),
    currency: account.currency,
  };
}

function toTransactionResponse(
  transaction: Transaction,
  currency: string,
): TransactionResponse {
  return {
    id: transaction.id,
    type: transaction.type,
    amount: formatMinor(transaction.amountMinor),
    currency,
    description: transaction.description,
    occurredAt: transaction.occurredAt,
  };
}
