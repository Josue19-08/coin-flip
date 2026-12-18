import {
  Body,
  Controller,
  Delete,
  Get,
  Headers,
  HttpCode,
  HttpStatus,
  Param,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBadRequestResponse,
  ApiBearerAuth,
  ApiConflictResponse,
  ApiCreatedResponse,
  ApiForbiddenResponse,
  ApiHeader,
  ApiNoContentResponse,
  ApiNotFoundResponse,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
  ApiUnauthorizedResponse,
  ApiUnprocessableEntityResponse,
} from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import type { AuthenticatedRequest } from '../auth/access-token.guard';
import { RequireScopes } from '../auth/scopes';
import { UserThrottlerGuard } from '../common/user-throttler.guard';
import { InMemoryStore } from '../store/in-memory.store';
import {
  BeneficiaryListResponse,
  BeneficiaryResponse,
  CreateBeneficiaryRequest,
  FlagsResponse,
  ScheduledTransferListResponse,
  ScheduledTransferRequest,
  ScheduledTransferResponse,
  TransferRequest,
  TransferResponse,
} from './transfers.dto';
import { TransfersService } from './transfers.service';

@ApiTags('beneficiaries')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ description: 'invalid_token, token_expired' })
@UseGuards(AccessTokenGuard, UserThrottlerGuard)
@Controller('beneficiaries')
export class BeneficiariesController {
  constructor(private readonly transfers: TransfersService) {}

  @Get()
  @RequireScopes('accounts:read')
  @ApiOperation({ summary: "The signed-in user's saved beneficiaries" })
  @ApiOkResponse({ type: BeneficiaryListResponse })
  list(@Req() request: AuthenticatedRequest): BeneficiaryListResponse {
    return { items: this.transfers.beneficiaries(request.userId ?? '') };
  }

  @Post()
  @RequireScopes('transfer:write')
  @ApiOperation({ summary: 'Save a beneficiary by account number' })
  @ApiCreatedResponse({ type: BeneficiaryResponse })
  @ApiUnprocessableEntityResponse({
    description: 'unknown_account, own_account',
  })
  @ApiConflictResponse({ description: 'already_saved' })
  add(
    @Req() request: AuthenticatedRequest,
    @Body() body: CreateBeneficiaryRequest,
  ): BeneficiaryResponse {
    return this.transfers.addBeneficiary(request.userId ?? '', body);
  }

  @Delete(':id')
  @RequireScopes('transfer:write')
  @HttpCode(HttpStatus.NO_CONTENT)
  @ApiOperation({ summary: 'Remove a saved beneficiary' })
  @ApiNoContentResponse()
  @ApiNotFoundResponse({
    description: 'not_found (also for other users’ beneficiaries)',
  })
  remove(@Req() request: AuthenticatedRequest, @Param('id') id: string): void {
    this.transfers.removeBeneficiary(request.userId ?? '', id);
  }
}

@ApiTags('transfers')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ description: 'invalid_token, token_expired' })
@UseGuards(AccessTokenGuard, UserThrottlerGuard)
@RequireScopes('transfer:write')
@Controller('transfers')
export class TransfersController {
  constructor(private readonly transfers: TransfersService) {}

  @Post()
  @ApiOperation({
    summary: 'Move money; the same Idempotency-Key never moves it twice',
  })
  @ApiHeader({
    name: 'Idempotency-Key',
    required: true,
    description: 'A UUID per transfer, reused on retries',
  })
  @ApiCreatedResponse({ type: TransferResponse })
  @ApiBadRequestResponse({
    description: 'idempotency_key_required, validation_failed',
  })
  @ApiNotFoundResponse({
    description: 'not_found (accounts and beneficiaries of other users too)',
  })
  @ApiUnprocessableEntityResponse({
    description:
      'invalid_amount, over_limit, insufficient_funds, same_account, idempotency_key_reused',
  })
  transfer(
    @Req() request: AuthenticatedRequest,
    @Headers('idempotency-key') key: string | undefined,
    @Body() body: TransferRequest,
  ): TransferResponse {
    return this.transfers.transfer(request.userId ?? '', key, body);
  }

  @Get('scheduled')
  @ApiOperation({
    summary:
      'Scheduled transfers (only while the scheduledTransfers flag is on)',
  })
  @ApiOkResponse({ type: ScheduledTransferListResponse })
  @ApiForbiddenResponse({ description: 'feature_disabled' })
  scheduled(
    @Req() request: AuthenticatedRequest,
  ): ScheduledTransferListResponse {
    return { items: this.transfers.scheduled(request.userId ?? '') };
  }

  @Post('scheduled')
  @ApiOperation({
    summary: 'Schedule a transfer for a future day (flag scheduledTransfers)',
  })
  @ApiCreatedResponse({ type: ScheduledTransferResponse })
  @ApiForbiddenResponse({ description: 'feature_disabled' })
  @ApiUnprocessableEntityResponse({
    description: 'date_not_in_future and the transfer errors',
  })
  schedule(
    @Req() request: AuthenticatedRequest,
    @Body() body: ScheduledTransferRequest,
  ): ScheduledTransferResponse {
    return this.transfers.schedule(request.userId ?? '', body);
  }
}

@ApiTags('flags')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ description: 'invalid_token, token_expired' })
@UseGuards(AccessTokenGuard, UserThrottlerGuard)
@RequireScopes('accounts:read')
@Controller('flags')
export class FlagsController {
  constructor(private readonly store: InMemoryStore) {}

  @Get()
  @ApiOperation({ summary: 'Feature flags for the app (ADR-003)' })
  @ApiOkResponse({ type: FlagsResponse })
  flags(): FlagsResponse {
    return { ...this.store.data.flags };
  }
}
