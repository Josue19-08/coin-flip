/** Amounts are integer minor units (cents) so sums never lose precision. */
export interface User {
  id: string;
  username: string;
  displayName: string;
  passwordSalt: string;
  passwordHash: string;
}

export interface Account {
  id: string;
  userId: string;
  name: string;
  number: string;
  currency: 'USD';
  balanceMinor: number;
}

export interface Card {
  id: string;
  userId: string;
  accountId: string;
  number: string;
  blocked: boolean;
}

export interface Transaction {
  id: string;
  accountId: string;
  type: 'credit' | 'debit';
  amountMinor: number;
  description: string;
  /** ISO 8601, UTC. */
  occurredAt: string;
}

export interface Beneficiary {
  id: string;
  userId: string;
  name: string;
  accountNumber: string;
}

export interface Session {
  userId: string;
  kind: 'access' | 'refresh';
  scopes: string[];
  /** SHA-256 of the token: the token itself is never kept. */
  tokenHash: string;
  /** Milliseconds since the epoch. */
  expiresAt: number;
  /** Set when a refresh token is exchanged. A second use means it was copied. */
  usedAt?: number;
}

export interface Transfer {
  id: string;
  userId: string;
  fromAccountId: string;
  /** Number of the account that received the money. */
  toAccountNumber: string;
  toName: string;
  amountMinor: number;
  currency: 'USD';
  note?: string;
  /** ISO 8601, UTC. */
  createdAt: string;
}

export interface ScheduledTransfer {
  id: string;
  userId: string;
  fromAccountId: string;
  toAccountNumber: string;
  toName: string;
  amountMinor: number;
  currency: 'USD';
  /** Day it will run, YYYY-MM-DD. */
  executeOn: string;
}

/** A transfer request already handled, by its Idempotency-Key. */
export interface IdempotencyRecord {
  key: string;
  userId: string;
  /** SHA-256 of the request body: the same key with another body is refused. */
  requestHash: string;
  transferId: string;
}

export interface Flags {
  scheduledTransfers: boolean;
}

export interface Data {
  users: User[];
  accounts: Account[];
  cards: Card[];
  transactions: Transaction[];
  beneficiaries: Beneficiary[];
  sessions: Session[];
  transfers: Transfer[];
  scheduledTransfers: ScheduledTransfer[];
  idempotency: IdempotencyRecord[];
  flags: Flags;
}
