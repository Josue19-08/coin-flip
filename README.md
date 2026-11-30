<div align="center">

<img src="docs/brand/coin-flip-icon-light.png" alt="Coin Flip logo" width="112">

# Coin Flip

**A native iOS banking app with a NestJS mock backend.**
Fictional data, production-grade practices.

![Platform](https://img.shields.io/badge/platform-iOS%2018%2B-16181D?style=flat-square)
![Swift](https://img.shields.io/badge/Swift-6-16181D?style=flat-square)
![UI](https://img.shields.io/badge/UI-SwiftUI%20%2B%20UIKit-16181D?style=flat-square)
![Backend](https://img.shields.io/badge/backend-NestJS-16181D?style=flat-square)
![Status](https://img.shields.io/badge/status-planning%20complete-5B6270?style=flat-square)

</div>

---

## Overview

Coin Flip is a mobile banking app built end to end the way a real product would be: documented standards, recorded architecture decisions, a security baseline mapped to OWASP MASVS, automated tests and a delivery pipeline. A NestJS mock backend provides the API and an OAuth2 login. **All data is fictional; no real bank or person is represented.**

## Features

| Area | What it does |
|------|--------------|
| **Secure access** | Username login through OAuth2 + PKCE in a system web session, tokens in the Keychain, Face ID unlock with PIN fallback, lock after inactivity |
| **Accounts** | Balances and transaction history with cursor pagination and filters |
| **Transfers** | Between own accounts or saved beneficiaries, step-up confirmation, retry-safe (idempotent), receipt, scheduled transfers behind a feature flag |
| **Cards** | View masked cards, block and unblock, block from the login screen |
| **Quick access** | USD exchange rate, draggable edge tab with a quick panel, help and ATM list |
| **Quality** | es/en localization, accessibility, typed errors, structured logging without sensitive data |

The full list is in the [functional requirements](docs/en/app/functional.mdx).

## Tech stack

| Layer | Choices |
|-------|---------|
| **iOS** | Swift 6 (strict concurrency), SwiftUI with UIKit components, `@Observable`, async/await, iOS 18+ |
| **Architecture** | MVVM + domain layer + repositories, manual dependency injection, feature modules as local Swift packages |
| **Interop** | One Objective-C module used from Swift |
| **Backend** | NestJS (TypeScript), in-memory data, OAuth2 server with PKCE, OpenAPI contract |
| **Testing** | Swift Testing, XCTest, snapshot tests, `URLProtocol` integration tests |
| **Quality** | SwiftLint, swift-format, GitHub Actions |
| **Delivery** | fastlane to internal TestFlight, versions from Conventional Commits |

## Architecture

```mermaid
flowchart TD
  App["App (composition root)"] --> Features
  Features --> Core
  Features --> Networking
  Features --> AppSecurity
  Networking --> Core
  AppSecurity --> Core
  App --> Masking["LegacyMasking (Objective-C)"]
  Networking -- "HTTPS + pinned key" --> Backend["NestJS mock (OAuth2 + PKCE)"]
```

Dependencies point inward and features never import each other. Every decision is recorded as an ADR: see the [architecture overview](docs/en/architecture/overview.mdx) and the [ADR log](docs/en/architecture/adr/index.mdx).

## Repository structure

```
coin-flip/
├── ios/        # iOS app and local Swift packages
├── backend/    # NestJS mock backend
├── docs/       # Documentation site (Mintlify), English and Spanish
└── .github/    # Issue and pull request templates
```

## Documentation

The documentation is bilingual: English in `docs/en/` (source of truth) and Spanish in `docs/es/`.

| Section | Contents |
|---------|----------|
| [Scope](docs/en/introduction/scope.mdx) | What is built and what is out of scope |
| [Requirements](docs/en/app/functional.mdx) | Functional, non-functional and [security baseline](docs/en/app/security.mdx) |
| [Standards](docs/en/standards/index.mdx) | Code, Git, testing, design, accessibility, logging, API contract |
| [Architecture](docs/en/architecture/overview.mdx) | Modules and decision records |
| [Backlog](docs/en/backlog/index.mdx) | Epics and stories, also tracked as [issues](../../issues) |

To preview the site locally (Node 20.17+, not Node 25):

```bash
npm i -g mint        # once
cd docs
mint dev             # http://localhost:3000 (falls back to 3001 if busy)
mint broken-links    # check links
```

## Mock backend

```bash
cd backend
npm install
npm start            # http://localhost:8080/v1/health
```

See [`backend/README.md`](backend/README.md) for tests and configuration.

## Project status

Documentation, standards, architecture decisions and the backlog are complete. Implementation has not started: it begins with epic E0 (foundations). Work is planned in [eight iterations](docs/en/backlog/iterations.mdx) and tracked as [milestones](../../milestones).

## Contributing

- Work follows GitHub Flow: one issue, one branch (`type/issue-description`), one pull request.
- Commits are atomic and use Conventional Commits.
- Pull requests need green CI and use the [template](.github/PULL_REQUEST_TEMPLATE.md).
- Everything in the repository is in English; documentation changes must update both languages.

See the [issue workflow](docs/en/standards/issue-workflow.mdx), [Git workflow](docs/en/standards/git-workflow.mdx) and [Definition of Done](docs/en/standards/definition-of-done.mdx).
