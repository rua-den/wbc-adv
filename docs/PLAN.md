# WBC ADV — MVP v0.1 (owner approved)

A fictional 2D portrait idle defense game, not a biological model or simulation. Player chooses three of five stylized immune heroes; core is auto combat and continuous farming while the app is visible. No forced inputs.

## Locks
- One 360×640 logical portrait screen; arena 360×440, HUD and touch controls. Mobile/Web first; fit narrow/wide, protect safe areas, touch targets ≥44 logical px; nearest-filter pixel art. Godot 4.8 Compatibility. Native Linux verification and browser evidence separately. Phone/APK not inferred.
- 3 active distinct classes; starters neutrophil (quick melee), monocyte (guard), lymphocyte (ranged), unlock eosinophil (splash) and basophil (shield/support).
- 3 stylized foes: spike (fast), rod (guarded), prism (telegraph ranged); boss remix of existing patterns. 1 arena, 2 difficulty tiers using same assets/content; bounded density, no simultaneous HP/density inflation. 10 waves per full run; target 8–12 min native 1x clear. Tier I starters clear without taps. Max ~24 enemies/~40 projectiles.
- Automatic targeting, immediate retarget on loss/death, optional Rally. Exact 3 perk choices after W3 and W6, defaults based on preset, 10 visible seconds timeout to auto-pick. Combat paused in modal; tab hidden pauses timer. No permanent perks, no wave9 modal.
- Results toast 3s then automatic replay of same cleared tier. Winning unlocks next tier if available, but advance manually only. Loss auto-backoff one unlocked tier and stay; tier I continues to retry automatically, no dead-loop stop requiring input. Reward only on an actual credited clear. Same difficulty cycles indefinitely while visible.
- Token: +2 per wave per new run, +5 boss on W10 full clear. Shared wallet; class unlocks 15/30 tokens; optional five team-wide ATK ranks +4% each, max +20%, costs 20/30/45/65/90. 295 tokens for complete meta progression; surplus stored as reserve. No gear/shop/skill trees.
- Offline resources only after first cleared wave: 1 token/600 seconds absence, max 4h (24 tokens per absence), preserve remainder, no offline wave/EXP/combat or catchup. Atomic clock+wallet persistence, clock-backward clamp zero. Hidden tab pauses actual combat; resume active only. Single active web tab, no claim double-credit. Local saves not secure anti-cheat.
- Original modular pixel art: 9 actors × 8 poses (4 movement/idle and 4 action) = 72 total, canonical transparent atlas sheets, 32px standard/48px large/64px boss, one arena, shared VFX. Readability and action silhouettes over bulk. VOID Asset Studio is a packing/QA workflow only, no engine copy or assumed still-to-animation synthesis.

## Delivery gates (single lineage)
1. S1 internal pilot one ally/foe on actual rendered portrait; approve visual readability at gameplay scale, then 3-wave playable slice: 3 default classes, two normal enemy roles minimum, real art, retarget/rally/retry and profile save. No fabricated asset evidence. W3 ends slice without perk; test full mode W3 modal separately. Entry point F5 and native gameplay screenshots, actual project import. Use separate test profile.
2. S2 final 10-wave, five classes/three foes + boss/two tiers, perks, replay and economy. Three auto cycles no taps, deterministic seeded repeat, manual advance, failure fallback, reward exactly once, 10s perk boundary, offline cap/short remainder/backward/reload, narrow/mobile touch view. Record real time and caps. Confirm native PASS and independently inspect actual visual output; only say browser PASS if real exported entrypoint played. No public deployment without separate owner authorization.
3. Merge/artifact handoff only on validated SHA. No force push. Report blockers honestly and preserve local commits if write transport unavailable.

Non-goals: campaign, extra arenas, gear/inventory, skill trees, ads, backend/accounts, multiplayer, anti-cheat certification, extra skins, autonomous deployment, real-device FPS certification.
