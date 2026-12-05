import { ApiProperty } from '@nestjs/swagger';
import { IsNotEmpty, IsString, MaxLength } from 'class-validator';

export class LoginRequest {
  @ApiProperty({ example: 'alex.demo' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(64)
  username!: string;

  @ApiProperty({ example: 'coinflip-demo' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(128)
  password!: string;
}

export class RefreshRequest {
  @ApiProperty()
  @IsString()
  @IsNotEmpty()
  @MaxLength(128)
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
