extends SceneTree
## Run: godot --headless --path . --script res://game/combat/tests/battle_suite.gd

const Arena = preload("../battle.gd")
const STARTER: Array[String] = ["neutrophil", "monocyte", "lymphocyte"]
const SUPPORT: Array[String] = ["basophil", "monocyte", "eosinophil"]
const THREE_PERKS: Array[String] = ["surge", "bulwark", "tempo"]
const SIX_PERKS: Array[String] = ["precision", "aegis", "flow"]
var _checks: int = 0
var _failed: int = 0


func _initialize() -> void:
	_test_contract_and_rally()
	_test_rank()
	_test_offer_after_hitch()
	_test_perk_timing(1)
	_test_perk_timing(2)
	_test_perk_timing(4)
	_test_full()
	print("WBC combat: ", _checks - _failed, "/", _checks, " checks")
	quit(1 if _failed > 0 else 0)


func _test_contract_and_rally() -> void:
	var sim := Arena.new()
	var bad_roster: Array[String] = ["neutrophil", "monocyte", "monocyte"]
	var other_bad: Array[String] = ["neutrophil", "monocyte", "invalid_role"]
	_check(not sim.start_run(1, bad_roster, 0, 104) and not sim.start_run(1, other_bad, 0, 104) and not sim.start_run(3, STARTER, 0, 104), "unsupported tiers and invalid lineups are rejected")
	_check(sim.start_run(1, STARTER, 0, 104), "known three-unit lineup starts")
	_check(not sim.set_speed(3) and not sim.set_perk_preset("bogus"), "invalid speed and perk preset rejected")
	var snap := sim.snapshot()
	var before: Dictionary = snap["actors"][0]
	var start: Vector2 = before["pos"]
	var hp := int(before["hp"])
	before["hp"] = 1
	_check(sim.snapshot()["actors"][0]["hp"] == hp, "view snapshot cannot mutate HP authority")
	_check(not sim.choose_perk("surge") and not sim.rally(Vector2(INF, 10.0)), "reject invalid gameplay commands")
	_check(sim.rally(Vector2(255.0, 278.0)) and not sim.rally(Vector2(250.0, 270.0)), "rally applies once during cooldown")
	sim.advance(0.049)
	_check(sim.snapshot()["battle_tick"] == 0, "elapsed below fixed tick never steps combat")
	sim.advance(0.001)
	var after := sim.snapshot()
	var next_pos: Vector2 = after["actors"][0]["pos"]
	_check(after["battle_tick"] == 1 and next_pos.x > start.x and next_pos.y < start.y, "elapsed carry executes one tick and rallies a live ally towards the cue")
	sim.advance(2.65)
	_check(is_zero_approx(float(sim.snapshot()["rally_remaining"])) and float(sim.snapshot()["rally_cooldown"]) > 0.0, "rally expires while cooldown persists")
	sim.advance(9.3)
	_check(sim.rally(Vector2(-100.0, 900.0)) and sim.snapshot()["rally_point"] == Vector2(30.0, 395.0), "rally unlocks after 12 seconds and validly clamps arena point")


func _test_rank() -> void:
	var zero := _rank_probe(0)
	var five := _rank_probe(5)
	var low := _rank_probe(-200)
	var high := _rank_probe(200)
	_check(zero == low and five == high, "attack ranks clamp exactly to 0..5")
	_check(zero["core"] == five["core"] and zero["hp"] == five["hp"], "team rank never scales ally HP or core HP")
	_check(five["damage"] == 30 and zero["damage"] == 25, "rank 5 is exactly +20% on the live neutrophil strike")


