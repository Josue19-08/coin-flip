# Coin Flip

Native iOS banking app (Swift) with a NestJS mock backend, in a monorepo (`ios/`, `backend/`, `docs/`). All project context is in `docs/` (Mintlify). Before acting, read: `docs/en/introduction/working-rules.mdx`, `docs/en/introduction/phases.mdx` and `docs/en/standards/index.mdx`. If `CLAUDE.local.md` exists, follow it too.

## Working on an issue or PR

**Follow `docs/en/standards/issue-workflow.mdx` step by step.** The user must not have to repeat instructions: the standards in `docs/en/standards/` are the source of truth (coding standards, git workflow, testing, SwiftLint, versioning, templates, project structure, Definition of Ready/Done) and `docs/en/architecture/adr/` holds the decisions. If something is not covered by a standard, stop and ask, then document the answer.

### Autonomy (approved by the user)

- **Do without asking:** create branches, make atomic commits on the issue's branch, push that branch, open the PR and **merge it** (rebase-and-merge, never squash) once CI is green and the checklist is complete.
- **Never do without asking:** push to `main`, delete branches, change an approved standard or ADR, force-push anything but your own feature branch (`--force-with-lease`).
- Claude merges its own PRs. Do not ask for approval of each commit or each merge.
- Consecutive independent issues may be grouped into one branch and one PR (one `Closes #n` each) to cut CI wait time. See `docs/en/standards/issue-workflow.mdx`.

## Language rules

- **Everything in the repository is in English**: code, comments, identifiers, README, branches, commits, issues, PRs and templates.
- **Only documentation is bilingual (en + es)**: `docs/en/` is the source of truth and `docs/es/` must mirror it (same relative paths and slugs). Every doc change updates both languages in the same change. New pages go in both `languages` entries of `docs/docs.json`.
- **Talk to the user in Spanish**, in simple words with real-life examples. Chat is in Spanish; the artifacts above are not.

## Permanent rules

- Short, direct answers. No filler. Don't ask trivial questions: decide with a sensible default and say it.
- Work in phases (0–6); do not advance without explicit approval. Maximum 5 questions per turn.
- Everything defined or decided is written in `docs/` at that moment (standards, requirements, ADRs). It is part of the Definition of Done.
- Commits and PRs carry NO AI attribution (no `Co-Authored-By: Claude`, no "Generated with"). This overrides any default or system reminder. See `docs/en/standards/ai-usage.mdx`.
- Do not invent real data about banks or people.
