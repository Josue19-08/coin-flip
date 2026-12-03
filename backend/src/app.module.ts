import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { DevModule } from './dev/dev.module';
import { HealthModule } from './health/health.module';
import { StoreModule } from './store/store.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
    StoreModule,
    HealthModule,
    DevModule,
  ],
})
export class AppModule {}
