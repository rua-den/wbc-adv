extends SceneTree
## Run: godot --headless --path . --script res://game/combat/tests/battle_slice_suite.gd

const Arena = preload("../battle.gd")
const STARTER: Array[String] = ["neutrophil", "monocyte", "lymphocyte"]
var _checks: int = 0
var _failed: int = 0


func _initialize() -> void:
	var primary := _run_slice(1, 0.05)
	var accelerated := _run_slice(4, 0.217)
	var speed := primary["state"] as Dictionary
	var fast := accelerated["state"] as Dictionary
	_check(speed["battle_tick"] == fast["battle_tick"] and speed["core_hp"] == fast["core_hp"], "1× and 4× reach identical fixed-tick state")
	_check(primary["events"] == accelerated["events"], "complete seeded event streams match across speed and frame cadence")
	_check(speed["phase"] == "result" and speed["result"] == "win" and int(speed["wave"]) == 3, "unassisted three-wave slice wins")
	_check(primary["waves"] == [1, 2, 3] and primary["terminal"] == [true], "three unique clear callbacks and one terminal result")
	_check(primary["kinds"] == {"spike": true, "rod": true}, "S1 uses spike and rod only")
	_check(primary["offers"] == 0, "terminal slice wave grants no inert perk")
	_check(primary["shots"] > 0, "live ranged projectiles are visible in snapshots")
	_check(primary["retargeted"], "living allies reacquire different enemy targets after kills")
	_check(primary["max_enemy"] <= Arena.MAX_ENEMIES and primary["max_shots"] <= Arena.MAX_PROJECTILES, "snapshot actors/projectiles stay bounded")
	_check(primary["frames_ok"], "snapshots have unique IDs, finite arena positions, bounded HP and valid animation flags")
	print("WBC battle slice: ", _checks - _failed, "/", _checks, " checks. Natural simulated duration (seconds): ", float(speed["battle_tick"]) * Arena.TICK_SECONDS)
	quit(1 if _failed > 0 else 0)


func _run_slice(speed: int, delta: float) -> Dictionary:
	var sim := Arena.new()
	var events: Array[Dictionary] = []
	var waves: Array[int] = []
	var terminal: Array[bool] = []
	sim.battle_event.connect(func(event: Dictionary) -> void: events.append(event))
	sim.wave_cleared.connect(func(wave: int) -> void: waves.append(wave))
	sim.run_finished.connect(func(won: bool) -> void: terminal.append(won))
	sim.wave_limit = 3
	_check(sim.set_speed(speed) and sim.start_run(1, STARTER, 0, 104), "valid slice setup at %sx" % speed)
	var state := sim.snapshot()
	_check(state["actors"].size() == 3 and int(state["core_hp"]) == int(state["core_max"]), "only the three selected allies start at full health")
	var kinds: Dictionary = {}
	var offers := 0
	var shot_frames := 0
	var max_enemy := 0
	var max_shots := 0
	var frames_ok := true
	var last_target: Dictionary = {}
	var retargeted := false
	for i: int in range(3500):
		sim.advance(delta)
		state = sim.snapshot()
		var ids: Dictionary = {}
		var enemies := 0
		for actor: Dictionary in state["actors"]:
			var id := int(actor["id"])
			var pos: Vector2 = actor["pos"]
			var hp := int(actor["hp"])
			if ids.has(id) or not pos.is_finite() or pos.x < 0.0 or pos.x > 360.0 or pos.y < 0.0 or pos.y > 440.0 or hp < 0 or hp > int(actor["max_hp"]) or actor["anim"] not in ["idle", "move", "action", "death"] or int(actor["facing"]) not in [-1, 1]:
				frames_ok = false
			ids[id] = true
			if actor["side"] == "enemy":
				kinds[actor["kind"]] = true
				if hp > 0:
					enemies += 1
			elif hp > 0 and int(actor["target_id"]) > 0:
				if last_target.has(id) and last_target[id] != actor["target_id"]:
					retargeted = true
				last_target[id] = actor["target_id"]
		var num_shots: int = state["projectiles"].size()
		max_shots = maxi(max_shots, num_shots)
		max_enemy = maxi(max_enemy, enemies)
		if num_shots > 0:
			shot_frames += 1
		if state["phase"] == "perk":
			offers += 1
		if state["phase"] == "result":
			break
	sim.advance(delta * 4)
	return {
		"events": events, "waves": waves, "terminal": terminal, "kinds": kinds, "offers": offers,
		"shots": shot_frames, "retargeted": retargeted, "frames_ok": frames_ok,
		"state": state, "max_enemy": max_enemy, "max_shots": max_shots,
	}


func _check(ok: bool, title: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("PASS " if ok else "FAIL ", title)
