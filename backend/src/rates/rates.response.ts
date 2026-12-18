import { ApiProperty } from '@nestjs/swagger';

/** Fictional USD rate in local currency units; amounts are decimal strings like every other amount. */
export class UsdRateResponse {
  @ApiProperty({ enum: ['USD'], example: 'USD' })
  currency!: 'USD';

  @ApiProperty({
    example: '512.40',
    description: 'Local currency the bank pays for 1 USD',
  })
  buy!: string;

  @ApiProperty({
    example: '518.90',
    description: 'Local currency the bank charges for 1 USD',
  })
  sell!: string;

  @ApiProperty({
    example: '0.3',
    description: 'Change since yesterday, in percent',
  })
  changePercent!: string;

  @ApiProperty({ example: '2026-12-18T14:00:00.000Z' })
  updatedAt!: string;

  @ApiProperty({
    example: true,
    description: 'Always true: sample values, not market data',
  })
  sample!: true;
}
