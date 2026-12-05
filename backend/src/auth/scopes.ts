import { SetMetadata } from '@nestjs/common';

export const SCOPES = [
  'accounts:read',
  'transfer:write',
  'cards:write',
] as const;
export type Scope = (typeof SCOPES)[number];

export const REQUIRED_SCOPES = 'requiredScopes';

/** The token must hold every one of these scopes. */
export const RequireScopes = (...scopes: Scope[]) =>
  SetMetadata(REQUIRED_SCOPES, scopes);
