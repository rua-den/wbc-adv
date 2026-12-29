extends SceneTree
## Native probes and 60 seeded full runs using the actual Battle authority.
## godot --headless --path . -s res://game/combat/tests/mastery_suite.gd
## Pass -- --compat to run only the 36 paired no-focus traces; this mode also
## executes unchanged against the pre-mastery runtime for exact comparison.

const Model = preload("res://game/combat/battle.gd")
const Data = preload("res://game/data/battle_data.gd")
const STARTER: Array[String] = ["neutrophil", "monocyte", "lymphocyte"]
const SPLASH: Array[String] = ["eosinophil", "monocyte", "lymphocyte"]
const SHIELD: Array[String] = ["basophil", "monocyte", "lymphocyte"]
const ROSTERS := {"starter": STARTER, "area": SPLASH, "support": SHIELD}
const FOCUSES := {
	"neutrophil": "starter", "monocyte": "starter", "lymphocyte": "starter",
	"eosinophil": "area", "basophil": "support",
}
const SPECS := {
	"neutrophil": ["attack_interval_ticks", 14, 13],
	"monocyte": ["blocker_damage_percent", 74, 70],
	"lymphocyte": ["attack_range_px", 118, 130],
	"eosinophil": ["splash_radius_px", 43, 47],
	"basophil": ["shield_reach_px", 112, 124],
}
const MODES := [
	{"stage": "stage01", "tier": 1, "rank": 0, "preset": "balanced"},
	{"stage": "stage01", "tier": 2, "rank": 5, "preset": "defense"},
	{"stage": "stage02", "tier": 1, "rank": 1, "preset": "balanced"},
	{"stage": "stage02", "tier": 2, "rank": 5, "preset": "defense"},
]
const SEEDS := [104, 271, 313]

var _checks := 0
var _failed := 0


func _initialize() -> void:
	var compat_only := "--compat" in OS.get_cmdline_user_args()
	if not compat_only:
		_test_contract()
		_test_interval()
		_test_blocker()
		_test_range()
		_test_splash()
		_test_shield()
	var baselines := _compatibility_matrix()
	print("MASTERY_COMPAT_JSON ", JSON.stringify(baselines))
	if not compat_only:
		print("MASTERY_FOCUS_JSON ", JSON.stringify(_focused_matrix(baselines)))
	print("WBC mastery: %d/%d PASS" % [_checks - _failed, _checks])
	quit(1 if _failed > 0 else 0)


func _test_contract() -> void:
	var source: Script = Data
	var constants := source.get_script_constant_map()
	var techniques: Dictionary = constants["MASTERY_TECHNIQUES"]
	_check(constants["MASTERY_XP_REQUIRED"] == 20 and constants["MASTERY_COST"] == 30 and techniques.size() == 5, "one five-class catalogue with the locked unlock thresholds")
	for kind: String in SPECS:
		var spec: Dictionary = techniques[kind]
		_check([spec.stat, spec.base, spec.value] == SPECS[kind] and not str(spec.label).is_empty() and not str(spec.description).is_empty(), "canonical technique metadata: " + kind)
	var sim := Model.new()
	_check(sim.call("active_focus") == "", "no focus before a valid run")
	_check(_start(sim, STARTER, "monocyte", "stage02"), "valid focus starts with the matching stage and roster")
	sim.advance(5.0)
	var before := sim.snapshot()
	var duplicates: Array[String] = ["neutrophil", "monocyte", "monocyte"]
	_check(not _start(sim, STARTER, "basophil") and not _start(sim, STARTER, "unknown") and not _start(sim, duplicates, "monocyte") and not _start(sim, STARTER, "monocyte", "unknown"), "unknown/off-roster/duplicate roster/invalid stage are rejected")
	_check(sim.call("active_focus") == "monocyte" and sim.snapshot() == before, "invalid input does not mutate the active run")
	_check(_start(sim, STARTER, "lymphocyte") and sim.call("active_focus") == "lymphocyte" and sim._get_actor(2).range == 26, "a new run replaces focus, not stacking techniques")
	_check(sim.start_run(1, STARTER, 0, 104) and sim.call("active_focus") == "" and sim._get_actor(3).range == 118, "legacy omitted focus resets the previous technique")
	_check(_start(sim, STARTER, "neutrophil") and _start(sim, STARTER, "") and sim.call("active_focus") == "" and sim._get_actor(1).interval == 14, "explicit empty focus also fully resets the previous technique")


func _test_interval() -> void:
	var zero := _fixture(STARTER, "")
	var skilled := _fixture(STARTER, "neutrophil")
	for sim in [zero, skilled]:
		var target := _enemy(sim, Vector2(180, 200))
		sim._attack(sim._get_actor(1), target.id, target.pos)
		sim._attack(sim._get_actor(2), target.id, target.pos)
		_check(sim._get_actor(2).cooldown == 23 and target.hp == 42, "neutrophil technique changes neither mono cooldown nor either hit amount")
	_check(zero._get_actor(1).cooldown == 14 and skilled._get_actor(1).cooldown == 13, "real attack sets only neutrophil cooldown 14 → 13")


