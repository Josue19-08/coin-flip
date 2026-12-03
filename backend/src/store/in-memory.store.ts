import { Injectable } from '@nestjs/common';
import type { Data } from './models';
import { createSeed } from './seed';

/** The whole "database" of the mock. It is lost on restart, on purpose. */
@Injectable()
export class InMemoryStore {
  private current: Data = createSeed();

  get data(): Data {
    return this.current;
  }

  reset(): void {
    this.current = createSeed();
  }
}
