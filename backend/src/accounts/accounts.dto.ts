import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsIn,
  IsISO8601,
  IsOptional,
  IsString,
  Matches,
  MaxLength,
} from 'class-validator';

export class AccountResponse {
  @ApiProperty({ example: 'acc-alex-main' })
  id!: string;

  @ApiProperty({ example: 'Everyday' })
  name!: string;

  @ApiProperty({ example: 'CF000000000001' })
  number!: string;

  @ApiProperty({ example: '1250.40', description: 'Decimal string' })
  balance!: string;

  @ApiProperty({ example: 'USD' })
  currency!: string;
}

export class AccountListResponse {
  @ApiProperty({ type: [AccountResponse] })
  items!: AccountResponse[];
}

export class TransactionResponse {
  @ApiProperty({ example: 'txn-acc-alex-main-1' })
  id!: string;

  @ApiProperty({ enum: ['credit', 'debit'] })
  type!: 'credit' | 'debit';

  @ApiProperty({
    example: '4.50',
    description: 'Decimal string, always positive',
  })
  amount!: string;

  @ApiProperty({ example: 'USD' })
  currency!: string;

  @ApiProperty({ example: 'Coffee' })
  description!: string;

  @ApiProperty({ example: '2026-01-31T12:00:00.000Z' })
  occurredAt!: string;
}

export class TransactionPageResponse {
  @ApiProperty({ type: [TransactionResponse] })
  items!: TransactionResponse[];

  @ApiProperty({
    type: String,
    nullable: true,
    description: 'Pass as `cursor` to get the next page; null on the last page',
  })
  nextCursor!: string | null;
}

/** Query strings arrive as text, so numbers and dates are checked as text here. */
export class TransactionQuery {
  @ApiPropertyOptional({ description: 'From the previous page' })
  @IsOptional()
  @IsString()
  @MaxLength(200)
  cursor?: string;

  @ApiPropertyOptional({ description: 'Page size, 1 to 50 (default 20)' })
  @IsOptional()
  @Matches(/^\d{1,2}$/)
  limit?: string;

  @ApiPropertyOptional({ enum: ['credit', 'debit'] })
  @IsOptional()
  @IsIn(['credit', 'debit'])
  type?: 'credit' | 'debit';

  @ApiPropertyOptional({ description: 'ISO 8601, inclusive' })
  @IsOptional()
  @IsISO8601()
  from?: string;

  @ApiPropertyOptional({ description: 'ISO 8601, inclusive' })
  @IsOptional()
  @IsISO8601()
  to?: string;
}
