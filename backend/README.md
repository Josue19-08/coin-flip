# Coin Flip mock API

NestJS mock backend for the Coin Flip iOS app. All data is fictional.

```bash
npm install
npm start            # http://localhost:8080/v1/health
npm run start:dev    # watch mode
npm run lint
npm run openapi:generate  # regenerate openapi.yaml after API changes
npm test             # unit tests
npm run test:e2e     # end-to-end tests
```

- Configuration comes from environment variables (see `.env.example`). `PORT` defaults to 8080.
- Every request gets an `X-Request-Id` (the app's, if valid, or a new UUID). It is returned in the response and included in every log line, written as one JSON object per line.
- Never log tokens, passwords, PINs or full account numbers. See `docs/en/standards/logging.mdx`.

## Demo data

Data lives in memory and is rebuilt from `src/store/seed.ts` on every start. Demo users: `alex.demo` and `sam.demo`, password `coinflip-demo` (fictional, local mock only).

Restore the seed without restarting: `curl -X POST http://localhost:8080/v1/dev/reset`. The route answers 404 when `NODE_ENV=production`.

## Sign-in

| Route | Body or header | Answer |
|---|---|---|
| `POST /v1/auth/login` | `username`, `password` | `accessToken` (15 min), `refreshToken` (7 days), `expiresIn` |
| `POST /v1/auth/refresh` | `refreshToken` | new `accessToken`, new `refreshToken`, `expiresIn`; the token sent stops working |
| `GET /v1/auth/me` | `Authorization: Bearer <accessToken>` | `username`, `displayName` |

Errors are `application/problem+json` with a stable `code`: `invalid_credentials`, `invalid_token`, `token_expired`.

```bash
curl -X POST http://localhost:8080/v1/auth/login -H 'Content-Type: application/json' \
  -d '{"username":"alex.demo","password":"coinflip-demo"}'
```

## Accounts

All need `Authorization: Bearer <accessToken>` with the `accounts:read` scope. Money is a decimal string plus `currency`.

| Route | Query | Answer |
|---|---|---|
| `GET /v1/accounts` | — | `items`: `id`, `name`, `number`, `balance`, `currency` |
| `GET /v1/accounts/:id` | — | one account |
| `GET /v1/accounts/:id/transactions` | `cursor`, `limit` (1–50, default 20), `type` (`credit`/`debit`), `from`, `to` (ISO 8601, inclusive) | `items` newest first, `nextCursor` (`null` on the last page) |

Another user's account answers 404 `not_found`, like a missing one, so the answer never confirms that an id exists (BOLA). A cursor the server did not make answers 400 `invalid_cursor`.

## Beneficiaries, transfers and flags

| Route | Scope | Body or header | Answer |
|---|---|---|---|
| `GET /v1/beneficiaries` | `accounts:read` | — | `items`: `id`, `name`, `accountNumber` |
| `POST /v1/beneficiaries` | `transfer:write` | `name`, `accountNumber` (`CF` + 12 digits) | the beneficiary; `unknown_account`, `own_account`, `already_saved` |
| `DELETE /v1/beneficiaries/:id` | `transfer:write` | — | 204 |
| `POST /v1/transfers` | `transfer:write` | header `Idempotency-Key` (UUID); `fromAccountId`, `toAccountId` **or** `beneficiaryId`, `amount` (`"50.00"`), `note` | the transfer |
| `GET`/`POST /v1/transfers/scheduled` | `transfer:write` | `executeOn` (future `YYYY-MM-DD`) plus the transfer fields | only while the flag is on, else 403 `feature_disabled` |
| `GET /v1/flags` | `accounts:read` | — | `scheduledTransfers` |

- **Idempotency:** the same `Idempotency-Key` with the same body returns the first transfer and moves no money; with another body it answers 422 `idempotency_key_reused`. Without a UUID key: 400 `idempotency_key_required`.
- **Rules:** amount above 0, at most 5,000.00 per transfer and within the balance (`invalid_amount`, `over_limit`, `insufficient_funds`); accounts and beneficiaries of other users answer 404.
- **Flags:** `scheduledTransfers` starts off. Switch it locally with `curl -X POST http://localhost:8080/v1/dev/flags -H 'Content-Type: application/json' -d '{"scheduledTransfers":true}'` (404 in production).

## Cards

| Route | Auth | Body | Answer |
|---|---|---|---|
| `GET /v1/cards` | `accounts:read` | — | `items`: `id`, `accountId`, `last4`, `blocked` (never the full number) |
| `POST /v1/cards/:id/block` and `/unblock` | `cards:write` | — | the card; another user's card is 404 |
| `POST /v1/cards/block` | **none** | `username`, `last4` | always 202 `{"status":"received"}`; blocks only if both match; 5 tries a minute per IP; there is no unblock without a session |

## Exchange rate

| Route | Auth | Answer |
|---|---|---|
| `GET /v1/rates/usd` | **none** | `currency`, `buy`, `sell`, `changePercent` (decimal strings), `updatedAt`, `sample: true`; sample values, cached 60 s |

## Security controls

- **Rate limits** per minute: 100 per IP and route; login 5 and refresh 10; signed-in routes are also counted per user. Over the limit: 429 `too_many_requests`.
- **Validation:** only declared fields are accepted, otherwise 400 `validation_failed`.
- **Scopes:** tokens carry `accounts:read`, `transfer:write`, `cards:write`; a missing one answers 403 `insufficient_scope`.
- **Refresh token rotation:** each refresh token works once. Sending a used one again ends every session of that user (it was copied).
- Security headers with `helmet`; CORS stays disabled.

## HTTPS

```bash
./scripts/generate-cert.sh
TLS_CERT_PATH=certs/localhost.pem TLS_KEY_PATH=certs/localhost-key.pem npm start
curl --cacert certs/localhost.pem https://localhost:8080/v1/health
```

### Certificate pins for the iOS app

The app only trusts a server whose public key is in its list of two pins (ADR-005). `generate-cert.sh` reuses the existing key, so renewing the certificate keeps the pin, and prints both pins. Print a pin with:

```bash
./scripts/print-pin.sh certs/localhost.pem      # current key
./scripts/print-pin.sh backup-key.pem           # backup key kept offline
```
