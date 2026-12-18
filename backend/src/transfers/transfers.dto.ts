import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsBoolean,
  IsNotEmpty,
  IsOptional,
  IsString,
  Matches,
  MaxLength,
} from 'class-validator';

/** Decimal string with up to two decimals, as the money convention says. */
const MONEY = /^\d{1,7}(\.\d{1,2})?$/;

export class BeneficiaryResponse {
  @ApiProperty({ example: 'ben-alex-1' })
  id!: string;

  @ApiProperty({ example: 'Sam Sample' })
  name!: string;

  @ApiProperty({ example: 'CF000000000003' })
  accountNumber!: string;
}

export class BeneficiaryListResponse {
  @ApiProperty({ type: [BeneficiaryResponse] })
  items!: BeneficiaryResponse[];
}

export class CreateBeneficiaryRequest {
  @ApiProperty({ example: 'Sam Sample' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(60)
  name!: string;

  @ApiProperty({
    example: 'CF000000000003',
    description: 'CF followed by 12 digits',
  })
  @Matches(/^CF\d{12}$/)
  accountNumber!: string;
}

export class TransferRequest {
  @ApiProperty({ example: 'acc-alex-main' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(64)
  fromAccountId!: string;

  @ApiPropertyOptional({ description: 'Another account of the same user' })
  @IsOptional()
  @IsString()
  @MaxLength(64)
  toAccountId?: string;

  @ApiPropertyOptional({ description: 'A saved beneficiary' })
  @IsOptional()
  @IsString()
  @MaxLength(64)
  beneficiaryId?: string;

  @ApiProperty({
    example: '50.00',
    description: 'Decimal string, up to two decimals',
  })
  @Matches(MONEY)
  amount!: string;

  @ApiPropertyOptional({ example: 'Dinner' })
  @IsOptional()
  @IsString()
  @MaxLength(80)
  note?: string;
}

export class ScheduledTransferRequest extends TransferRequest {
  @ApiProperty({
    example: '2026-12-31',
    description: 'A future day, YYYY-MM-DD',
  })
  @Matches(/^\d{4}-\d{2}-\d{2}$/)
  executeOn!: string;
}

export class TransferResponse {
  @ApiProperty({ example: 'trf-1' })
  id!: string;

  @ApiProperty({ example: 'acc-alex-main' })
  fromAccountId!: string;

  @ApiProperty({ example: 'Sam Sample' })
  toName!: string;

  @ApiProperty({ example: 'CF000000000003' })
  toAccountNumber!: string;

  @ApiProperty({ example: '50.00' })
  amount!: string;

  @ApiProperty({ example: 'USD' })
  currency!: string;

  @ApiPropertyOptional({ example: 'Dinner' })
  note?: string;

  @ApiProperty({ example: '2026-01-31T12:00:00.000Z' })
  createdAt!: string;
}

export class ScheduledTransferResponse {
  @ApiProperty({ example: 'sch-1' })
  id!: string;

  @ApiProperty({ example: 'acc-alex-main' })
  fromAccountId!: string;

  @ApiProperty({ example: 'Sam Sample' })
  toName!: string;

  @ApiProperty({ example: '50.00' })
  amount!: string;

  @ApiProperty({ example: 'USD' })
  currency!: string;

  @ApiProperty({ example: '2026-12-31' })
  executeOn!: string;
}

export class ScheduledTransferListResponse {
  @ApiProperty({ type: [ScheduledTransferResponse] })
  items!: ScheduledTransferResponse[];
}

export class FlagsResponse {
  @ApiProperty({ description: 'Scheduled transfers (RF-09)' })
  scheduledTransfers!: boolean;
}

export class SetFlagsRequest {
  @ApiProperty()
  @IsBoolean()
  scheduledTransfers!: boolean;
}
