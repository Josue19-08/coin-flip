import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
  ApiUnauthorizedResponse,
  ApiTooManyRequestsResponse,
} from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { UserThrottlerGuard } from '../common/user-throttler.guard';
import { AccessTokenGuard } from './access-token.guard';
import type { AuthenticatedRequest } from './access-token.guard';
import {
  LoginRequest,
  ProfileResponse,
  RefreshRequest,
  TokenResponse,
} from './auth.dto';
import { AuthService } from './auth.service';
import { RequireScopes } from './scopes';

@ApiTags('auth')
@Controller('auth')
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Post('login')
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  @ApiTooManyRequestsResponse({ description: 'too_many_requests' })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Sign in with username and password' })
  @ApiOkResponse({ type: TokenResponse })
  @ApiUnauthorizedResponse({ description: 'invalid_credentials' })
  login(@Body() body: LoginRequest): TokenResponse {
    return this.auth.login(body.username, body.password);
  }

  @Post('refresh')
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Get new tokens; the refresh token sent stops working (rotation)',
  })
  @ApiOkResponse({ type: TokenResponse })
  @ApiUnauthorizedResponse({ description: 'invalid_token, token_expired' })
  refresh(@Body() body: RefreshRequest): TokenResponse {
    return this.auth.refresh(body.refreshToken);
  }

  @Get('me')
  @UseGuards(AccessTokenGuard, UserThrottlerGuard)
  @RequireScopes('accounts:read')
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Who is signed in' })
  @ApiOkResponse({ type: ProfileResponse })
  @ApiUnauthorizedResponse({ description: 'invalid_token, token_expired' })
  me(@Req() request: AuthenticatedRequest): ProfileResponse {
    const { username, displayName } = this.auth.user(request.userId ?? '');
    return { username, displayName };
  }
}
