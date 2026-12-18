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

  /**
   * Pre-login block (RF-14): blocks only when the username and the last 4 digits match, and says
   * nothing either way, so the answer never tells whether a user or a card exists.
   */
  blockWithoutSession(username: string, last4: string): void {
    const user = this.store.data.users.find((u) => u.username === username);
    if (!user) return;
    for (const card of this.store.data.cards) {
      if (card.userId === user.id && card.number.endsWith(last4)) {
        card.blocked = true;
      }
    }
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