func _test_blocker() -> void:
	var zero := _fixture(STARTER, "")
	var skilled := _fixture(STARTER, "monocyte")
	for sim in [zero, skilled]:
		sim._get_actor(2).shield = 20
		sim._damage(2, 100, 4)
		sim._damage(1, 100, 4)
		sim._damage(0, 100, 4)
		_check(sim._get_actor(1).hp == 57 and sim.snapshot().core_hp == 220 and sim._get_actor(2).shield == 0, "monocyte technique changes neither adjacent ally, core nor shield consumption")
	_check(zero._get_actor(2).hp == 251 and skilled._get_actor(2).hp == 255, "live damage applies blocker multiplier 74% → 70% before shield")


func _test_range() -> void:
	var zero := _fixture(STARTER, "")
	var skilled := _fixture(STARTER, "lymphocyte")
	for sim in [zero, skilled]:
		var shooter: Dictionary = sim._get_actor(3)
		var target := _enemy(sim, Vector2(shooter.pos) + Vector2(0, -130))
		sim._step_actor(shooter)
		_check(sim._get_actor(2).range == 26 and target.hp == 91, "lymphocyte extension changes neither adjacent range nor projectile hit timing")
	_check(zero.snapshot().projectiles.is_empty() and skilled.snapshot().projectiles.size() == 1, "attack exactly 130 px away releases only for focused lymphocyte")
	_check(skilled._shots[0].damage == 24 and skilled._get_actor(3).interval == 19, "lymphocyte technique changes neither projectile damage nor cadence")
	var outside := _fixture(STARTER, "lymphocyte")
	var shooter: Dictionary = outside._get_actor(3)
	_enemy(outside, Vector2(shooter.pos) + Vector2(0, -131))
	outside._step_actor(shooter)
	_check(outside.snapshot().projectiles.is_empty(), "focused lymphocyte still cannot fire at 131 px")


func _test_splash() -> void:
	for focus: String in ["", "eosinophil"]:
		var sim := _fixture(SPLASH, focus)
		var target := _enemy(sim, Vector2(180, 150))
		var near: Dictionary = _enemy(sim, target.pos + Vector2(43, 0))
		var fringe: Dictionary = _enemy(sim, target.pos + Vector2(47, 0))
		var outside := _enemy(sim, target.pos + Vector2(48, 0))
		sim._attack(sim._get_actor(1), target.id, target.pos)
		_check(target.hp == 62 and near.hp == 73 and outside.hp == 91 and sim._get_actor(1).cooldown == 25, "splash does not change primary/splash damage, cooldown or hit outside 47 px")
		_check(fringe.hp == (73 if focus == "eosinophil" else 91), "the splash boundary moves from 43 to 47 px only for the active focus")


func _test_shield() -> void:
	for focus: String in ["", "basophil"]:
		var sim := _fixture(SHIELD, focus)
		var caster: Dictionary = sim._get_actor(1)
		var near: Dictionary = sim._get_actor(2)
		var fringe: Dictionary = sim._get_actor(3)
		var center := Vector2(100, 200)
		caster.pos = center
		caster.hp = 1
		caster.shield_cd = 1
		near.pos = center + Vector2(112, 0)
		fringe.pos = center + Vector2(124, 0)
		fringe.hp = 1
		sim._step_support(caster)
		var recipient: Dictionary = fringe if focus == "basophil" else near
		var other: Dictionary = near if focus == "basophil" else fringe
		_check(recipient.shield == 24 and other.shield == 0 and caster.shield == 0 and caster.shield_cd == 100, "shield chooses lowest HP ally within the current reach; strength/cadence/self exclusion unchanged")
		caster.shield_cd = 1
		sim._step_support(caster)
		_check(recipient.shield == 36, "shield cap still 36 with or without the technique")
		fringe.pos = center + Vector2(125, 0)
		caster.shield_cd = 1
		near.shield = 0
		sim._step_support(caster)
		_check(near.shield == 24, "caster cannot select the weakest ally at 125 px even when focused")


func _compatibility_matrix() -> Dictionary:
	var result := {}
	for mode: Dictionary in MODES:
		for roster_name: String in ROSTERS:
			for seed: int in SEEDS:
				var key := _key(mode, roster_name, seed)
				var row := _run(mode, ROSTERS[roster_name], seed)
				result[key] = row
				_check(row.valid, "no-focus terminal, rewards, perk cadence and caps: " + key)
				if roster_name == "starter":
					_check(row.won, "existing standard/unattended clear still wins: " + key)
	return result


