import {
  Controller,
  HttpCode,
  HttpStatus,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiNoContentResponse, ApiOperation, ApiTags } from '@nestjs/swagger';
import { InMemoryStore } from '../store/in-memory.store';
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
}
