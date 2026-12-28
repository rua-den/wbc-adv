# V0.2B – exact production runtime and acceptance

Runtime local a9214183d4df08011a263acb4c3e995c96a2c04f, exact tree a0afa5fc1e0ca700923f1b86563b57f3f701c608. Official Godot 4.8 single-thread Web PCK 327,252 bytes SHA256 abd107e57428aaa2c5f28bbb114410e0ccf339bf8d39d5a5ae08e02601856791; 56 packed entries, all 13 runtime textures and both stage manifest art paths, no original source masters; engine unchanged SHA256 ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0.

## Native exact & balance
- OC canonical 556/556 PASS: 14+44 legacy combat, 51 Stage02, 233 profile, 33 slice, 51 full native, 13 old-save return, 18 optional pre-start stage selection, 17+17+17+12+12+12 actual stage route, 12 presentation. Exact Stage01 10/10 golden event/snapshot hashes, 106,611 simulation ticks, normalizing only newly added stage_id metadata.
- Independent quick native profile38, UI35, A legacy28, Stage02 combat40; independent Stage01 ten traces 19,629 original events and snapshots byte-identical after removal of only 326 stage_id snapshot fields, hash 952edc7a7e4d1fbbd9e0f8a8d1fd677f2ca7770e502f624d3e9cba5450914b0c.
- Actual Stage02 rank1 default starters balanced all 3 seeds I clear (~560.35–560.40s nominal 1×; 35 recurrent, 3.747/min). Prepared tierII rank5 defense starter and rank5 balanced alternate support all six target runs (~565–566s, 45 recurrent, ~4.77/min). All three unprepared II fail naturally. Each target run single boss two phases and 3–6 alternating phase2 warnings, each resolves at its own position exactly once; max one active hazard, no new scheduler or combat authority. Seed suite caps remain 24 enemies/40 projectiles.
- Stage-scoped receipt: actual active01II while 02I is queued wins +45 or loses after actual cleared waves; next02I retained, never overwritten by fallback. Reverse cross-stage defeat also retains explicit selection; same-stage II defeat returns same stage I. First actual 02I +45, 02II +55, unlock stage/tier only at actual W10. Legacy schema=1 same wallet/key/path and all receipts; unlocked01II implies 02I available, but not selected.
- Optional Home picker selects a stage without opening a run or granting resources; close returns Home; Start still single tap. In battle, choice applies to next run.

## Art
Stage02 actual ImageGen masters (two originals total 4,602,893 bytes) archived separately, assets/source/stage02/SOURCE_LOCK.json; source hashes and deterministic packing verified. Original ten-master verify_art.py unchanged and PASS; new stage source verifier PASS. Eight genuine distinct 64px boss atlas poses in 4×2 grid, transparent binary alpha/gutters/fixed32,62 pivot, dark 360×440 three-ingress arena and visible core. Runtime PNGs 78,729 bytes. Artist independent scoped visual GO from actual 360×640 Web compositor: all three ingress mouths, distinctly pale cocoon boss vs Stage01 copper, center and left/right warning, recognizable even temporary close-contact stacking. Source-only art checks are separate.

## Frame pacing
Initial integrated d305144 had desktop parity, repeat mobile Stage01 cadence dip ~6–7% at equal backing and p95. One unnecessary per-frame stage label string/assignment moved to the actual run boundary (a921418), no game/save/art change. Final exact matched A vs B a921418: desktop 59.702→58.206 rAF opportunities/s (p95 16.8→16.8ms, p99 16.8→33.4ms, backing468×832); mobile390 DPR3 50.235→45.626 (−9.17%, p95 33.4→33.4ms, p99 50→50ms, backing585×1040); actual Stage02 W1 46.82, p95/p99 33.4/50ms. Within 10% scoped software tolerance, not zero regression, no evidence dedup improved throughput, and no physical-device FPS claim.

