# AGENTS.md — Tier 1 Core Memory (`tennis-baller`)

> **Tier 1 (Always-On Memory):** Keep this file concise (< 8 KB). Store active sprint state in `memory/working.md`, detailed specs in `memory/long-term/`, and decision rationale in `memory/decisions/`.

## Project Mission
Build an under-$200, 3D-printable autonomous tennis ball pickup robot powered by the user's docked smartphone (**iOS & Android** Flutter app + CoreML/LiteRT NPU vision) bridged over BLE to an **ESP32** real-time motor/safety controller.

## Cross-Conversation Memory Protocol
Conversations do not share chat history automatically. Use the git-backed tiered memory in `memory/` and the [`memory-sync`](.agents/skills/memory-sync/SKILL.md) skill to stay synchronized:

1. **On session start (or when asked to sync/catch up):**
   - Run `git status` and (if clean) `git pull --rebase origin main`.
   - Read `memory/working.md` for current status, blockers, and next steps.
   - Read only the `memory/long-term/` and `memory/decisions/` files relevant to your task.
2. **Every 5 minutes during active work (5-Minute Sync Rule):**
   - Keep memory synced with `origin main` **at least every 5 minutes** while actively working (pulling remote updates and committing/pushing `memory/working.md` whenever meaningful progress, decisions, or blockers occur).
   - Automated by `.agents/hooks.json` (`memory-5min-sync`), which fetches/fast-forwards `origin/main` and prompts a memory checkpoint every 300 seconds on `SessionStart` and `PreInvocation`.
3. **At milestones & session end (Short-Term write):**
   - Update `memory/working.md` with what changed, new open questions, and exact next actions.
   - For substantial sessions, add a concise handoff log in `memory/sessions/YYYY-MM-DD-<short-topic>.md`.
   - Commit and push your memory updates to `origin main` (or your feature branch if work is WIP) so other conversations can pull them.
4. **Consolidation (Short-Term → Long-Term):**
   - When facts, specs, or constraints stabilize, promote them out of `memory/working.md` into `memory/long-term/architecture.md`, `memory/long-term/conventions.md`, or a numbered ADR in `memory/decisions/`.
   - Move completed/stale items from `memory/working.md` into `memory/archive/` to keep working memory crisp.
   - Only add high-level, project-wide invariants to this `AGENTS.md`.

## Memory Map
- **Tier 1 — Core Invariants (Always-On):** [`AGENTS.md`](./AGENTS.md)
- **Tier 2 — Short-Term / Working Memory:** [`memory/working.md`](./memory/working.md) and [`memory/sessions/`](./memory/sessions/)
- **Tier 3 — Long-Term Domain & Procedural Memory:**
  - Architecture, hardware, vision & control specs: [`memory/long-term/architecture.md`](./memory/long-term/architecture.md)
  - Durable rules, preferences & lessons learned: [`memory/long-term/conventions.md`](./memory/long-term/conventions.md)
  - Reusable skills: [`.agents/skills/`](./.agents/skills/)
- **Tier 4 — Decision Log & Archive:** [`memory/decisions/`](./memory/decisions/) and [`memory/archive/`](./memory/archive/)

## Core Invariants
- Never commit secrets, API keys, signing certificates, or provisioning profiles.
- Keep iPhone-side control protocol and robot-side interface documented in `memory/long-term/architecture.md` whenever messages or state machines change.
- Update `memory/working.md` before handing off to another conversation.
