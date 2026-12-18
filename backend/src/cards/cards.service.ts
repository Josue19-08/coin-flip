import { HttpStatus, Injectable } from '@nestjs/common';
import { Problem } from '../common/problem';
import type { Card } from '../store/models';
import { InMemoryStore } from '../store/in-memory.store';
import type { CardResponse } from './cards.dto';

@Injectable()
export class CardsService {
  constructor(private readonly store: InMemoryStore) {}

  list(userId: string): CardResponse[] {
    return this.store.data.cards
      .filter((c) => c.userId === userId)
      .map(toCardResponse);
  }

  setBlocked(userId: string, cardId: string, blocked: boolean): CardResponse {
    // BOLA: another user's card answers like a missing one.
    const card = this.store.data.cards.find(
      (c) => c.id === cardId && c.userId === userId,
    );
    if (!card) throw new Problem(HttpStatus.NOT_FOUND, 'not_found');
    card.blocked = blocked;
    return toCardResponse(card);
  }
}

function toCardResponse(card: Card): CardResponse {
  return {
    id: card.id,
    accountId: card.accountId,
    last4: card.number.slice(-4),
    blocked: card.blocked,
  };
}
