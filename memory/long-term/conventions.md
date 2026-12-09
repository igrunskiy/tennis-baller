# Long-Term Conventions & Learned Lessons

> **Tier 3 (Long-Term Memory):** Durable engineering preferences, constraints, tooling quirks, and lessons promoted from short-term working memory or `/learn`.

## Engineering Conventions
- Keep changes modular so detection, tracking, control logic, and transport layers can be unit-tested independently (including on Linux CI/remote VMs where Xcode UI isn't available).
- Document every protocol message change in `memory/long-term/architecture.md` alongside schema/tests.

## Safety & Hardware Constraints
- *(Add safety invariants once hardware is confirmed — e.g., dead-man watchdog timeout if phone disconnects, max speed caps during testing.)*

## Tooling & Build Notes
- Remote Antigravity cloud VMs run Linux (Ubuntu); Swift/iOS code can be authored and logic-tested here, while Xcode project builds, code signing, and on-device deployment run on macOS.

## Learned Lessons
- *(Promote recurring gotchas and fixes here from `memory/working.md` and `memory/sessions/`.)*
