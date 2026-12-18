import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiAcceptedResponse,
  ApiBearerAuth,
  ApiNotFoundResponse,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
  ApiTooManyRequestsResponse,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { AccessTokenGuard } from '../auth/access-token.guard';
import type { AuthenticatedRequest } from '../auth/access-token.guard';
import { RequireScopes } from '../auth/scopes';
import { UserThrottlerGuard } from '../common/user-throttler.guard';
import {
  CardListResponse,
  CardResponse,
  PublicBlockRequest,
  PublicBlockResponse,
} from './cards.dto';
import { CardsService } from './cards.service';

@ApiTags('cards')
@Controller('cards')
export class CardsController {
  constructor(private readonly cards: CardsService) {}

  @Get()
  @UseGuards(AccessTokenGuard, UserThrottlerGuard)
  @RequireScopes('accounts:read')
  @ApiBearerAuth()
  @ApiOperation({ summary: "The signed-in user's cards (last 4 digits only)" })
  @ApiOkResponse({ type: CardListResponse })
  @ApiUnauthorizedResponse({ description: 'invalid_token, token_expired' })
  list(@Req() request: AuthenticatedRequest): CardListResponse {
    return { items: this.cards.list(request.userId ?? '') };
  }

  /** Without a session: only blocking, always the same answer, 5 tries a minute (OWASP API2/API4/API6). */
  @Post('block')
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  @HttpCode(HttpStatus.ACCEPTED)
  @ApiOperation({
    summary: 'Block a card without signing in: username + last 4 digits',
  })
  @ApiAcceptedResponse({ type: PublicBlockResponse })
  @ApiTooManyRequestsResponse({ description: 'too_many_requests' })
  blockWithoutSession(@Body() body: PublicBlockRequest): PublicBlockResponse {
    this.cards.blockWithoutSession(body.username, body.last4);
    return { status: 'received' };
  }

  @Post(':id/block')
  @HttpCode(HttpStatus.OK)
  @UseGuards(AccessTokenGuard, UserThrottlerGuard)
  @RequireScopes('cards:write')
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Block one of the signed-in user’s cards' })
  @ApiOkResponse({ type: CardResponse })
  @ApiNotFoundResponse({
    description: 'not_found (also for other users’ cards)',
  })
  block(
    @Req() request: AuthenticatedRequest,
    @Param('id') id: string,
  ): CardResponse {
    return this.cards.setBlocked(request.userId ?? '', id, true);
  }

  @Post(':id/unblock')
  @HttpCode(HttpStatus.OK)
  @UseGuards(AccessTokenGuard, UserThrottlerGuard)
  @RequireScopes('cards:write')
  @ApiBearerAuth()
  @ApiOperation({
    summary: 'Unblock a card: only with a session, never pre-login',
  })
  @ApiOkResponse({ type: CardResponse })
  @ApiNotFoundResponse({
    description: 'not_found (also for other users’ cards)',
  })
  unblock(
    @Req() request: AuthenticatedRequest,
    @Param('id') id: string,
  ): CardResponse {
    return this.cards.setBlocked(request.userId ?? '', id, false);
  }
}
