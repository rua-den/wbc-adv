# Performance hotfix V4 — actual exported Web evidence
Runtime local SHA `42eba42b51043123f3eccee5c8d962bea9b73d8b`.
Godot 4.8 single-threaded Web; actual Chromium 159.0.8154.112, ANGLE Vulkan SwiftShader, same cloud Linux environment. The seven freshly committed raw export files are byte-identical to the measured refined build. PCK SHA256 `18b0b43b6e0f865727873e51080dcca381c4346f35d5204ec5993eb26ef3f395`; unchanged engine WASM `ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0`.

## Paired frame opportunity measurements
Same default Tier I W1 rank0 at 1×, 8.2s warmup then a 10s window of requestAnimationFrame intervals. These are **browser frame opportunities**, not compositor FPS or hardware certification. Initial V2/V3/first-candidate run was separate from the final paired V3/V4 run. V2 had jagged whole-canvas nearest typography, so simply rolling back to V2 is not acceptable.

| Case | Backing pixels | rAF/s | p95 ms | >33.4ms |
| --- | ---: | ---: | ---: | ---: |
| Desktop 664×1036 DPR1 V2 (initial) | 360×640 | 59.90 | 16.7 | 0.00% |
| Desktop V3 (initial) | 585×1040 | 45.93 | 33.4 | 8.48% |
| Desktop first candidate (unadjusted) | 585×1040 | 45.83 | 33.4 | 6.10% |
| **Desktop V3 (paired)** | 585×1040 | 46.42 | 33.4 | 6.45% |
| **Desktop V4 Auto (paired)** | 468×832 | 59.40 | 16.7 | 0.17% |
| Mobile 390×844 DPR3 V2 (initial) | 360×640 | 60.00 | 16.7 | 0.00% |
| Mobile V3 (initial) | 783×1392 | 29.80 | 50.0 | 27.09% |
| Mobile first candidate (unadjusted) | 783×1392 | 31.10 | 50.0 | 21.15% |
| **Mobile V3 (paired)** | 783×1392 | 31.70 | 50.0 | 18.55% |
| **Mobile V4 Auto (paired)** | 585×1040 | 50.82 | 33.4 | 2.36% |

Presentation changes alone did not recover V3 fill-rate overhead. Adaptive density retains V3 full clarity initially; only sustained missed frame cadence triggers one conservative adjustment per visible session. Desktop adjustment preserves at least the logical 360×640 floor when possible; high-DPI screen remains 1.5× after observed fallback. No user telemetry, no new profile/settings keys. Actual candidate touch and W1 reward +2 passed at both paired viewports. Initial 8/8 checks, paired 6/6, zero browser console errors.

## Actual capture review
- [Desktop roster before/after crop](desktop-compare.png), original pixel crop with labels. V4 slightly softer than V3, but Vietnamese diacritics, class names and prices remain clear; no V2 whole-canvas pixelated glyphs.
- [Mobile roster before/after crop](mobile-compare.png), scaled equally for comparison, not native-resolution sharpness measurement.
- [Actual V4 desktop battle screenshot](desktop-game.png), full viewport, same pixel atlas and MSDF/UI layout.

## Regression / implementation
Static arena draw retained; live overlay redrawn only on changed snapshot/pose/position; actor and projectile positions interpolate only between observed authoritative 20Hz endpoints and settle on boundary/catch-up. Art pose cadence unchanged. No changes to combat, data, profile, saves, or art.
- Native canonical 139/139; presentation-only 12/12 (run `godot --headless --path . -s "$PWD/docs/evidence/performance/presentation_test.gd"` with isolated XDG_DATA_HOME).
- Exported actual Web regression 15/15, JS errors 0; 360/320 portrait, real Start/W1, resize, multi-tab lock/takeover/reload, offline clock fixture. Source art lock PASS (10 originals, 72 actor +12 VFX).
- Same-origin exact lossless wrapper V3→V4 10/10: original/new service-worker control and decoded WASM hash, same profile fields, new served PCK hash, adaptive desktop 468×832 then 360×640 logical resize floor, real touch W1 +2, reload preservation and unchanged wiki (15 images), console errors 0.
- Physical Windows owner hardware/Android, real device FPS, long duration performance remain **NOT_RUN**. Owner should reload the same URL without clearing browser data.
