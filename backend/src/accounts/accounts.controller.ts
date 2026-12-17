import { Controller, Get, Param, Query, Req, UseGuards } from '@nestjs/common';
import {
  ApiBadRequestResponse,
  ApiBearerAuth,
  ApiNotFoundResponse,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import type { AuthenticatedRequest } from '../auth/access-token.guard';
import { RequireScopes } from '../auth/scopes';
import { UserThrottlerGuard } from '../common/user-throttler.guard';
import {
  AccountListResponse,
  AccountResponse,
  TransactionPageResponse,
  TransactionQuery,
} from './accounts.dto';
import { AccountsService } from './accounts.service';

@ApiTags('accounts')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ description: 'invalid_token, token_expired' })
@UseGuards(AccessTokenGuard, UserThrottlerGuard)
@RequireScopes('accounts:read')
@Controller('accounts')
export class AccountsController {
  constructor(private readonly accounts: AccountsService) {}

  @Get()
  @ApiOperation({ summary: "The signed-in user's accounts" })
  @ApiOkResponse({ type: AccountListResponse })
  list(@Req() request: AuthenticatedRequest): AccountListResponse {
    return { items: this.accounts.list(request.userId ?? '') };
  }

  @Get(':id')
  @ApiOperation({ summary: 'One account of the signed-in user' })
  @ApiOkResponse({ type: AccountResponse })
  @ApiNotFoundResponse({
    description: 'not_found (also for other users’ accounts)',
  })
  get(
    @Req() request: AuthenticatedRequest,
    @Param('id') id: string,
  ): AccountResponse {
    return this.accounts.get(request.userId ?? '', id);
  }

  @Get(':id/transactions')
  @ApiOperation({
    summary: 'Transactions of one account, newest first, by cursor',
  })
  @ApiOkResponse({ type: TransactionPageResponse })
  @ApiNotFoundResponse({
    description: 'not_found (also for other users’ accounts)',
  })
  @ApiBadRequestResponse({ description: 'validation_failed, invalid_cursor' })
  transactions(
    @Req() request: AuthenticatedRequest,
    @Param('id') id: string,
    @Query() query: TransactionQuery,
  ): TransactionPageResponse {
    return this.accounts.transactions(request.userId ?? '', id, query);
  }
}
