import { createHash } from 'node:crypto';
import { HttpStatus, Injectable } from '@nestjs/common';
import { formatMinor } from '../accounts/accounts.service';
import { Problem } from '../common/problem';
import type { Account, Beneficiary, Transfer } from '../store/models';
import { InMemoryStore } from '../store/in-memory.store';
import type {
  BeneficiaryResponse,
  CreateBeneficiaryRequest,
  ScheduledTransferRequest,
  ScheduledTransferResponse,
  TransferRequest,
  TransferResponse,
} from './transfers.dto';

/** Most a single transfer may move, in cents (5,000.00). */
export const TRANSFER_LIMIT_MINOR = 500_000;

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

interface Destination {
  accountNumber: string;
  name: string;
}

@Injectable()
export class TransfersService {
  constructor(private readonly store: InMemoryStore) {}

  // MARK: Beneficiaries

  beneficiaries(userId: string): BeneficiaryResponse[] {
    return this.store.data.beneficiaries
      .filter((b) => b.userId === userId)
      .map(toBeneficiaryResponse);
  }

  addBeneficiary(
    userId: string,
    body: CreateBeneficiaryRequest,
  ): BeneficiaryResponse {
    const data = this.store.data;
    const target = data.accounts.find((a) => a.number === body.accountNumber);
    if (!target)
      throw new Problem(HttpStatus.UNPROCESSABLE_ENTITY, 'unknown_account');
    if (target.userId === userId) {
      throw new Problem(HttpStatus.UNPROCESSABLE_ENTITY, 'own_account');
    }
    if (
      data.beneficiaries.some(
        (b) => b.userId === userId && b.accountNumber === body.accountNumber,
      )
    ) {
      throw new Problem(HttpStatus.CONFLICT, 'already_saved');
    }
    const beneficiary: Beneficiary = {
      id: `ben-${data.beneficiaries.length + 1}-${Date.now()}`,
      userId,
      name: body.name.trim(),
      accountNumber: body.accountNumber,
    };
    data.beneficiaries.push(beneficiary);
    return toBeneficiaryResponse(beneficiary);
  }

  removeBeneficiary(userId: string, id: string): void {
    const list = this.store.data.beneficiaries;
    const index = list.findIndex((b) => b.id === id && b.userId === userId);
    if (index < 0) throw new Problem(HttpStatus.NOT_FOUND, 'not_found');
    list.splice(index, 1);
  }

  // MARK: Transfers

  /**
   * Moves money once per Idempotency-Key: the same key with the same body returns the first
   * result without moving money again; the same key with another body is refused.
   */
  transfer(
    userId: string,
    key: string | undefined,
    body: TransferRequest,
  ): TransferResponse {
    if (!key || !UUID.test(key)) {
      throw new Problem(HttpStatus.BAD_REQUEST, 'idempotency_key_required');
    }
    const data = this.store.data;
    const requestHash = hashOf(body);
    const seen = data.idempotency.find(
      (r) => r.key === key && r.userId === userId,
    );
    if (seen) {
      if (seen.requestHash !== requestHash) {
        throw new Problem(
          HttpStatus.UNPROCESSABLE_ENTITY,
          'idempotency_key_reused',
        );
      }
      const done = data.transfers.find((t) => t.id === seen.transferId);
      if (done) return toTransferResponse(done);
    }

    const { from, destination, amountMinor } = this.validate(userId, body);
    from.balanceMinor -= amountMinor;
    const receiver = data.accounts.find(
      (a) => a.number === destination.accountNumber,
    );
    if (receiver) receiver.balanceMinor += amountMinor;

    const now = new Date().toISOString();
    const transfer: Transfer = {
      id: `trf-${data.transfers.length + 1}-${Date.now()}`,
      userId,
      fromAccountId: from.id,
      toAccountNumber: destination.accountNumber,
      toName: destination.name,
      amountMinor,
      currency: 'USD',
      note: body.note,
      createdAt: now,
    };
    data.transfers.push(transfer);
    data.transactions.push({
      id: `txn-${transfer.id}-out`,
      accountId: from.id,
      type: 'debit',
      amountMinor,
      description: destination.name,
      occurredAt: now,
    });
    if (receiver) {
      data.transactions.push({
        id: `txn-${transfer.id}-in`,
        accountId: receiver.id,
        type: 'credit',
        amountMinor,
        description: from.name,
        occurredAt: now,
      });
    }
    data.idempotency.push({
      key,
      userId,
      requestHash,
      transferId: transfer.id,
    });
    return toTransferResponse(transfer);
  }

  // MARK: Scheduled transfers (RF-09, behind a flag)

