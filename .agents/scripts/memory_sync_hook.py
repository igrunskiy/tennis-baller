#!/usr/bin/env python3
"""Antigravity lifecycle hook for 5-minute git-backed tiered memory sync.

Runs on SessionStart and PreInvocation. Debounced to at most once every 300s
(5 minutes) per conversation so normal model invocations stay fast.

Safe by design:
- Uses `git fetch` and only fast-forwards `origin/main` when on `main` with a
  clean working tree.
- Never force-pushes or overwrites uncommitted work.
- Injects a concise systemMessage telling the agent when remote memory updated
  or when it is time to checkpoint and push `memory/working.md`.
"""

import json
import os
import subprocess
import sys
import time
from pathlib import Path

SYNC_INTERVAL_SECONDS = 300  # 5 minutes


def run_git(repo_root: Path, *args: str, timeout: int = 8) -> subprocess.CompletedProcess:
    return subprocess.run(
        ["git", *args],
        cwd=str(repo_root),
        capture_output=True,
        text=True,
        timeout=timeout,
    )


def get_state_path(payload: dict) -> Path:
    artifact_dir = payload.get("artifactDirectoryPath")
    conv_id = (payload.get("conversationId") or "default").replace("/", "_")
    if artifact_dir:
        base = Path(artifact_dir) / "scratch"
    else:
        base = Path("/tmp")
    base.mkdir(parents=True, exist_ok=True)
    return base / f"memory_sync_state_{conv_id}.json"


def load_last_sync(state_path: Path) -> float:
    try:
        data = json.loads(state_path.read_text(encoding="utf-8"))
        return float(data.get("lastSyncEpoch", 0))
    except Exception:
        return 0.0


def save_last_sync(state_path: Path, now: float) -> None:
    try:
        state_path.write_text(
            json.dumps({"lastSyncEpoch": now}),
            encoding="utf-8",
        )
    except Exception:
        pass


def emit(message: str | None = None, is_pre_invocation: bool = False) -> None:
    if not message:
        print("{}")
        return
    out: dict = {
        "injectSteps": [
            {
                "systemMessage": {
                    "systemMessage": message,
                }
            }
        ]
    }
    if is_pre_invocation:
        out["terminationBehavior"] = ""
    print(json.dumps(out))


def run_sync_checks(repo_root: Path) -> list[str]:
    """Run fast cross-team protocol/GPIO checks; return loud blocker notes only on failure."""
    blockers: list[str] = []
    checks = [
        ("main spec", repo_root / "tools" / "sync_spec.py"),
        ("ballboy spec/GPIO/Swift", repo_root / "ballboy" / "tools" / "sync_ballboy_spec.py"),
    ]
    for label, script in checks:
        if not script.exists():
            continue
        try:
            res = subprocess.run(
                [sys.executable, str(script), "--check"],
                cwd=str(repo_root),
                capture_output=True,
                text=True,
                timeout=4,
            )
            if res.returncode != 0:
                detail = (res.stderr or res.stdout).strip().splitlines()
                first_line = detail[0] if detail else f"exit {res.returncode}"
                blockers.append(
                    f"BLOCKER ({label} sync check FAILED): {first_line} — fix or resolve before starting new work!"
                )
        except Exception:
            pass
    return blockers


def main() -> None:
    try:
        raw = sys.stdin.read()
        payload = json.loads(raw) if raw.strip() else {}
    except Exception:
        print("{}")
        return

    event = payload.get("hookEventName", "")
    is_pre_invocation = event == "PreInvocation"
    is_session_start = event == "SessionStart"

    # hooks.json lives in <repo>/.agents/, so parent of this script's parent is repo root.
    repo_root = Path(__file__).resolve().parents[2]
    if not (repo_root / ".git").exists():
        print("{}")
        return

    state_path = get_state_path(payload)
    now = time.time()
    last_sync = load_last_sync(state_path)

    # Fast-path exit when synced within the last 5 minutes (unless SessionStart).
    if not is_session_start and (now - last_sync) < SYNC_INTERVAL_SECONDS:
        print("{}")
        return

    # Record sync timestamp immediately to debounce back-to-back invocations.
    save_last_sync(state_path, now)

    notes: list[str] = []
    pulled_new = False

    try:
        # 1. Fetch latest origin/main without disturbing working tree.
        fetch_res = run_git(repo_root, "fetch", "--quiet", "origin", "main")
        branch = run_git(repo_root, "rev-parse", "--abbrev-ref", "HEAD").stdout.strip()
        dirty = bool(run_git(repo_root, "status", "--porcelain").stdout.strip())

        if fetch_res.returncode == 0:
            behind_out = run_git(
                repo_root, "rev-list", "--count", "HEAD..origin/main"
            ).stdout.strip()
            behind = int(behind_out) if behind_out.isdigit() else 0

            if behind > 0:
                if branch == "main" and not dirty:
                    ff_res = run_git(repo_root, "merge", "--ff-only", "origin/main")
                    if ff_res.returncode == 0:
                        pulled_new = True
                        notes.append(
                            f"Auto-pulled {behind} new commit(s) from origin/main. "
                            "Re-read memory/working.md before continuing."
                        )
                    else:
                        notes.append(
                            f"origin/main has {behind} new commit(s) that could not fast-forward; "
                            "run `git pull --rebase origin main` and re-read memory/working.md."
                        )
                else:
                    notes.append(
                        f"origin/main is ahead by {behind} commit(s) (branch={branch}, dirty={dirty}). "
                        "Sync with `git pull --rebase origin main` when safe and re-read memory/working.md."
                    )

        # 1b. Run fast cross-team spec/GPIO/Swift checks whenever new commits land (or on SessionStart).
        # Silent if clean; loud BLOCKER alert if any pin collision or protocol drift exists.
        if pulled_new or is_session_start:
            notes.extend(run_sync_checks(repo_root))

        # 2. Check for unpushed/uncommitted memory changes or regular 5-min checkpoint.
        mem_dirty = bool(
            run_git(repo_root, "status", "--porcelain", "--", "memory/", "AGENTS.md").stdout.strip()
        )
        ahead_out = run_git(
            repo_root, "rev-list", "--count", "origin/main..HEAD"
        ).stdout.strip()
        ahead = int(ahead_out) if ahead_out.isdigit() else 0

        if is_session_start:
            notes.append(
                "SessionStart memory sync complete. Read memory/working.md before starting work."
            )
        else:
            if mem_dirty or ahead > 0:
                notes.append(
                    "5-minute memory sync checkpoint: commit and push updated memory/working.md "
                    "to origin/main so other conversations stay in sync."
                )
            elif not notes:
                notes.append(
                    "5-minute memory sync checkpoint: if you made meaningful progress or decisions "
                    "since the last sync, update memory/working.md and push to origin/main."
                )
    except Exception:
        # Never block the agent on hook errors.
        print("{}")
        return

    emit("[memory-5min-sync] " + " ".join(notes), is_pre_invocation=is_pre_invocation)


if __name__ == "__main__":
    main()
