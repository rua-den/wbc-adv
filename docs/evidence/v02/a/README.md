# V0.2A runtime verification
Exact local runtime commit `88b7514f7689997fc8b3a92912e553efffb2e29a`, tree 449c27ffb3dcd6a93203fcc934645203a6571d75. Actual export PCK SHA256 `db7d523f2a44fae5137dfb4c4ff303504bafee05021ca835fa72c6984fb85eac`; unchanged Godot 4.8 non-threaded WASM SHA256 `ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0`. Independent fresh export differed only by a random exported main scene node ID (4 bytes + 16-byte MD5); actual QA browser intentionally used the exact deployment-target PCK, not a different variant.

## Native
- Canonical/integrated: 283/283 (combat 14+44, profile128, 3-wave entrypoint29, 10-wave entrypoint43, returning raw V1 13, presentation12). Art lock original assets unchanged.
- Stage01 all ten golden configurations and 106,611 ticks: exact event/snapshot hashes preserved. Independent QA separate 4-run 7,714-event+snapshot trace byte-identical to V4.
- Independent profile 28/28 incl two-slot raw V1 with existing rank5, unlocked classes, prior II W10, wallet137; no retro credit, journal temp-path obstruction rolls back receipt/wallet/flag, cold reopen then W10+18, subsequent II35, I25, no duplicate/skip. Independent actual UI native29/29, main I/three cycles+manual II defeat/fallback28/28, prepared main entry6/6 with first II45, second35, same-tier auto replay.

## Actual Chrome Web
- Fresh I 390×844 DPR3: one Start and ×4 setup, no additional inputs until result/replay. W10 +25 at 157.305s, auto restarts I at 160.341s; II manual choice changes next selection only.
- Prepared legacy fixture 360×640: rank5 defense, old II W10 and wallet137, no bonus minted on open. Real W10 first clear +45 (wallet182) at 157.016s, flag persisted, next run II at 159.999s. Second actual II W10 recurring +35 at 316.863s cumulative (wallet217), third run II at319.924s. Reload retains wallet217 and flag, no duplicate. Subsequent loop also independently confirmed native.
- UI all 4 viewports 320/360/390/664×1036, 12/12 actual viewport/Start/details-without-spend checks; visually inspected canonical stats, diacritics, tier card and actual first-clear toast. [Home](home-320.png), [Roster](roster-320.png), [Basophil details](basophil-320.png), [Tier card](tier-320.png), [True prepared W10 first win](tier2-first-win.png). Actual compositor captures, not mocks.
- Same-origin V4→A raw Web including timer fixture +601s, multi-tab lock/takeover/no duplicate 6/6. Separate exact lossless service-worker wrapper 9/9, preserved old wallet/roster/tier/run/receipt, new flag false/no payout on migrate, decoded engine hash, exact PCK, real W1 +2 and reload.

## Matched frame-opportunity regression
- Independent clean sequential same Chrome159/SwiftShader, actual W1/1×, same adaptation/density and 10s windows. Desktop 664×1036 DPR1: V4 59.902 vs A 59.903 rAF opportunities/s, p95 both16.8ms at468×832. Mobile 390×844 DPR3: V4 48.721 vs A49.719, p95 both33.4ms at585×1040, p99 50→33.4ms. No material regression; these are browser rAF opportunities, not physical FPS.
- Independent Web functional 27/27 (fresh4, prepared5, upgrade6, UI12), JS/console0; independent native91/91 (28 profile+29 UI+28 I/fallback+6 prepared). Scoped A technical and visual GO.

## Scope
No Stage01 simulation, art, rendering density or V4 Web shell changes. No auth/account/analytics. Existing profile key, schema v1, local save, offline and class/rank price unchanged. Hardware Windows/Android, physical-device FPS, genuine OS background and user acceptance remain NOT_RUN.
