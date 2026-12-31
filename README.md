# WBC Adventure — R04 · Stage03 depth

Fictional miniature auto-defense/idle game in portrait pixel art. Three immune heroes protect a core; waves replay automatically. The game is for entertainment, not biological or medical guidance.
R03: [Lymphatic Grove production art and Stage03 gameplay](docs/art/R03.md), eight new animated atlases and three bosses. Stage02 I unlocks Stage03 I.

R04 roadmap: [staged depth and QA lock](docs/R04_PLAN.md). Stage03’s three bosses now use distinct fixed warning placements; no extra health/damage/events. Optional latest-run recap tracks only actual paid wave receipts and actual perk choices/results; no new save fields, no interruption. Tap two ordered roster slots to swap their start-of-wave positions, then Save for the next run; optional Stage03 boss intel uses existing art. A measured remix was rejected rather than add a worse repetitive mode. [Boss evidence](docs/evidence/r04/a/README.md) · [Recap evidence](docs/evidence/r04/b/README.md) · [Formation](docs/evidence/r04/c/README.md) · [Remix decision](docs/evidence/r04/d/README.md). Native technical and local export verified; actual graphical/device verification remains HOLD/NOT_RUN. Existing public Site V8 unchanged.

R01 visual polish: two new 360×440 arena textures and five UI portraits; original combat animations retained. See [R01 art and provenance](assets/source/art_r01/README.md). No Web deployment or new device FPS claim.

R02 art expansion adds Acid Amoeba as an animated visual variant of Spike, plus nine enemy/boss concepts and a future stage art master. See [art register](assets/source/art_r02/README.md) and [production art skill](.agents/skills/wbc-production-art/SKILL.md). No new mechanics or stage unlock.

## Open
Godot **4.8**, Compatibility renderer, import `project.godot`, press F5. Three stages, each ten waves per cycle at two manually selected difficulties; the archived three-wave milestone is retained in the repository history. See [MVP plan](docs/PLAN.md), [V0.2 plan](docs/V02_PLAN.md), [V0.3A plan](docs/V03_PLAN.md), [V0.3B plan](docs/V03B_PLAN.md) and [integration contract](docs/INTERFACES.md).

Web export: install the official compatible Godot 4.8 non-threaded Web templates, choose the Web preset, export `build/web/index.html`. Host with HTTPS or a supported localhost context (Web Locks required for the one-active-tab profile). Do not open the .html directly from the filesystem. Web deployment is separate from local validation; no public deployment is automatic.

V0.3B candidate adds three cooperative in-run perk families at W3/W6: distinct-ally follow-up hits, protective wards between nearby living teammates, and ally cooldown assistance on kills. Choose a family twice to deepen it to rank II or combine two rank I families; the same three 10-second auto-pick presets remain available without mastery, additional spend or forced input. Existing roster/focus progression, rewards, stages, save schema and offline policy remain unchanged. See the [design and acceptance lock](docs/V03B_PLAN.md) and [player handbook](docs/wiki/index.html). The candidate also uses original semantic vector icons paired with actual HUD/resource/stat/perk numbers, preserving current/queued formation states and the visible auto-pick rank. The Web shell animates an original loading cell during real engine initialization, uses engine-reported progress only, stops at ready/error/blocked-tab states, and honors reduced-motion. No artificial wait. [Primary technical and actual Web evidence](docs/evidence/v03/b/README.md): 1498/1498 native assertions and actual strategy/icon/loader/receipt runs, matched software pacing within scoped tolerance. Literal 60-minute ×1 soak PASS (3,600.664s, 60/60 visible/owned, 6 full wins +4 paid waves, 0 errors/violations), completing all 10 scoped execution gates. [Final receipt and raw-archive retention caveat](docs/evidence/v03/b/QA_HOUR_FINAL.md): compact original machine receipt recovered hash-exact after cloud reset, other final raw bytes unavailable; no broad leak-free or physical-device claim. No V0.3B public deployment (V8 still runs V0.3A).

V0.3A (historical public Site V8) adds optional class technique progression (20 real credited waves per class, 30-token purchase, at most one equipped technique), direct queued formation replacement, and selectively reused original VOID/OverDogs contact VFX. No extra stages, offline progression or forced interactions. [Exact primary QA and literal-hour status](docs/evidence/v03/a/README.md). V0.2B adds Ngã ba mạch, an authored 10-wave three-ingress Stage02 with Nang Chúa boss, optional pre-start stage picker, and stage-scoped atomic receipts. Same five classes, profile key/schema and exact Stage01 traces. See [actual V0.2B QA and long-soak status](docs/evidence/v02/b/README.md), [V0.2A QA](docs/evidence/v02/a/README.md), [V4 pacing](docs/evidence/performance/README.md) and historical [MVP gameplay QA](docs/evidence/s2/QA.md). Physical phone/native graphical device certification is separate; no claim implied by import.

## Native verification (isolated profiles)
After import, run from the project root:
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . -s res://game/combat/tests/battle_slice_suite.gd
godot --headless --path . -s res://game/combat/tests/battle_suite.gd
godot --headless --path . -s res://game/combat/tests/stage_suite.gd
godot --headless --path . -s res://game/combat/tests/mastery_suite.gd
godot --headless --path . -s res://game/combat/tests/synergy_suite.gd
godot --headless --path . -s res://game/combat/tests/synergy_preoffer_trace.gd
godot --headless --path . -s res://game/ui/tests/arena_contact_suite.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/profile_test.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/mastery_entrypoint_test.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/synergy_entrypoint_test.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/synergy_entrypoint_test.gd -- --mix
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/result_contact_test.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/result_contact_test.gd -- --x4
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/result_contact_test.gd -- --x4 --visible-result
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/entrypoint_test.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/entrypoint_test.gd -- --full
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/entrypoint_test.gd -- --returning
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/entrypoint_test.gd -- --returning-stage2
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/stage_route_test.gd -- queue-win
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s "$PWD/docs/evidence/v02/stage01_trace.gd"
```
These are Linux commands. Entrypoint tests use the real main scene, explicit three/full-ten wave test settings and isolated profiles; the traces use the fixed-tick combat model, rather than altering a player's save. `synergy_preoffer_trace.gd` is the exact V8-prefix comparison before the first W3 offer; the historical V0.2 Stage01 whole-run trace is retained for analysis, not a claim of equality after selecting a deliberately changed V0.3B perk. Test output is technical evidence, not per-device graphical certification. See [execution ledger](docs/EXECUTION.md) and [gameplay/monster wiki](docs/wiki/index.html).