func _focused_matrix(baselines: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for kind: String in FOCUSES:
		var roster_name: String = FOCUSES[kind]
		var roster: Array[String] = ROSTERS[roster_name]
		var changed := 0
		for mode: Dictionary in MODES:
			for seed: int in SEEDS:
				var key := _key(mode, roster_name, seed)
				var base: Dictionary = baselines[key]
				var active := _run(mode, roster, seed, kind)
				var diverged: bool = active.events != base.events
				changed += int(diverged)
				_check(active.valid, "focused terminal, rewards, perk cadence and caps: %s/%s" % [key, kind])
				if roster_name == "starter":
					_check(active.won, "starter roster with focus preserves the validated win: %s/%s" % [key, kind])
				if mode.stage == "stage02" and mode.tier == 2 and seed == 104:
					var slow := _run(mode, roster, seed, kind, 1, 0.05)
					_check(slow.valid and slow.events == active.events and slow.ticks == active.ticks and slow.core == active.core and slow.won == active.won, "focused simulation stays deterministic across frame cadence and ×1/×4: " + kind)
				result.append({"key": key, "focus": kind, "differs": diverged, "base_won": base.won, "won": active.won,
					"base_core": base.core, "core": active.core, "base_ticks": base.ticks, "ticks": active.ticks,
					"max_enemies": active.max_enemies, "max_projectiles": active.max_projectiles, "max_hazards": active.max_hazards})
		_check(changed > 0, "technique produces an observable event difference in seeded runs: " + kind)
	return result


func _run(mode: Dictionary, roster: Array[String], seed: int, focus := "", speed := 4, delta := 0.217) -> Dictionary:
	var sim := Model.new()
	var events := HashingContext.new()
	var snapshots := HashingContext.new()
	events.start(HashingContext.HASH_SHA256)
	snapshots.start(HashingContext.HASH_SHA256)
	var waves: Array[int] = []
	var perk_waves: Array[int] = []
	var results: Array[bool] = []
	sim.battle_event.connect(func(e: Dictionary) -> void:
		events.update(var_to_bytes(e))
		if e.type == "perk_offered":
			perk_waves.append(int(e.wave))
	)
	sim.wave_cleared.connect(func(wave: int) -> void: waves.append(wave))
	sim.run_finished.connect(func(won: bool) -> void: results.append(won))
	sim.set_speed(speed)
	sim.set_perk_preset(mode.preset)
	var args: Array = [mode.tier, roster, mode.rank, seed, mode.stage]
	if sim.has_method("active_focus"):
		args.append(focus)
	var valid := bool(sim.callv("start_run", args))
	var max_enemies := 0
	var max_projectiles := 0
	var max_hazards := 0
	for i in range(18000):
		sim.advance(delta)
		var snap := sim.snapshot()
		snapshots.update(var_to_bytes(snap))
		var alive := 0
		for actor: Dictionary in snap.actors:
			if actor.side == "enemy" and actor.hp > 0:
				alive += 1
		max_enemies = maxi(max_enemies, alive)
		max_projectiles = maxi(max_projectiles, snap.projectiles.size())
		max_hazards = maxi(max_hazards, snap.hazards.size())
		if not results.is_empty():
			break
	var terminal := sim.snapshot()
	sim.advance(1.0)
	var won := results == [true]
	valid = valid and results.size() == 1 and terminal.phase == "result" and sim.snapshot() == terminal
	valid = valid and max_enemies <= Model.MAX_ENEMIES and max_projectiles <= Model.MAX_PROJECTILES and max_hazards <= 1
	valid = valid and terminal.stage_id == mode.stage and terminal.tier == mode.tier
	for i in range(waves.size()):
		valid = valid and waves[i] == i + 1
	if won:
		valid = valid and waves.size() == 10 and perk_waves == [3, 6] and terminal.core_hp > 0
	else:
		valid = valid and waves.size() < 10 and terminal.core_hp == 0
	return {"valid": valid, "won": won, "ticks": terminal.battle_tick, "core": terminal.core_hp,
		"waves": waves, "perk_waves": perk_waves, "events": events.finish().hex_encode(), "snapshots": snapshots.finish().hex_encode(),
		"max_enemies": max_enemies, "max_projectiles": max_projectiles, "max_hazards": max_hazards}


func _key(mode: Dictionary, roster_name: String, seed: int) -> String:
	return "%s/%d/%s/%d" % [mode.stage, mode.tier, roster_name, seed]


func _fixture(roster: Array[String], focus: String) -> RefCounted:
	var sim := Model.new()
	assert(_start(sim, roster, focus))
	return sim


func _enemy(sim: RefCounted, pos: Vector2) -> Dictionary:
	var enemy: Dictionary = sim._make_actor("rod", "enemy", pos)
	sim._actors.append(enemy)
	return enemy


func _start(sim: RefCounted, roster: Array[String], focus: String, stage := "stage01") -> bool:
	return bool(sim.call("start_run", 1, roster, 0, 104, stage, focus))


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL ", message)
