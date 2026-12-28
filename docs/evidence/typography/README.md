# WBC ADV — typography hotfix

Production runtime source: `8132578cca0e7f83492eb9a20c67e3f010640968`. Previous tested runtime: `14a2d12e1ab00681d5447913da52d02a1835a889` (previous remote main c9ab025). Issue: the browser upscaled the entire fixed 360×640 canvas using nearest-neighbor, so the game font and vector UI were visibly pixelated even on dense screens.

## Fix
- Preserve the 360×640 logical game and all controls/coordinates. Godot canvas-items stretch renders at actual backing size.
- Web canvas backing follows its fitted CSS rectangle and display density (max DPR2, ~2.5M pixel budget, exact 9:16). Resize/canvas geometry updates; CSS canvas smoothing `auto`, no global pixelated upscaling.
- Godot default/UI linear; MSDF font for clear scalable glyphs; existing ArenaView and roster atlas texture filters explicitly nearest. Only native/UI typography rendering changed; sprite assets, combat, profile model, save key/lock, rewards and wave mechanics unchanged. Core label raised to 12; hint colors no longer multiply tint twice.

## Actual before/after game captures
Unmodified real screenshots from the prior and new Godot Web exports in Chromium 159.0.8154.112, WebGL2 ANGLE/SwiftShader. Device sizes and DPR are browser emulation, not physical-phone certification.

| CSS viewport | DPR | Old actual backing | New actual backing | Before | After |
|---|---:|---|---|---|---|
|664×1036 (owner-like desktop)|1|360×640|585×1040|[home](before-desktop-owner-home.png)|[home](after-desktop-owner-home.png)|
|360×640|2|360×640|720×1280|[home](before-mobile-360-dpr2-home.png)|[home](after-mobile-360-dpr2-home.png)|
|390×844|3 (capped to 2)|360×640|783×1392|[home](before-mobile-390-dpr3-home.png)|[home](after-mobile-390-dpr3-home.png)|

[Actual battle HUD](after-mobile-360-dpr2-battle.png), [roster](after-mobile-360-dpr2-roster.png), [roster after resize](after-resize-360-dpr3-roster.png). Text/diacritics visually sharp and antialiased; arena sprites retain pixel edges. All actual WebGL drawing buffers equal canvas backing. At 390 DPR3, cap2 intentionally avoids rendering the full 3× pixel budget.

## Regression evidence
- Real comparison 24/24, errors0, Start/W1 +2 at all three configurations; resize 390→360 DPR3 changes backing to 720×1280 and roster remains tappable. Same-origin prior profile earned W1 then loaded new build; coins/cleared/run/tier/rank/roster/preset/receipts preserved on update and reload.
- Existing Web integration suite 15/15, errors0, including second-tab lock, takeover and reload no duplicate, offline fixture exactly once, narrow viewport.
- Native Godot 4.8 import and isolated boot clean; five native suites 139/139 (14+44+45+12+24), art source verification unchanged (72 actors+12 VFX).
- Exact committed source export all seven files byte-identical with the tested export. Unchanged Wasm SHA256 `ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0`; new PCK SHA256 `d4d44f4bd6783d2320073c1d98acee197e584c8ed7955d5aaae406b4b1d5a5f8`.
- High-density rendering costs more: short active software-renderer rAF p95 desktop 33.4ms, 360 DPR2 50.1ms, 390 DPR3 cap2 66.7ms; existing 360 DPR1 browser regression sample p95 16.7ms. These are frame-opportunity samples, not device FPS. Physical iGPU/phone performance still NOT_RUN.

No user profile or screenshot was copied to this public repo. Production game source changes are confined to project settings, native UI style/text, and the Web shell backing resolution.
