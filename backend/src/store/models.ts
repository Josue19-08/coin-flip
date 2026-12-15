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

export interface Data {
  users: User[];
  accounts: Account[];
  cards: Card[];
  transactions: Transaction[];
  beneficiaries: Beneficiary[];
  sessions: Session[];
}