func _rank_probe(rank: int) -> Dictionary:
	# Use a fixed scripted positioning input so the first neutrophil strike
	# lands before the first spike is removed by the ranged ally.
	var sim := Arena.new()
	sim.start_run(1, STARTER, rank, 104)
	var start := sim.snapshot()
	var hps: Array[int] = []
	for actor: Dictionary in start["actors"]:
		hps.append(int(actor["max_hp"]))
	var hits: Array[int] = []
	sim.battle_event.connect(func(event: Dictionary) -> void:
		if event["type"] == "hit" and int(event["id"]) == 1 and int(event["target_id"]) > 3:
			hits.append(int(event["amount"]))
	)
	sim.rally(Vector2(120.0, 95.0))
	for i: int in range(750):
		sim.advance(0.05)
		if not hits.is_empty():
			break
	return {"hp": hps, "core": start["core_max"], "damage": hits[0] if not hits.is_empty() else -1}


func _test_offer_after_hitch() -> void:
	var sim := Arena.new()
	sim.start_run(1, STARTER, 0, 104)
	sim.advance(147.333)
	var first := sim.snapshot()
	_check(first["phase"] == "perk" and first["wave"] == 3 and is_equal_approx(float(first["perk_remaining"]), 10.0), "pre-offer frame hitch cannot consume any of the displayed ten seconds")
	sim.advance(10.0)
	_check(sim.snapshot()["phase"] == "intermission" and sim.snapshot()["picked_perks"] == ["tempo"], "one unscaled post-offer ten-second update resolves exactly once")


func _test_perk_timing(speed: int) -> void:
	var sim := Arena.new()
	sim.set_speed(speed)
	sim.set_perk_preset("defense")
	sim.start_run(1, STARTER, 0, 104)
	var p3 := _until_phase(sim, "perk", 4000)
	_check(p3["wave"] == 3 and _choice_ids(p3) == THREE_PERKS and is_equal_approx(float(p3["perk_remaining"]), 10.0), "%sx wave 3 offers the three expected perks for ten elapsed seconds" % speed)
	sim.advance(9.999)
	var almost := sim.snapshot()
	_check(almost["phase"] == "perk" and almost["picked_perks"].is_empty() and almost["battle_tick"] == p3["battle_tick"] and is_equal_approx(float(almost["perk_remaining"]), 0.001), "%sx preset does not resolve at 9.999s and combat does not advance" % speed)
	sim.advance(0.001)
	var exact := sim.snapshot()
	_check(exact["phase"] == "intermission" and exact["picked_perks"] == ["bulwark"] and exact["battle_tick"] == p3["battle_tick"], "%sx picks only the selected preset at exactly 10.000s" % speed)
	var p6 := _until_phase(sim, "perk", 4000)
	_check(p6["wave"] == 6 and _choice_ids(p6) == SIX_PERKS and not sim.choose_perk("surge"), "%sx wave 6 uses distinct choices and rejects stale wave-3 ids" % speed)
	_check(sim.choose_perk("precision") and not sim.choose_perk("flow") and sim.snapshot()["picked_perks"] == ["bulwark", "precision"], "%sx explicit selection wins once and cannot be repeated" % speed)


func _test_full() -> void:
	var one := _run(1, 0, 104, 1, "balanced", STARTER, 0.05)
	var two := _run(1, 0, 104, 2, "balanced", STARTER, 0.07)
	var four := _run(1, 0, 104, 4, "balanced", STARTER, 0.217)
	var report := one["state"] as Dictionary
	var tick_count := int(report["battle_tick"])
	var sec := float(tick_count) * Arena.TICK_SECONDS
	_check(one["terminal"] == [true] and one["waves"] == [1, 2, 3, 4, 5, 6, 7, 8, 9, 10] and report["core_hp"] > 0, "rank-0 tier I wins all ten waves with one result and a living core")
	_check(sec + 20.0 >= 480.0 and sec + 20.0 <= 720.0, "rank-0 tier I takes 8–12 min at 1x including both choice windows (%.2fs)" % (sec + 20.0))
	_check(one["event_stream"] == two["event_stream"] and two["event_stream"] == four["event_stream"], "full-run seeded event stream deterministic at 1x/2x/4x and uneven delta")
	_check(one["boss_count"] == 1 and one["boss_stages"] == [1, 2] and one["telegraphs"] >= 1 and one["bursts"] >= 1, "only one live final boss, both health phases and a real telegraph/burst")
	_check(one["prism_windup"], "prism fires only after its live seven-tick warning")
	_check(one["perk_waves"] == [3, 6] and report["picked_perks"] == ["tempo", "flow"], "only the scheduled two preset decisions across the ten-wave run")
	for seed: int in [104, 271, 313]:
		var bad := _run(2, 0, seed, 4, "balanced", STARTER, 0.05)
		var prepared := _run(2, 5, seed, 4, "defense", STARTER, 0.05)
		_check(bad["terminal"] == [false] and bad["state"]["core_hp"] == 0, "tier II can defeat the initial lineup at seed %s" % seed)
		_check(prepared["terminal"] == [true] and prepared["state"]["wave"] == 10, "tier II is winnable with rank-5 defense at seed %s" % seed)
	var alt := _run(1, 0, 104, 4, "defense", SUPPORT, 0.05)
	_check(alt["terminal"] == [true] and alt["shields"] > 0, "unlocked support grants real shields without blocking a full clear")
	_check(alt["splash"], "unlocked area strike damages multiple unique enemies on the same real attack tick")


