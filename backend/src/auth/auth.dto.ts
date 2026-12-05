import { ApiProperty } from '@nestjs/swagger';

export class LoginRequest {
  @ApiProperty({ example: 'alex.demo' })
  username!: string;

  @ApiProperty({ example: 'coinflip-demo' })
  password!: string;
}

export class RefreshRequest {
  @ApiProperty()
  refreshToken!: string;
}

export class AccessTokenResponse {
  @ApiProperty()
  accessToken!: string;

  @ApiProperty({ description: 'Seconds until the access token expires' })
  expiresIn!: number;
}

export class TokenResponse extends AccessTokenResponse {
  @ApiProperty()
  refreshToken!: string;
}

export class ProfileResponse {
  @ApiProperty({ example: 'alex.demo' })
  username!: string;

  @ApiProperty({ example: 'Alex Demo' })
  displayName!: string;
}
