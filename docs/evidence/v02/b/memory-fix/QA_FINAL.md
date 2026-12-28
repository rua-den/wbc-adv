# Final independent WebGL memory gate — WBC ADV

**Exact freeze:** transform `96ae7b4dac604199b677c635f885936a59c87b95`; runtime `a9214183d4df08011a263acb4c3e995c96a2c04f`; patched JS `b9a43d4bb41c8e5a69abd17e3a8e86dc8b99f9b66cfa7a6f9ff5fb8e7a33fafe`; PCK `abd107e57428aaa2c5f28bbb114410e0ccf339bf8d39d5a5ae08e02601856791`, WASM `ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0` unchanged. Full primary receipt `QA_PRIMARY.md` precedes this result.

## Literal 60 minutes: PASS
One actual Start, ×1 throughout, no input, no restart, no game-state injections after disclosed fixture. Exact candidate raw Web in Chrome for Testing Headless Shell159.0.8154.112 software WebGL2 SwiftShader, 390×844 DPR3 touch-shaped. Initial period overlaps other actual browser functionals, later isolated; not a performance benchmark.

- Observed **3600.406 wall-clock seconds**, process exit0. All **6** natural W10 wins with exact +45 first and +35 repeat, then 4 paid waves of seventh run; 64 new paid waves, 71 receipt/run transitions. Win timestamps 567.787 / 1133.886 / 1697.275 / 2260.563 / 2825.117 / 3389.691s. Wallet5→50→85→120→155→190→225→**237**. Final run8, paid_through4 (real HUD05/10), chosen_stage/run_stage02I unchanged, stage2 bonus mask1 only, no duplicate payout. All60 minute samples visible/owned, profile345–348B, no errors, violations or unsupported observations. Actual W5 viewport screenshot `soak-60min/soak-end.png`.
- Final end-of-route profile remains identical through subsequent end heap snapshot and actual screenshot. No new payout after cutoff.

## Phase-matched raw memory diagnostics
|Checkpoint|wall s|post-GC JS MiB|single WASM Memory capacity MiB|GL counter at read after capture|
|---|---:|---:|---:|---:|
|W1 before any clear|0.287|8.3463|55.375|2,117|
|after first clear|571.297|8.3448|55.375|126,729|
|after second clear|1136.397|8.3644|66.5|371,612|
|after third clear|1700.223|8.3785|66.5|685,892|
|after fourth clear|2263.837|8.3788|79.8125|1,017,600|
|after fifth clear|2828.405|8.3744|79.8125|1,351,834|
|after sixth clear|3392.938|8.3799|95.8125|1,643,224|
|final W5 (not phase-matched)|3600.406|8.3695|95.8125|1,738,077|

After six matched W1 replays JS used size +35,248B; final arbitrary W5 +24,284B vs initial W1, no near-linear prior dense-table growth. DOM45/listeners65 and one document throughout, one live nonshared WASM Memory. Raw minute JS8.565–12.172MiB, last8.813MiB (periodic GC differs from prior raw original sampling; not direct raw-only benchmark). Renderer PSS sampled226.77→239.04MiB and software GPU-process146.15→154.12MiB, dependent on host/cache/load; no device RAM/FPS claim.

**Actual retained Map backing proof:** same heap GL owner333681 across four CDP heap snapshots. All12 active Map backing data, not estimated logical historical length. One active interval per initialized table, zero extra Map entries; empty tables zero intervals. No dense per-ID slots.

|Heap capture|GL counter|All12 entries backing bytes|Buffer|VAO|Sync|
|---|---:|---:|---:|---:|---:|
|initial W1|1,472|19,504|1,812|468|132|
|after third clear W1|685,316|19,504|1,812|468|132|
|after sixth clear W1|1,642,574|19,952|1,812|916|132|
|final W5|1,737,805|19,504|1,812|468|132|

Temporary +448B VAO Map backing capacity variation with same bounded live count, reclaimed at final checkpoint. Active hot Map nonnull entries bounded buffers49–53, VAO19–21, sync4. Prior official dense handle arrays had individually grown7,812→457,876B after only two full clears; candidate actual retained backing remains tiny despite ~1.7M historical IDs. The independently confirmed specific dense GL handle-table retention is **PASS/fixed within this measured scope**.

**Remaining memory limitation:** WASM linear capacity grew geometrically55.375→66.5→79.8125→95.8125MiB over the hour, with same single memory object. Capacity/high-water is not a measure of currently live allocator blocks; cause not isolated. Do not call it a proven leak or imply global leak-free. For broader memory certification, investigate live native/WASM allocator in a separately instrumented matching build, compare phase-matched actual one-hour/multi-hour and desktop/phone, with no gameplay changes. Existing narrow GL fix should not be conflated with this independent unknown.

## Final gate
Primary scoped GO confirmed (native canonical OC556/556+golden10/10, independent semantic differential41/41 each/41 identical events, clean same-backing performance sample, actual Web88/88 + layout/ingress/boss visual and six ×4 no-touch cycles). Literal-hour candidate requirement now **PASS**. General leak-free certification and Windows/iGPU/Android/iOS physical testing **NOT_RUN / not claimed**. No new code or deployment by QA.

Evidence: `soak-60min/SOAK_FINAL.json`, `soak-60min/progress.json`, `soak-60min.log`, `soak-60min/heap-gl-storage.json`, four actual heap snapshots, winner screenshots and final W5 screenshot. All hashes in `FINAL_SHA256SUMS`. Raw process exit0 reported; no remaining running QA command sessions.