  scheduled(userId: string): ScheduledTransferResponse[] {
    this.requireScheduledTransfers();
    return this.store.data.scheduledTransfers
      .filter((s) => s.userId === userId)
      .map((s) => ({
        id: s.id,
        fromAccountId: s.fromAccountId,
        toName: s.toName,
        amount: formatMinor(s.amountMinor),
        currency: s.currency,
        executeOn: s.executeOn,
      }));
  }

  schedule(
    userId: string,
    body: ScheduledTransferRequest,
  ): ScheduledTransferResponse {
    this.requireScheduledTransfers();
    const today = new Date().toISOString().slice(0, 10);
    if (Number.isNaN(Date.parse(body.executeOn)) || body.executeOn <= today) {
      throw new Problem(HttpStatus.UNPROCESSABLE_ENTITY, 'date_not_in_future');
    }
    const { from, destination, amountMinor } = this.validate(userId, body);
    const data = this.store.data;
    const scheduled = {
      id: `sch-${data.scheduledTransfers.length + 1}-${Date.now()}`,
      userId,
      fromAccountId: from.id,
      toAccountNumber: destination.accountNumber,
      toName: destination.name,
      amountMinor,
      currency: 'USD' as const,
      executeOn: body.executeOn,
    };
    data.scheduledTransfers.push(scheduled);
    return {
      id: scheduled.id,
      fromAccountId: from.id,
      toName: destination.name,
      amount: formatMinor(amountMinor),
      currency: 'USD',
      executeOn: body.executeOn,
    };
  }

  /** The flag is checked here too: the app hiding a button is not a security control (ADR-003). */
  private requireScheduledTransfers(): void {
    if (!this.store.data.flags.scheduledTransfers) {
      throw new Problem(HttpStatus.FORBIDDEN, 'feature_disabled');
    }
  }

  // MARK: Rules

  private validate(
    userId: string,
    body: TransferRequest,
  ): { from: Account; destination: Destination; amountMinor: number } {
    const data = this.store.data;
    // BOLA: the source account must be the user's; another user's looks missing.
    const from = data.accounts.find(
      (a) => a.id === body.fromAccountId && a.userId === userId,
    );
    if (!from) throw new Problem(HttpStatus.NOT_FOUND, 'not_found');

    if (Boolean(body.toAccountId) === Boolean(body.beneficiaryId)) {
      throw new Problem(HttpStatus.BAD_REQUEST, 'validation_failed');
    }
    let destination: Destination;
    if (body.toAccountId) {
      const own = data.accounts.find(
        (a) => a.id === body.toAccountId && a.userId === userId,
      );
      if (!own) throw new Problem(HttpStatus.NOT_FOUND, 'not_found');
      if (own.id === from.id)
        throw new Problem(HttpStatus.UNPROCESSABLE_ENTITY, 'same_account');
      destination = { accountNumber: own.number, name: own.name };
    } else {
      const saved = data.beneficiaries.find(
        (b) => b.id === body.beneficiaryId && b.userId === userId,
      );
      if (!saved) throw new Problem(HttpStatus.NOT_FOUND, 'not_found');
      destination = { accountNumber: saved.accountNumber, name: saved.name };
    }

    const amountMinor = toMinor(body.amount);
    if (amountMinor <= 0)
      throw new Problem(HttpStatus.UNPROCESSABLE_ENTITY, 'invalid_amount');
    if (amountMinor > TRANSFER_LIMIT_MINOR) {
      throw new Problem(HttpStatus.UNPROCESSABLE_ENTITY, 'over_limit');
    }
    if (amountMinor > from.balanceMinor) {
      throw new Problem(HttpStatus.UNPROCESSABLE_ENTITY, 'insufficient_funds');
    }
    return { from, destination, amountMinor };
  }
}

/** "50.5" → 5050, with integer maths only. The DTO already checked the format. */
export function toMinor(amount: string): number {
  const [units, cents = ''] = amount.split('.');
  return Number(units) * 100 + Number(cents.padEnd(2, '0'));
}

function hashOf(body: TransferRequest): string {
  const canonical = JSON.stringify([
    body.fromAccountId,
    body.toAccountId ?? null,
    body.beneficiaryId ?? null,
    toMinor(body.amount),
    body.note ?? null,
  ]);
  return createHash('sha256').update(canonical).digest('hex');
}

function toBeneficiaryResponse(b: Beneficiary): BeneficiaryResponse {
  return { id: b.id, name: b.name, accountNumber: b.accountNumber };
}

function toTransferResponse(t: Transfer): TransferResponse {
  return {
    id: t.id,
    fromAccountId: t.fromAccountId,
    toName: t.toName,
    toAccountNumber: t.toAccountNumber,
    amount: formatMinor(t.amountMinor),
    currency: t.currency,
    note: t.note,
    createdAt: t.createdAt,
  };
}
