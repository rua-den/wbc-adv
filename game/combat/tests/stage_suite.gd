extends SceneTree
## WBC V0.2B canonical stage data, actual native run and hazard invariants.
## godot --headless --path . -s res://game/combat/tests/stage_suite.gd

const Model = preload("../battle.gd")
const Data = preload("../../data/battle_data.gd")
const STARTER: Array[String] = ["neutrophil", "monocyte", "lymphocyte"]
const SUPPORT: Array[String] = ["basophil", "monocyte", "lymphocyte"]
const TEN_WAVES := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]

var _checks := 0
var _failures := 0

func _initialize() -> void:
	_test_resolver()
	for seed: int in [104, 271, 313]:
		_check_clear(_run(1, 1, seed, "balanced", STARTER), "02I rank1 balanced", seed, 35)
		_check_clear(_run(2, 5, seed, "defense", STARTER), "02II rank5 defense", seed, 45)
		_check_clear(_run(2, 5, seed, "balanced", SUPPORT), "02II rank5 support+balanced", seed, 45)
		var defeat := _run(2, 0, seed, "balanced", STARTER)
		_ok(defeat.terminal == [false] and int(defeat.core) == 0 and defeat.waves == TEN_WAVES.slice(0, 9), "02II unprepared seed %d loses without awarding W10" % seed)
		_ok(defeat.valid_state and defeat.hazard_ok and defeat.bands_ok, "02II defeated seed %d retains stage and hazard/cap invariants" % seed)
	var normal := _run(1, 1, 104, "balanced", STARTER)
	var fast := _run(1, 1, 104, "balanced", STARTER, 4, 0.217)
	_ok(normal.events == fast.events and normal.ticks == fast.ticks and normal.core == fast.core and normal.waves == fast.waves, "Stage02 seeded event stream and terminal fixed ticks identical with accelerated uneven frame cadence")
	print("WBC Stage02: %d/%d PASS" % [_checks - _failures, _checks])
	quit(0 if _failures == 0 else 1)


func _test_resolver() -> void:
	var original := Data.resolve_stage("stage01")
	var new_stage := Data.resolve_stage("stage02")
	_ok(original.waves == Data.WAVES and original.waves.size() == 10 and new_stage.waves.size() == 10, "one resolver preserves legacy waves and supplies ten new waves")
	_ok(new_stage.name == "Ngã ba mạch" and new_stage.boss_name == "Nang Chúa" and new_stage.arena_path == "res://assets/stages/stage02/arena.png" and new_stage.boss_sprite == "res://assets/stages/stage02/boss.png", "canonical new stage art/title metadata")
	_ok(Data.resolve_stage("unknown").is_empty(), "unknown stage cannot resolve")
	var saved_first: Dictionary = new_stage.waves[0].duplicate(true)
	new_stage.waves[0].packs.clear()
	_ok(Data.resolve_stage("stage02").waves[0] == saved_first, "resolver returns detached data, not a mutable canonical reference")
	var boss_count := 0
	var content_ok := true
	var seen_bands := {}
	for wave in Data.resolve_stage("stage02").waves:
		if wave.bands.size() != wave.packs.size():
			content_ok = false
		for band in wave.bands:
			if band not in [0, 1, 2]:
				content_ok = false
			seen_bands[band] = true
		for pack in wave.packs:
			if pack.is_empty() or pack.size() > Model.MAX_ENEMIES:
				content_ok = false
			for kind in pack:
				if kind not in ["spike","rod","prism","boss"]:
					content_ok = false
				boss_count += 1 if kind == "boss" else 0
	_ok(content_ok and boss_count == 1 and seen_bands.size() == 3, "authored packs use only the three shared enemies, one boss, three valid ingress bands")
	var sim := Model.new()
	_ok(sim.start_run(1, STARTER, 1, 104, "stage02") and sim.snapshot().stage_id == "stage02", "explicit Stage02 starts with scoped metadata")
	var before := sim.snapshot()
	_ok(not sim.start_run(1, STARTER, 1, 104, "invalid") and sim.snapshot() == before, "invalid stage leaves current run completely untouched")
	_ok(sim.start_run(1, STARTER, 1, 104) and sim.snapshot().stage_id == "stage01" and sim.snapshot().wave == 1, "legacy four-argument call resets to Stage01 without stale stage state")


func _check_clear(row: Dictionary, label: String, seed: int, payout: int) -> void:
	var context := "%s seed %d" % [label, seed]
	_ok(row.terminal == [true] and row.waves == TEN_WAVES and int(row.core) > 0, context + " unattended full clear exactly once")
	_ok(row.valid_state and row.bands_ok and row.spawn_complete, context + " authored ingress and all actor/projectile invariants")
	_ok(row.boss_count == 1 and row.boss_stages == [1,2] and row.hazard_ok and row.phase2.size() >= 2 and row.pending_warnings == 0, context + " authentic one boss and alternating resolved phase2 pattern")
	_ok(row.perk_waves == [3, 6] and absf(float(row.elapsed) - (int(row.ticks) * 0.05 + 20.0)) < 0.001, context + " unchanged unscaled perks and actual 1x elapsed")
	print("MATRIX ", context, " ticks=", row.ticks, " elapsed1x=", row.elapsed, " payout=", payout, " ratio/min=", float(payout) * 60.0 / float(row.elapsed), " max_alive=", row.max_enemies, " max_shots=", row.max_shots, " max_hazards=", row.max_hazards, " phase2=", row.phase2)