## Actual Web – scoped GO
Independent actual browser functional **126/126** (queue-win30, queue-lose15, fresh unlock14, prepared02II13, prestart2, four viewport layout8, three consecutive cycles38, supplemental raw migration6), JS/console errors0. Clean matched frame pacing 5/5. Independent actual native cross-stage win15/15, loss15/15, same-selected fallback5/5 in addition to quick native counts above.
- Fresh actual Stage01 I W10 +25 at154.110s ×4 unlocks 01II and 02I; automatic same 01I, manual 02I queued only.
- Actual queue-win while Stage01II runs and future 02I is explicitly selected: active 01II wallet137→182 (+45), 02 mask0; actual next 02I +45→227/mask1 unlocks 02II. Next run stays02I until manual02II choice, cold reload retained. Queue-loss: unprepared active01II loses after8 actual waves, +24 wallet161, no boss or 02 bonus; selected02I still starts and cold reload preserved. Native independent seed also verified 9-wave partial +27.
- Actual prepared02II first W10 +55 at157.550s ×4, wallet192/mask3, same-II replay160.525s and reload retained. Native repeated payout45 and atomic failure/retry tested separately.
- Dedicated actual Stage02I rank1 ×4 takes **three consecutive no-touch full cycles** after just Start/speed setup, wallet5→50→85→120 (+45/+35/+35), fourth automatically starts 02I; 477.608 seconds, 0 further taps. Stage02II unlock never auto-advances selection.
- Exact lossless same-origin A→B wrapper11/11: disclosed old A rank5/II progress fixture plays actual A W1 +3 (137→140), updates worker and exact decoded engine/PCK; every old wallet/rank/class/roster/tier/run/receipt/bonus field survives, 02I eligible but not auto-selected, zero migration payout. Optional actual Home chooser selects02I without journal run/mint, single Start Stage02 actual W1 +3 (143), reload retained. Separate independent raw-browser [actual fresh A W10→B migration supplement 6/6](soak/supplemental-migration.json) passed: real A wallet25 and paid10 preserved, 02I eligible without auto-selection or mint, second-tab lock/takeover harmless, separate 601s fixture paid only +1 offline token with no wave progression and idempotent reload.
- Actual UI at 320/360/390 and desktop: [narrow stage picker](stage-picker-320.png), [pre-start picker](stage-picker.png), [chosen Stage02 Home](home-stage02.png), [actual W1 receipt and next wave](stage02-after-w1.png). Vietnamese legibility, real class/arena previews, explicit current vs next selection.
- Actual natural 360×640 Stage02 ingress [left](ingress-left.jpg), [right](ingress-right.jpg), [center](ingress-center.jpg); genuine compositor clip 82 timed source frames, 8.733s decoded (not FPS). Actual W10 [Nang Chúa arrival](nang-chua.jpg), [P1 centered warning](boss-phase1.jpg), [P2 left](boss-phase2-left.jpg), [P2 right](boss-phase2-right.jpg), [phase ring](boss-phase-ring.jpg), [real first win](stage02-first-win.png). Genuine W10 compositor clip 79 timed source frames, 11.133s decoded; independent visual GO. No generated replacement for actual game views.
- Standalone wiki actual Chromium 24/24 images, 10 Stage02 wave table rows, no horizontal document overflow/errors at320/390/1080.

## Literal 60-minute soak – PASS (final scoped V0.2B DOD)
At the historical conditional playtest checkpoint, the soak was still IN_PROGRESS at 572.821 seconds with one full clear. It has now completed on the **same runtime a921418/PCK abd107 without any rebuild, restart, or subsequent control input**.

Independent QA actual Chrome159/SwiftShader WebGL2, emulated touch 390×844 DPR3, visible Stage02I rank1 balanced at 1×. One real Start, 3600.742 measured wall seconds; process exit0, 60/60 recorded samples visible, zero browser/JS errors and zero receipt violations. Six full wins, then seventh run active W5/10 with 4 waves already paid.

| Full clear | Measured elapsed seconds | Wallet |
| --- | ---: | ---: |
| 1 | 569.278 | 50 |
| 2 | 1133.871 | 85 |
| 3 | 1696.764 | 120 |
| 4 | 2260.719 | 155 |
| 5 | 2823.643 | 190 |
| 6 | 3388.099 | 225 |
| Final checkpoint, next run paid-through4 | 3600.742 | 237 |

OC independently reconciled all 71 chronological observations (7 run starts + 64 paid waves), same stage/tier chosen, one first-clear bonus, no skipped or duplicate paid-through numbers: initial 5 +45 +5×35 +4×3 = **237**. All 60 sampled document.hidden values false. Actual first bonus mask1 and 02II unlock retained, no automatic advancement.

- [Machine summary](soak/SOAK_FINAL.json), [full chronological event and sample evidence](soak/soak-progress.json), [process log](soak/soak-process.txt), [file hashes](soak/SHA256SUMS).
- [Actual sixth W10 win](soak/sixth-win.png) and [actual final active W5 screenshot, ×1/wallet237](soak/soak-end.png). Both original compositor screenshots; no generated reconstruction.
- DOM sample48→45 nodes; serialized profile 345–348 B. Adaptive canvas sampled 783×1392 then 585×1040. JS heap sampled 9.512–37.964 MiB, last 33.347 MiB; sampled values grew and QA polling/instrumentation may contribute. **No attribution, leak-free claim, or WASM memory/device certification.**
- Final scoped technical and actual-Web visual DOD GO. Physical Windows/Android/iOS performance, real OS background lifecycle, native graphical display and owner acceptance remain NOT_RUN or independently evaluated. The measured emulated-mobile −9.17% cadence dip at equal p95 remains disclosed above.

The existing Site V6 conditional playtest already serves the exact verified a921418 runtime; this final receipt changes documentation/evidence only, no rebuild or republish.

## Separate targeted memory diagnostic
[Final exact runtime memory diagnosis](memory/README.md): functional/visual and literal-hour soak GO unchanged; native scene lifecycle28/28 PASS, actual six-cycle Web replay/reload PASS, **Web memory leak-free HOLD**. Measured post-GC JS growth includes a confirmed dense GL handle-table backing retention path, not a proven live GPU leak. Physical hardware NOT_RUN. No production change or deploy.
