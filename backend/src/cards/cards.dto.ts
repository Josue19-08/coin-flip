import { ApiProperty } from '@nestjs/swagger';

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
