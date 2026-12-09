# tennis-baller

iPhone app for tennis ball image recognition and autonomous/assisted ball picker control.

## Shared Multi-Conversation Memory
This repository uses a git-backed tiered memory system so multiple Antigravity conversations can stay in sync:

- **[`AGENTS.md`](./AGENTS.md)** — Tier 1 always-on core memory & sync protocol.
- **[`memory/working.md`](./memory/working.md)** — Tier 2 short-term working memory (active tasks, blockers, handoffs).
- **[`memory/long-term/`](./memory/long-term/)** — Tier 3 long-term architecture, hardware specs, and conventions.
- **[`memory/decisions/`](./memory/decisions/)** — Tier 4 Architecture Decision Records (ADRs).
- **[`.agents/skills/memory-sync/SKILL.md`](./.agents/skills/memory-sync/SKILL.md)** — Skill for catching up, saving handoffs, and consolidating short-term → long-term memory.

See [`memory/README.md`](./memory/README.md) for details.
