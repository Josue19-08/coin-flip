import {
  Body,
  Controller,
  HttpCode,
  HttpStatus,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiNoContentResponse, ApiOperation, ApiTags } from '@nestjs/swagger';
import { InMemoryStore } from '../store/in-memory.store';
import { SetFlagsRequest } from '../transfers/transfers.dto';
import { DevOnlyGuard } from './dev-only.guard';

@ApiTags('dev')
@Controller('dev')
@UseGuards(DevOnlyGuard)
export class DevController {
  constructor(private readonly store: InMemoryStore) {}

  @Post('reset')
  @HttpCode(HttpStatus.NO_CONTENT)
  @ApiOperation({
    summary: 'Restore the seed data (not available in production)',
  })
  @ApiNoContentResponse()
  reset(): void {
    this.store.reset();
  }

  @Post('flags')
  @HttpCode(HttpStatus.NO_CONTENT)
  @ApiOperation({
    summary: 'Switch feature flags (not available in production)',
  })
  @ApiNoContentResponse()
  setFlags(@Body() body: SetFlagsRequest): void {
    this.store.data.flags = { scheduledTransfers: body.scheduledTransfers };
  }
}
