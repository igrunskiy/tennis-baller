# ADR-0001: Git-Backed Tiered Memory System

- **Date:** 2026-12-08
- **Status:** Accepted

## Context
Multiple Antigravity conversations (including isolated Remote Agent cloud VMs) collaborate on `tennis-baller`. Conversations do not automatically share chat history or local VM state.

## Decision
Store shared memory directly in this Git repository using four tiers:
1. **Tier 1 (`AGENTS.md`)** — Compact, always-on mission, invariants, memory map, and sync protocol.
2. **Tier 2 (`memory/working.md`, `memory/sessions/`)** — Short-term working state and session handoffs, synced via Git commits/pushes.
3. **Tier 3 (`memory/long-term/`, `.agents/skills/`)** — On-demand domain specs, conventions, and reusable procedural skills (progressive disclosure).
4. **Tier 4 (`memory/decisions/`, `memory/archive/`)** — Append-only ADRs and archived history.

## Consequences
- Every new conversation automatically receives the latest pushed memory on clone; running conversations sync via `git pull`.
- A debounced 5-minute lifecycle hook (`.agents/hooks.json` → `.agents/scripts/memory_sync_hook.py`) runs on `SessionStart` and `PreInvocation` to fetch/fast-forward `origin/main` and remind active agents to checkpoint and push `memory/working.md` every 5 minutes.
- Context windows stay small because detailed specs and skills load on demand rather than living inline in `AGENTS.md`.
- Note: Idle conversations waiting for user input cannot wake themselves up on a timer; they automatically catch up on the next turn via `PreInvocation`.
