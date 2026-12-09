---
name: memory-sync
description: >-
  Use this skill to synchronize shared tiered memory across conversations in
  this repository: catching up on latest state from other conversations,
  saving a short-term working-memory checkpoint or session handoff, or
  consolidating short-term notes into long-term architecture, conventions, and
  ADRs.
---

# Memory Sync & Consolidation Skill

Use this workflow to keep short-term (`memory/working.md`, `memory/sessions/`)
and long-term (`memory/long-term/`, `memory/decisions/`, `AGENTS.md`) memory
clean and synchronized across conversations.

## 1. Catch Up (Sync In)

Run at the start of a conversation or whenever another conversation pushed updates:

1. Check git status and pull latest changes:
   ```bash
   git status --short
   git pull --rebase origin main
   ```
   *(If there are uncommitted local changes, stash or resolve cleanly before rebasing.)*
2. Read [`memory/working.md`](../../../memory/working.md).
3. Inspect the most recent 1–2 files in `memory/sessions/` if listed under **Recent Session Handoffs**.
4. Read only the relevant long-term files:
   - [`memory/long-term/architecture.md`](../../../memory/long-term/architecture.md)
   - [`memory/long-term/conventions.md`](../../../memory/long-term/conventions.md)
   - Relevant ADRs in `memory/decisions/`.

## 2. Checkpoint / Session Handoff (Short-Term Write)

Run **at least every 5 minutes during active work** (prompted automatically by `.agents/hooks.json`), at major milestones, or before switching conversations:

1. Pull first (`git pull --rebase origin main`) to avoid conflicts with concurrent chats.
2. Create or update a session note at `memory/sessions/YYYY-MM-DD-<short-topic>.md` with:
   - **Conversation ID / Date**
   - **Summary of work & discoveries**
   - **Decisions made**
   - **Artifacts / files touched**
   - **Unresolved issues & exact next steps**
3. Update `memory/working.md`:
   - Refresh **Last Updated**, **Active Objective**, **Current State**, **Open Questions**, and **Next Actions**.
   - Link the new session file under **Recent Session Handoffs** (keep only the latest 3–5 links).
4. Commit and push:
   ```bash
   git add memory/ AGENTS.md .agents/
   git commit -m "memory: <concise summary>"
   git push origin main
   ```

## 3. Consolidate (Short-Term → Long-Term)

Run periodically when `memory/working.md` grows noisy or after major milestones:

1. **Promote stable facts & specs** from `memory/working.md` and `memory/sessions/` into:
   - `memory/long-term/architecture.md` (system design, hardware, vision, protocol)
   - `memory/long-term/conventions.md` (durable preferences, gotchas, build notes)
2. **Record major choices as ADRs** in `memory/decisions/NNNN-<kebab-title>.md` (Context → Decision → Consequences).
3. **Update `AGENTS.md` sparingly:** Only add project-wide invariants every single conversation must know. Keep `AGENTS.md` under 8 KB.
4. **Prune & archive:**
   - Remove completed items from `memory/working.md`.
   - Move old session logs (> 5 sessions old or fully consolidated) to `memory/archive/`.
5. Commit and push with `git commit -m "memory: consolidate short-term notes into long-term"`.

## Verification

Before finishing any memory write:
- Verify `git status` is clean and `git log -n 1 --stat` includes the expected memory files.
- Confirm `AGENTS.md` stays concise (`wc -c AGENTS.md` < 8192).
- Confirm no secrets or credentials were written into `memory/`.
