import { ApiProperty } from '@nestjs/swagger';
import { IsNotEmpty, IsString, Matches, MaxLength } from 'class-validator';

export class CardResponse {
  @ApiProperty({ example: 'card-alex' })
  id!: string;

  @ApiProperty({ example: 'acc-alex-main' })
  accountId!: string;

  @ApiProperty({
    example: '1234',
    description:
      'Only the last 4 digits: the full number never leaves the server',
  })
  last4!: string;

  @ApiProperty()
  blocked!: boolean;
}

export class CardListResponse {
  @ApiProperty({ type: [CardResponse] })
  items!: CardResponse[];
}

export class PublicBlockRequest {
  @ApiProperty({ example: 'alex.demo' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(64)
  username!: string;

  @ApiProperty({ example: '1234' })
  @Matches(/^\d{4}$/)
  last4!: string;
}

export class PublicBlockResponse {
  @ApiProperty({
    example: 'received',
    description:
      'Always the same answer, whether or not the data matched (no enumeration)',
  })
  status!: 'received';
}
