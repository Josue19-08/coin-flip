import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { APP_GUARD } from '@nestjs/core';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import { AccountsModule } from './accounts/accounts.module';
import { AuthModule } from './auth/auth.module';
import { CardsModule } from './cards/cards.module';
import { DevModule } from './dev/dev.module';
import { HealthModule } from './health/health.module';
import { RatesModule } from './rates/rates.module';
import { StoreModule } from './store/store.module';
import { TransfersModule } from './transfers/transfers.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
    ThrottlerModule.forRoot([{ ttl: 60_000, limit: 100 }]),
    StoreModule,
    HealthModule,
    DevModule,
    AuthModule,
    AccountsModule,
    TransfersModule,
    CardsModule,
    RatesModule,
  ],
  providers: [{ provide: APP_GUARD, useClass: ThrottlerGuard }],
})
export class AppModule {}
