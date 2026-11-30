# Coin Flip

A native iOS mobile banking app with fictional data, plus its NestJS mock backend.

Documentation lives in [`docs/`](docs/), is built with [Mintlify](https://mintlify.com/docs) and is bilingual (English in `docs/en/`, Spanish in `docs/es/`).

## Preview the documentation

Requires Node 20.17+ (not Node 25).

```bash
npm i -g mint        # once
cd docs
mint dev             # opens http://localhost:3000 (falls back to 3001 if busy)
```

Use the language selector in the site to switch between English and Spanish.

To check for broken links: `mint broken-links` (inside `docs/`).