func _run(tier: int, rank: int, seed: int, preset: String, roster: Array[String], speed := 1, delta := 0.05) -> Dictionary:
	var sim := Model.new()
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	var waves: Array[int] = []
	var terminal: Array[bool] = []
	var boss_stages: Array[int] = []
	var perk_waves: Array[int] = []
	var phase2: Array[int] = []
	var spawns: Array[Dictionary] = []
	var expected := []
	var warnings := {}
	var flags := {"hazard_ok":true, "boss_count":0, "wave":0}
	var definition := Data.resolve_stage("stage02")
	for wave in definition.waves:
		var i := 0
		for pack in wave.packs:
			for j in pack.size():
				expected.append({"kind":pack[j], "center":definition.ingress[int(wave.bands[i])], "offset":(j * 2 - pack.size() + 1) * 19, "y":30+j*7})
			i += 1
	sim.battle_event.connect(func(e: Dictionary) -> void:
		trace.update(var_to_bytes(e))
		match e.type:
			"spawn":
				spawns.append(e)
				if e.kind == "boss":
					flags.boss_count += 1
			"boss_stage":
				boss_stages.append(int(e.stage))
			"perk_offered":
				perk_waves.append(int(e.wave))
			"telegraph":
				if not warnings.is_empty():
					flags.hazard_ok = false
				warnings[e.id] = e
				var side := int(e.pattern_side)
				var anchor: Vector2 = e.anchor
				var pos: Vector2 = e.pos
				if side == 0:
					if pos != anchor or int(e.radius) != 35 or int(e.ticks) != 24 or not phase2.is_empty():
						flags.hazard_ok = false
				else:
					if side != (-1 if phase2.size() % 2 == 0 else 1) or int(e.radius) != 40 or int(e.ticks) != 20 or pos != Vector2(clampf(anchor.x + 26.0 * side, 40.0, 320.0), anchor.y):
						flags.hazard_ok = false
					phase2.append(side)
			"burst":
				if not warnings.has(e.id):
					flags.hazard_ok = false
				else:
					var warning: Dictionary = warnings[e.id]
					if int(e.tick) != int(warning.tick) + int(warning.ticks) or e.pos != warning.pos or e.radius != warning.radius:
						flags.hazard_ok = false
					warnings.erase(e.id)
	)
	sim.wave_cleared.connect(func(w: int) -> void: waves.append(w))
	sim.run_finished.connect(func(won: bool) -> void: terminal.append(won))
	sim.set_speed(speed)
	sim.set_perk_preset(preset)
	assert(sim.start_run(tier, roster, rank, seed, "stage02"))
	var valid_state := true
	var max_enemies := 0
	var max_shots := 0
	var max_hazards := 0
	var elapsed := 0.0
	for i in range(16000):
		sim.advance(delta)
		elapsed += delta
		var snap := sim.snapshot()
		var alive := 0
		var seen := {}
		for actor: Dictionary in snap.actors:
			var pos: Vector2 = actor.pos
			if seen.has(actor.id) or pos.x < 0 or pos.x > 360 or pos.y < 0 or pos.y > 440 or not pos.is_finite() or actor.hp < 0 or actor.hp > actor.max_hp:
				valid_state = false
			seen[actor.id] = true
			if actor.kind == "boss" and int(actor.max_hp) != (1486 if tier == 2 else 1170):
				valid_state = false
			if actor.side == "enemy" and int(actor.hp) > 0:
				alive += 1
		max_enemies = maxi(max_enemies, alive)
		max_shots = maxi(max_shots, snap.projectiles.size())
		max_hazards = maxi(max_hazards, snap.hazards.size())
		if max_enemies > Model.MAX_ENEMIES or max_shots > Model.MAX_PROJECTILES or max_hazards > 1 or snap.stage_id != "stage02" or snap.core_hp < 0 or snap.core_hp > snap.core_max:
			valid_state = false
		if not terminal.is_empty():
			break
	var final := sim.snapshot()
	sim.advance(4.0)
	var bands_ok := spawns.size() <= expected.size()
	for i in mini(spawns.size(), expected.size()):
		var spawn: Dictionary = spawns[i]
		var spec: Dictionary = expected[i]
		var pos: Vector2 = spawn.pos
		if spawn.kind != spec.kind or pos.y != spec.y or (pos.x != 180 if spawn.kind == "boss" else absf(pos.x - float(spec.center + spec.offset)) > 7.0):
			bands_ok = false
	return {"terminal":terminal,"waves":waves,"core":final.core_hp,"ticks":final.battle_tick,"elapsed":elapsed,
		"events":trace.finish().hex_encode(),"boss_count":flags.boss_count,"boss_stages":boss_stages,"phase2":phase2,
		"hazard_ok":flags.hazard_ok,"pending_warnings":warnings.size(),"valid_state":valid_state,"bands_ok":bands_ok,
		"spawn_complete":spawns.size() == expected.size(),"perk_waves":perk_waves,"max_enemies":max_enemies,"max_shots":max_shots,"max_hazards":max_hazards}


func _ok(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL ", note)
