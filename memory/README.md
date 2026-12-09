# Tiered Memory System

This folder implements short-term and long-term shared memory across Antigravity conversations.

## Tiers

| Tier | Path | Purpose | Lifecycle |
| :--- | :--- | :--- | :--- |
| **1. Core (Always-On)** | [`../AGENTS.md`](../AGENTS.md) | Mission, hard invariants, sync protocol, memory map | Rarely changes; keep < 8 KB |
| **2. Short-Term (Working)** | [`working.md`](./working.md), [`sessions/`](./sessions/) | Active focus, open questions, blockers, session handoff notes | Updated every session; pruned on consolidation |
| **3. Long-Term (Knowledge)** | [`long-term/architecture.md`](./long-term/architecture.md), [`long-term/conventions.md`](./long-term/conventions.md), [`../.agents/skills/`](../.agents/skills/) | Stable specs, hardware/protocol contracts, conventions, repeatable playbooks | Updated when decisions stabilize |
| **4. Archival & ADRs** | [`decisions/`](./decisions/), [`archive/`](./archive/) | Numbered Architecture Decision Records (`NNNN-title.md`) and completed working history | Append-only / historical reference |

## How Sync Works
- Memory is synced through **Git commits and pushes** to `origin main`.
- New conversations automatically clone the latest repository state.
- Existing conversations sync by running `git pull --rebase origin main` and reading `memory/working.md` (see the [`memory-sync`](../.agents/skills/memory-sync/SKILL.md) skill).
