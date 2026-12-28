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
