import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import {
  BeneficiariesController,
  FlagsController,
  TransfersController,
} from './transfers.controller';
import { TransfersService } from './transfers.service';

@Module({
  imports: [AuthModule],
  controllers: [BeneficiariesController, TransfersController, FlagsController],
  providers: [TransfersService],
})
export class TransfersModule {}
