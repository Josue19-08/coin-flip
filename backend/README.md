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
