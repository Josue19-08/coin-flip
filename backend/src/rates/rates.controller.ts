import { Controller, Get, Header } from '@nestjs/common';
import { ApiOkResponse, ApiOperation, ApiTags } from '@nestjs/swagger';
import { UsdRateResponse } from './rates.response';

/** Public and read-only: no session, no user data, so nothing to protect beyond the global rate limit. */
@ApiTags('rates')
@Controller('rates')
export class RatesController {
  private readonly startedAt = new Date().toISOString();

  @Get('usd')
  @Header('Cache-Control', 'public, max-age=60')
  @ApiOperation({ summary: 'Sample USD exchange rate, without signing in' })
  @ApiOkResponse({ type: UsdRateResponse })
  usd(): UsdRateResponse {
    return {
      currency: 'USD',
      buy: '512.40',
      sell: '518.90',
      changePercent: '0.3',
      updatedAt: this.startedAt,
      sample: true,
    };
  }
}
