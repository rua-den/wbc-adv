# Shared lane contract

Root project.godot, main scene res://game/ui/main.tscn. Coordinates of battle snapshots are local arena positions within 360×440, origin top left; core x180 y400; renderer adds own HUD/arena offset.

## Combat lane
res://game/combat/battle.gd, class_name Battle extends RefCounted. Own HP, death, movement, projectiles, targeting, wave spawn, perks, deterministic RNG. Fixed 20Hz authoritative tick. Animation independent of damage; no wallet/save.
- wave_limit (int, 3 for slice; 10 final)
- start_run(tier:int, roster:Array[String], team_rank:int, seed:int)
- advance(delta:float) (visible only; no hidden catch-up)
- choose_perk(id:String), set_perk_preset(preset:String) [attack/defense/balanced], rally(point:Vector2), optional set_speed(multiplier:int) [1/2/4, perk timer unscaled].
- snapshot()->Dictionary: phase (battle/intermission/perk/result), wave,tier,core_hp/core_max, actors (Array of dictionaries: id,side ally/enemy,kind,pos Vector2,hp,max_hp,anim move/action/death/idle,facing +/-1), projectiles, perk_choices (array: id,label,description), perk_remaining (seconds), result win/lose; include rally cooldown/remaining. 
- signals wave_cleared(wave:int), run_finished(won:bool); UI consumes once per run. Result persists until UI starts next run.
- kind IDs neutrophil, monocyte, lymphocyte, eosinophil, basophil, spike, rod, prism, boss.

## UI/profile lane
Renderer reads only snapshot; local pixel art sprites atlas import, no alternate combat authority. Own profile, wallet, roster, progression (unlocks, ranks, tiers), replay flow, visibility and offline state. Current attempt separate from best cleared difficulty. Settlement uniquely keyed by run_id+wave index, +2 first credited wave per new run, +5 actual W10 boss once. In wave_limit=3 win no boss bonus and no next tier unlock. Tier II only unlock on true W10 Tier I. Spend explicit, apply new roster/rank next run, select exactly 3 distinct unlocked classes. Offline transaction with wallet+timestamp+remainder persisted, no double credit. One active tab in web; test distinct reload/hide paths. Test clock injectable.

## Art lane
res://assets/sprites/{kind}.png, 4x2 equal cells, row1 movement/idle four poses, row2 action four poses, right-facing mirrorable, fixed contact pivot. 32 standard, 48 monocyte/rod, 64 boss; manifest res://assets/sprites/manifest.json maps ids to frames sizes/pivot/provenance. res://assets/arena.png 360×440. No text in arena. Pilot monocyte and spike, arena first. Real original art, not copied source or fake visual claim.

## V0.3A additive contract (supersedes only relevant sections above)
Canonical BattleData.MASTERY_XP_REQUIRED=20, MASTERY_COST=30, MASTERY_TECHNIQUES keyed class id incl label/description/stat/base/value. Combat start_run adds trailing focus_id:String="" and read-only active_focus(); nonempty must be one known active class. No baseline snapshot/event shape changes. Profile fields mastery_xp array5, mastery_mask, focus_next, run_roster (legacy empty sentinel or exact three), run_focus. API mastery_xp(id), has_mastery(id), buy_mastery(id,now), select_focus(id,now), next_focus(), active_roster(), active_focus(); begin_run freezes lineup/focus, credit_wave atomically grants XP+coins+receipt. UI only queues draft replacement/next focus; active battle unchanged until actual replay. ArenaView.observe_event(event) presentation-only consumes existing positive HP hit/actual shield cast-refresh, one live per target/category (drop repeats without extending), max16 effects, bounded cache64, real visible lifetime200ms and reset. Reused atlas res://assets/vfx/reused_contact.png, 3×2 native32px, row0 contact and row1 energy, 40/80/80ms; source provenance in separate manifest/source lock. Existing V7 transform pins remain fail-closed; exact new artifact delivery needs separate pinned manifest and no public publish absent owner authorization. See docs/V03_PLAN.md.

## V0.3B cooperative perk contract
Three families map the six existing IDs/presets; W3 rank1, W6 same family rank2 or mix two rank1. Combat owns actual distinct-ally mark damage, nearby ward and kill assist, canonical data values/descriptions, reset on replay; see `docs/V03B_PLAN.md`. Dynamic `perk_choices` add family/rank/base_description/description and `synergy_summary` only after actual pick (fixed family map `{rank,procs,amount}`). Confirmed `synergy` event includes family/rank/id/target_id/amount/pos; no false HP hit, second attack, speculative or recursive effect. `perk_selected` id retained. Renderer reads snapshot/event and existing actual damage/ward cues; no new authority or save schema. 10-second visible timeout and immutable run roster/focus unchanged. Actual new tactical behavior intentionally diverges only post W3 pick; verify prefix before W3 offer and deterministic new full routes.

## V0.3B owner icon/loading extension
UI asset IDs `assets/ui/icons/{heart,attack,shield,clock,range,token,xp,link,team,upgrade,stage,wave,swap,lock,check,info,auto,play}.svg`, 24×24 original white monochrome tintable vectors, manifest semantic names; original loading_cell.svg reused inline in web/shell.html with CSS actual-loading-only animation, reduced-motion support. Retained textures and existing portraits, 44px touch controls, clear accessible text where icons ambiguous. No profile/combat/UI authority change, no fake loading or telemetry, preserve Web Lock/save and versioned exact export transform. See owner extension in V03B_PLAN.md.

## R01 owner visual polish
Stage arena paths now resolve to `res://assets/art_r01/stage01.png` and `stage02.png` (unchanged 360×440 layout). `res://assets/art_r01/ally_portraits.png` defines 5×1 64² UI-only cells in canonical roster order. Combat atlas paths/frames/pivots, spawn positions and core coordinates remain unchanged. Raw masters and the enemy concept sheet are excluded from runtime via assets/source/.gdignore; separate R01 provenance and hashes retain original locks.

## R02 owner art expansion
`assets/art_r02/acid_amoeba.png` is a 4×2 32² cosmetic Spike atlas; presenter selects it for positive enemy Spike IDs divisible by 3. Same authoritative kind, cell size, pose timing and combat behavior. Three boss concepts, six enemy designs and Stage03 concept remain source-only. Mandatory art workflow: `.agents/skills/wbc-production-art/SKILL.md`.

## R04 additive scope
See [R04_PLAN](R04_PLAN.md). Stage03 boss warnings remain a single authoritative fixed-disc scheduler; per-boss cast placement only, with Stage01/02 exact event parity. Render consumes the same hazard pos/radius/remaining/duration used to resolve burst. R04B optional debrief uses successful positive profile credit receipts and immutable completed-run facts in session memory only; no profile key/schema/write or combat authority changes. R04C ordered roster uses existing `select_roster`/frozen active roster next-run contract. R04D is a scope gate, not authorized expansion of persistence or combat authority.

R04A Stage03 stage definition adds `boss_patterns` keyed by the three existing boss actor IDs (anchor/far_ally/sweep). Existing snapshot hazard geometry and event field names remain unchanged. For Stage03 Phage, `telegraph.anchor` now identifies the selected farthest eligible ally position at cast (or normal fallback); all other anchors continue to identify ordinary engagement target. `pattern_side` is 0 for Matron/Phage and alternates ±1 for Colossus across both phases; Stage02 remains centered phase1 and alternating phase2.