func _run(tier: int, rank: int, seed: int, speed: int, preset: String, roster: Array[String], delta: float) -> Dictionary:
	var sim := Arena.new()
	var stream: Array[Dictionary] = []
	var waves: Array[int] = []
	var terminal: Array[bool] = []
	sim.battle_event.connect(func(e: Dictionary) -> void: stream.append(e))
	sim.wave_cleared.connect(func(w: int) -> void: waves.append(w))
	sim.run_finished.connect(func(w: bool) -> void: terminal.append(w))
	sim.set_speed(speed)
	sim.set_perk_preset(preset)
	sim.start_run(tier, roster, rank, seed)
	for i: int in range(16000):
		sim.advance(delta)
		if not terminal.is_empty():
			break
	var final_state := sim.snapshot()
	sim.advance(30.0)
	var boss_count := 0
	var stages: Array[int] = []
	var offers: Array[int] = []
	var telegraphs := 0
	var bursts := 0
	var shields := 0
	var prism_windups: Dictionary = {}
	var prism_valid_shots := 0
	var prism_invalid_shots := 0
	var area_hits: Dictionary = {}
	var eosinophil := roster.find("eosinophil") + 1
	var splash := false
	for event: Dictionary in stream:
		match event["type"]:
			"spawn":
				if event["kind"] == "boss":
					boss_count += 1
			"boss_stage":
				stages.append(int(event["stage"]))
			"perk_offered":
				offers.append(int(event["wave"]))
			"telegraph":
				telegraphs += 1
			"burst":
				bursts += 1
			"shield":
				shields += 1
			"windup":
				prism_windups[event["id"]] = event["tick"]
			"attack":
				if event["kind"] == "prism":
					if prism_windups.has(event["id"]) and int(event["tick"]) - int(prism_windups[event["id"]]) == 7:
						prism_valid_shots += 1
					else:
						prism_invalid_shots += 1
			"hit":
				if eosinophil > 0 and int(event["id"]) == eosinophil:
					if area_hits.has(event["tick"]) and area_hits[event["tick"]] != event["target_id"]:
						splash = true
					area_hits[event["tick"]] = event["target_id"]
	return {
		"state": final_state, "event_stream": stream, "waves": waves, "terminal": terminal,
		"boss_count": boss_count, "boss_stages": stages, "telegraphs": telegraphs, "bursts": bursts,
		"perk_waves": offers, "prism_windup": prism_valid_shots > 0 and prism_invalid_shots == 0,
		"shields": shields, "splash": splash,
	}


func _choice_ids(state: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for option: Dictionary in state["perk_choices"]:
		ids.append(str(option["id"]))
	return ids


func _until_phase(sim: Arena, phase: String, max_steps: int) -> Dictionary:
	var state := sim.snapshot()
	for i: int in range(max_steps):
		if state["phase"] == phase or state["phase"] == "result":
			return state
		sim.advance(Arena.TICK_SECONDS)
		state = sim.snapshot()
	return state


func _check(ok: bool, title: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("PASS " if ok else "FAIL ", title)
