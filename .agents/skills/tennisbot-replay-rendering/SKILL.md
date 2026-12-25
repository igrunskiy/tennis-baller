---
name: tennisbot-replay-rendering
description: >-
  Permanent rendering rules for all TennisBot & BallBoy interactive HTML replays,
  3D CAD viewers, and visual widgets (ALWAYS APPLY whenever creating or updating
  any replay/visualization HTML). Enforces zero WebGL for the AntiGravity app,
  prevents blank embeds, clipped layouts, and theme breakage, and requires Chrome
  DevTools visual verification.
---

# Permanent TennisBot & BallBoy Replay Rendering Rules

Follow these rules EVERY time you generate or update any HTML replay, 3D viewer, schematic, or interactive widget:

1. **ZERO WebGL (AntiGravity App Constraint):**
   - **NEVER** use WebGL, Three.js `WebGLRenderer`, or WebGPU — the AntiGravity app preview does not support WebGL and will show a broken or blank screen.
   - Build all 3D viewers, cutaway schematics, and court replays using pure 2D `<canvas>` (e.g., pure-JS `ImageData` per-pixel `Float32Array` Z-buffer rasterizer or 2D vector canvas).

2. **NEVER create a stub file + `cp` + no-op `replace_file_content`:**
   - A `replace_file_content` call where `TargetContent == ReplacementContent` is a NO-OP and does NOT sync the file to the UI artifact store, causing `<agent-embed>` to render blank.
   - **Required workflow:**
     - Pack multi-court traces or CAD meshes compactly with an explicit `<!-- render-rev: 0 -->` comment on line 2.
     - Register the artifact via `write_to_file` (`ArtifactMetadata: {UserFacing: true, RequestFeedback: false}`), copy the generated file into `<ArtifactDir>/<name>.html`, and ALWAYS run a **real, non-identical `replace_file_content`** bumping `<!-- render-rev: N -->` to `N + 1` — confirming a non-empty `[diff_block_start]` output!
     - For small widgets (<20 KB), write the complete HTML directly in a single `write_to_file` call.

3. **ALWAYS follow `generative_ui` standards (zero CSP block, zero theme clash, zero clipping):**
   - Load ONLY the allowlisted Tailwind script: `<script src="https://www.gstatic.com/antigravity/web/dev/tailwindcss.min.js"></script>` (zero other external URLs/CDNs).
   - Use `<body class="bg-transparent text-[var(--foreground)] antialiased p-0 m-0">` and semantic CSS variables (`bg-[var(--card)]`, `border-[var(--card-border)]`, `text-[var(--muted-foreground)]`, `bg-[var(--primary)]`). NEVER override `:root` with hardcoded dark colors.
   - Redraw `<canvas>` on `window.addEventListener('themechange', draw)` and `resize`.
   - Keep inline `<agent-embed>` widgets **compact (`<= 440 px` tall)** with **zero** `h-screen`, `100vh`, `height: 100%`, or nested scroll boxes. Use HiDPI `devicePixelRatio` scaling and equal aspect-ratio focal scaling so spheres/balls render round on every screen.
   - Use **plain everyday human English** for every visible label (no `seq150`, `cin`, `kWpCornerIn`, `EKF`, or `CBF` jargon).

4. **ALWAYS visually verify in Chrome DevTools before embedding:**
   - Open the final artifact HTML in Chrome DevTools MCP (`new_page`) at embed size (`resize_page` to `860 × 440`).
   - Run `list_console_messages` and confirm **0 console errors**.
   - Run `take_screenshot` and inspect the rendered image with `view_file` to verify zero blank canvas, zero clipping, clean labels, and accurate geometry.
   - Verify the artifact file contains zero `"placeholder"` or `"sync pending"` text, and embed via `<agent-embed src="file:///.../name.html"></agent-embed>`.
