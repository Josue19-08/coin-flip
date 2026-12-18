import {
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
import { CardListResponse, CardResponse } from './cards.dto';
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
  @ApiOperation({ summary: 'Unblock one of the signed-in user’s cards' })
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
