class_name Battle
extends RefCounted
## Deterministic run simulation. Presentation observes snapshots and signals;
## only this object can change combat health, outcomes, and perk state.

signal wave_cleared(wave: int)
signal run_finished(won: bool)
signal battle_event(event: Dictionary)

const Data = preload("../data/battle_data.gd")
const TICK_SECONDS := 0.05
const TICKS_PER_SECOND := 20
const PERK_TICKS := 10 * TICKS_PER_SECOND
const INTERMISSION_TICKS := 26
const RALLY_DURATION := 54
const RALLY_CYCLE := 240
const CORE_POS := Vector2(180, 400)
const MAX_ENEMIES := 24
const MAX_PROJECTILES := 40
const BOSS_CAST_REACH := 146
const CORE_ID := 0
const NO_TARGET := -1

# The short slice configures this to 3. The shipped run uses 10.
var wave_limit: int = 10

var _rng := RandomNumberGenerator.new()
var _actors: Array[Dictionary] = []
var _shots: Array[Dictionary] = []
var _hazards: Array[Dictionary] = []
var _perk_choices: Array[Dictionary] = []
var _picked_perks: Array[String] = []
var _perk_preset: String = "balanced"
var _phase: String = "idle"
var _result: String = ""
var _tier: int = 1
var _stage_id: String = "stage01"
var _definition: Dictionary = {}
var _wave: int = 0
var _run_serial: int = 0
var _end_wave: int = 10
var _rank: int = 0
var _focus_id: String = ""
var _focus_value: int = 0
var _game_tick: int = 0
var _wave_tick: int = 0
var _pack_index: int = 0
var _core_hp: int = 1
var _core_max: int = 1
var _next_id: int = 1
var _speed: int = 1
var _leftover: float = 0.0
var _perk_ticks: int = 0
var _intermission_ticks: int = 0
var _bonus_damage: int = 0
var _bonus_guard: int = 0
var _bonus_tempo: int = 0
var _synergies := {
	"attack": {"rank":0, "procs":0, "amount":0},
	"defense": {"rank":0, "procs":0, "amount":0},
	"balanced": {"rank":0, "procs":0, "amount":0},
}
var _defense_ready_tick: int = 0
var _balanced_ready_tick: int = 0
var _rally_ticks: int = 0
var _rally_cooldown: int = 0
var _rally_point: Vector2 = Vector2.ZERO


func start_run(tier: int, roster: Array[String], team_rank: int, seed: int, stage_id: String = "stage01", focus_id: String = "") -> bool:
	if tier < 1 or tier > 2 or roster.size() != 3:
		return false
	var definition := Data.resolve_stage(stage_id)
	if definition.is_empty():
		return false
	var seen: Dictionary = {}
	for kind: String in roster:
		if not Data.ALLIES.has(kind) or seen.has(kind):
			return false
		seen[kind] = true
	if not focus_id.is_empty() and (not seen.has(focus_id) or not Data.MASTERY_TECHNIQUES.has(focus_id)):
		return false
	_run_serial += 1
	_rng.seed = seed
	_tier = tier
	_stage_id = stage_id
	_definition = definition
	_rank = clampi(team_rank, 0, 5)
	_focus_id = focus_id
	_focus_value = 0 if focus_id.is_empty() else int(Data.MASTERY_TECHNIQUES[focus_id]["value"])
	_end_wave = clampi(wave_limit, 1, _definition["waves"].size())
	_core_max = 320
	_core_hp = _core_max
	_wave = 0
	_game_tick = 0
	_next_id = 1
	_leftover = 0.0
	_actors.clear()
	_shots.clear()
	_hazards.clear()
	_perk_choices.clear()
	_picked_perks.clear()
	_perk_ticks = 0
	_intermission_ticks = 0
	_bonus_damage = 0
	_bonus_guard = 0
	_bonus_tempo = 0
	for family: String in _synergies:
		_synergies[family] = {"rank":0, "procs":0, "amount":0}
	_defense_ready_tick = 0
	_balanced_ready_tick = 0
	_rally_ticks = 0
	_rally_cooldown = 0
	_rally_point = Vector2.ZERO
	_result = ""
	for i: int in range(roster.size()):
		var spawn_pos := Vector2(100 + 80 * i, 311)
		if roster[i] == "monocyte":
			spawn_pos.y -= 22
		_actors.append(_make_actor(roster[i], "ally", spawn_pos))
	_begin_wave(1)
	return true


func active_focus() -> String:
	return _focus_id


func set_speed(multiplier: int) -> bool:
	if multiplier != 1 and multiplier != 2 and multiplier != 4:
		return false
	_speed = multiplier
	return true


func set_perk_preset(preset: String) -> bool:
	if preset != "attack" and preset != "defense" and preset != "balanced":
		return false
	_perk_preset = preset
	return true


## Consume unscaled elapsed seconds. Only battle and intermission run faster;
## the perk countdown remains ten elapsed seconds independent of speed.
func advance(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0 or _phase == "idle" or _phase == "result":
		return

	# Carry sub-tick elapsed time instead of rounding each incoming frame.
	var accumulated := _leftover + delta
	var tick_count := int(floor((accumulated + 0.000000001) / TICK_SECONDS))
	var serial := _run_serial
	_leftover = maxf(0.0, accumulated - float(tick_count) * TICK_SECONDS)
	for i: int in range(tick_count):
		if _phase == "result" or serial != _run_serial:
			return
		if _phase == "perk":
			_perk_ticks -= 1
			if _perk_ticks == 0:
				_pick_preset_perk()
		else:
			for j: int in range(_speed):
				_step_game()
				if _phase == "result" or serial != _run_serial:
					return
				if _phase == "perk":
					# Already-consumed combat-frame time must not shorten the
					# newly presented decision window, even after a long hitch.
					_leftover = 0.0
					return


func choose_perk(id: String) -> bool:
	if _phase != "perk":
		return false
	for option: Dictionary in _perk_choices:
		if str(option["id"]) != id:
			continue
		var family := String(option["family"])
		var bonus := int(option["bonus_percent"])
		var heal := int(option["heal_percent"])
		match family:
			"attack":
				_bonus_damage += bonus
			"defense":
				_bonus_guard += bonus
				_heal_core(heal)
			"balanced":
				_bonus_tempo += bonus
				_heal_allies(heal)
		_synergies[family]["rank"] = int(option["rank"])
		_picked_perks.append(id)
		_perk_choices.clear()
		_perk_ticks = 0
		_event("perk_selected", {"id": id})
		_enter_intermission()
		return true
	return false


func rally(point: Vector2) -> bool:
	if _phase != "battle" or _rally_cooldown != 0 or not point.is_finite():
		return false
	_rally_point = Vector2(roundi(clampf(point.x, 30.0, 330.0)), roundi(clampf(point.y, 26.0, 395.0)))
	_rally_ticks = RALLY_DURATION
	_rally_cooldown = RALLY_CYCLE
	_event("rally", {"pos": _rally_point})
	return true


func snapshot() -> Dictionary:
	var actors: Array[Dictionary] = []
	for actor: Dictionary in _actors:
		actors.append({
			"id": actor["id"], "side": actor["side"], "kind": actor["kind"], "pos": actor["pos"],
			"hp": actor["hp"], "max_hp": actor["max_hp"], "anim": actor["anim"],
			"facing": actor["facing"], "target_id": actor["target"], "shield": actor["shield"],
			"windup_remaining": float(actor["windup_ticks"]) * TICK_SECONDS,
			"boss_stage": actor["boss_stage"],
		})
	var shots: Array[Dictionary] = []
	for shot: Dictionary in _shots:
		shots.append({"id": shot["id"], "side": shot["side"], "kind": shot["kind"], "pos": shot["pos"]})
	var state := {
		"wave": _wave, "wave_limit": _end_wave, "tier": _tier, "phase": _phase,
		"result": _result, "speed": _speed, "battle_tick": _game_tick,
		"core_hp": _core_hp, "core_max": _core_max, "core_pos": CORE_POS,
		"rally_point": _rally_point, "rally_remaining": float(_rally_ticks) * TICK_SECONDS,
		"rally_cooldown": float(_rally_cooldown) * TICK_SECONDS,
		"actors": actors, "projectiles": shots, "hazards": _hazards.duplicate(true),
		"perk_choices": _perk_choices.duplicate(true),
		"perk_remaining": maxf(0.0, float(_perk_ticks) * TICK_SECONDS - _leftover),
		"picked_perks": _picked_perks.duplicate(), "stage_id": _stage_id,
	}
	if not _picked_perks.is_empty():
		state["synergy_summary"] = _synergies.duplicate(true)
	return state


func _begin_wave(number: int) -> void:
	_phase = "battle"
	_wave = number
	_wave_tick = 0
	_pack_index = 0
	_event("wave_started", {"wave": _wave})


func _step_game() -> void:
	_game_tick += 1
	if _rally_cooldown > 0:
		_rally_cooldown -= 1
	if _rally_ticks > 0:
		_rally_ticks -= 1
	if _phase == "intermission":
		_intermission_ticks -= 1
		if _intermission_ticks <= 0:
			_restore_between_waves()
			_begin_wave(_wave + 1)
		return
	if _phase != "battle":
		return
	_wave_tick += 1
	_prune_corpses()
	_spawn_ready_packs()
	_step_shots()
	_step_hazards()
	for actor: Dictionary in _actors:
		if _core_hp <= 0:
			break
		if int(actor["hp"]) > 0:
			_step_actor(actor)
	if _core_hp <= 0:
		_finish(false)
		return
	var wave_data: Dictionary = _definition["waves"][_wave - 1]
	var packs: Array = wave_data["packs"]
	if _pack_index == packs.size() and _enemy_count() == 0:
		_complete_wave()


func _spawn_ready_packs() -> void:
	var wave_data: Dictionary = _definition["waves"][_wave - 1]
	var packs: Array = wave_data["packs"]
	if _pack_index >= packs.size() or _wave_tick < 12 + _pack_index * int(wave_data["gap"]):
		return
	var pack: Array = packs[_pack_index]
	if _enemy_count() + pack.size() > MAX_ENEMIES:
		return
	var pack_x: int
	if wave_data.has("bands"):
		# No lane RNG for the original stage; its branch retains its exact
		# legacy random draw and every subsequent per-enemy jitter draw.
		pack_x = int(_definition["ingress"][int(wave_data["bands"][_pack_index])])
	else:
		pack_x = _rng.randi_range(78, 282)
	for i: int in range(pack.size()):
		var kind := str(pack[i])
		var offset := (i * 2 - pack.size() + 1) * 19
		var x := clampi(pack_x + offset + _rng.randi_range(-7, 7), 26, 334)
		if Data.ENEMIES[kind]["role"] == "boss":
			x = 180
		var actor := _make_actor(kind, "enemy", Vector2(x, 30 + i * 7))
		_actors.append(actor)
		_event("spawn", {"id": actor["id"], "kind": kind, "pos": actor["pos"], "side": "enemy"})
	_pack_index += 1


func _make_actor(kind: String, side: String, pos: Vector2) -> Dictionary:
	var data: Dictionary = Data.ALLIES[kind] if side == "ally" else Data.ENEMIES[kind]
	if side == "enemy" and kind == "boss" and _definition.has("boss_stats"):
		data = _definition["boss_stats"]
	var hp := int(data["hp"])
	var damage := int(data["damage"])
	if side == "ally":
		damage = _scaled(damage, 100 + _rank * 4)
	else:
		if str(data["role"]) != "boss":
			hp = _scaled(hp, 100 + (_wave - 1) * 4)
			damage = _scaled(damage, 100 + (_wave - 1) * 2)
		if _tier == 2:
			hp = _scaled(hp, 127)
			damage = _scaled(damage, 117)
	var range_px := int(data["range"])
	var interval := int(data["interval"])
	if side == "ally" and kind == _focus_id:
		if kind == "neutrophil":
			interval = _focus_value
		elif kind == "lymphocyte":
			range_px = _focus_value
	var id := _allocate_id()
	var actor := {
		"id": id, "kind": kind, "side": side, "pos": pos, "home": pos,
		"hp": hp, "max_hp": hp, "damage": damage, "range": range_px,
		"speed": int(data["move"]), "interval": interval, "role": str(data["role"]),
		"cooldown": 0, "action_ticks": 0, "death_ticks": 10, "shield": 0, "shield_cd": 70,
		"windup_ticks": 0, "locked_target": NO_TARGET,
		"anim": "idle", "facing": 1, "target": NO_TARGET, "boss_stage": 0, "boss_cd": 105,
	}
	if str(data["role"]) == "boss" and _definition.has("boss_hazard"):
		actor["boss_cd"] = int(_definition["boss_hazard"]["initial_cd"])
		actor["next_hazard_side"] = -1
	return actor



func _step_actor(actor: Dictionary) -> void:
	actor["cooldown"] = maxi(0, int(actor["cooldown"]) - 1)
	actor["action_ticks"] = maxi(0, int(actor["action_ticks"]) - 1)
	actor["anim"] = "action" if int(actor["action_ticks"]) > 0 else "idle"
	var side := str(actor["side"])
	var role := str(actor["role"])
	var here: Vector2 = actor["pos"]
	if int(actor["windup_ticks"]) > 0:
		_step_windup(actor)
		return
	var target := _find_target(actor)
	var target_id := NO_TARGET
	var there := here
	if not target.is_empty():
		target_id = int(target["id"])
		there = target["pos"]
	elif side == "enemy":
		target_id = CORE_ID
		there = CORE_POS
	actor["target"] = target_id
	if role == "support":
		_step_support(actor)
	elif role == "boss":
		_step_boss(actor, there)
	var range_px := int(actor["range"])
	if target_id != NO_TARGET and here.distance_squared_to(there) <= range_px * range_px:
		_face_towards(actor, there)
		if int(actor["cooldown"]) == 0:
			_attack(actor, target_id, there)
		return
	if side == "ally" and _rally_ticks > 0:
		var spread := (int(actor["id"]) - 2) * 19
		there = Vector2(clampf(_rally_point.x + spread, 15.0, 345.0), _rally_point.y)
	elif target_id == NO_TARGET:
		there = actor["home"]
	if here != there and int(actor["action_ticks"]) == 0:
		_face_towards(actor, there)
		actor["pos"] = _step_toward(here, there, int(actor["speed"]))
		actor["anim"] = "move"


func _find_target(actor: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_blocker: Dictionary = {}
	var best_distance := INF
	var best_blocker_distance := INF
	var side := str(actor["side"])
	var here: Vector2 = actor["pos"]
	var enemy_engage := maxi(74, int(actor["range"]) + 19)
	for candidate: Dictionary in _actors:
		if str(candidate["side"]) == side or int(candidate["hp"]) <= 0:
			continue
		var there: Vector2 = candidate["pos"]
		var distance := here.distance_squared_to(there)
		if side == "enemy" and distance > enemy_engage * enemy_engage:
			continue
		# Stable iteration order is increasing actor ID; exact ties retain it.
		if distance < best_distance:
			best_distance = distance
			best = candidate
		if side == "enemy" and str(candidate["role"]) == "blocker" and distance <= 48 * 48 and distance < best_blocker_distance:
			best_blocker_distance = distance
			best_blocker = candidate
	return best if best_blocker.is_empty() else best_blocker


func _attack(actor: Dictionary, target_id: int, there: Vector2) -> void:
	var role := str(actor["role"])
	var side := str(actor["side"])
	var cooldown := int(actor["interval"])
	var damage := int(actor["damage"])
	if side == "ally":
		damage = _scaled(damage, 100 + _bonus_damage)
		cooldown = _scaled(cooldown, 100 - _bonus_tempo)
	elif role == "boss" and int(actor["boss_stage"]) == 2:
		cooldown = maxi(12, cooldown - 5)
	actor["cooldown"] = cooldown
	if side == "enemy" and role == "ranged":
		actor["windup_ticks"] = 7
		actor["locked_target"] = target_id
		actor["anim"] = "action"
		_event("windup", {"id": actor["id"], "kind": actor["kind"], "target_id": target_id, "ticks": 7, "pos": actor["pos"]})
		return
	_release_attack(actor, target_id, there, damage)


func _step_windup(actor: Dictionary) -> void:
	actor["windup_ticks"] = int(actor["windup_ticks"]) - 1
	actor["anim"] = "action"
	var target_id := int(actor["locked_target"])
	actor["target"] = target_id
	if int(actor["windup_ticks"]) != 0:
		return
	actor["locked_target"] = NO_TARGET
	var there := CORE_POS
	if target_id != CORE_ID:
		var target := _get_actor(target_id)
		if target.is_empty() or int(target["hp"]) <= 0:
			return
		there = target["pos"]
	_face_towards(actor, there)
	_release_attack(actor, target_id, there, int(actor["damage"]))


func _release_attack(actor: Dictionary, target_id: int, there: Vector2, damage: int) -> void:
	var role := str(actor["role"])
	var side := str(actor["side"])
	actor["anim"] = "action"
	actor["action_ticks"] = 4
	_event("attack", {"id": actor["id"], "target_id": target_id, "kind": actor["kind"], "pos": there})
	if role == "ranged" or role == "support":
		if _shots.size() < MAX_PROJECTILES:
			_shots.append({
				"id": _allocate_id(), "side": side, "kind": actor["kind"], "pos": actor["pos"],
				"target": target_id, "damage": damage, "source": actor["id"], "ttl": 32,
			})
		return
	_damage(target_id, damage, int(actor["id"]))
	if role == "area":
		var splash := maxi(1, _scaled(damage, 63))
		var radius := _focus_value if str(actor["kind"]) == _focus_id else Data.EOSINOPHIL_SPLASH_RADIUS
		for other: Dictionary in _actors:
			if str(other["side"]) == side or int(other["hp"]) <= 0 or int(other["id"]) == target_id:
				continue
			var other_pos: Vector2 = other["pos"]
			if there.distance_squared_to(other_pos) <= radius * radius:
				_damage(int(other["id"]), splash, int(actor["id"]))


func _step_support(actor: Dictionary) -> void:
	actor["shield_cd"] = maxi(0, int(actor["shield_cd"]) - 1)
	if int(actor["shield_cd"]) != 0:
		return
	var here: Vector2 = actor["pos"]
	var reach := _focus_value if str(actor["kind"]) == _focus_id else Data.BASOPHIL_SHIELD_REACH
	var best: Dictionary = {}
	for candidate: Dictionary in _actors:
		if str(candidate["side"]) != "ally" or int(candidate["hp"]) <= 0 or int(candidate["id"]) == int(actor["id"]):
			continue
		var there: Vector2 = candidate["pos"]
		if there.distance_squared_to(here) > reach * reach:
			continue
		if best.is_empty() or int(candidate["hp"]) * int(best["max_hp"]) < int(best["hp"]) * int(candidate["max_hp"]):
			best = candidate
	if best.is_empty():
		return
	best["shield"] = mini(36, int(best["shield"]) + 24)
	actor["shield_cd"] = 100
	_event("shield", {"id": actor["id"], "target_id": best["id"], "amount": best["shield"], "pos": best["pos"]})


func _step_boss(actor: Dictionary, target_pos: Vector2) -> void:
	var stage := 1 if int(actor["hp"]) * 2 > int(actor["max_hp"]) else 2
	if int(actor["boss_stage"]) != stage:
		actor["boss_stage"] = stage
		if stage == 2 and _definition.has("boss_hazard"):
			actor["boss_cd"] = mini(int(actor["boss_cd"]), int(_definition["boss_hazard"]["phase2"]["entry_cd"]))
		_event("boss_stage", {"id": actor["id"], "stage": stage, "pos": actor["pos"]})
	actor["boss_cd"] = maxi(0, int(actor["boss_cd"]) - 1)
	if int(actor["boss_cd"]) != 0:
		return
	var here: Vector2 = actor["pos"]
	if here.distance_squared_to(target_pos) > BOSS_CAST_REACH * BOSS_CAST_REACH:
		return
	var duration := 23 if stage == 1 else 18
	var radius := 36 if stage == 1 else 53
	var power := 72 if stage == 1 else 92
	var cooldown := 112 if stage == 1 else 79
	var center := target_pos
	var anchor := target_pos
	var pattern_side := 0
	if _definition.has("boss_hazard"):
		# This is still the same damage/hazard list. No second scheduler or
		# hit path, and a warning cannot be overwritten by a later cast.
		if not _hazards.is_empty():
			return
		var parameters: Dictionary = _definition["boss_hazard"]["phase1" if stage == 1 else "phase2"]
		duration = int(parameters["duration"])
		radius = int(parameters["radius"])
		power = int(parameters["power"])
		cooldown = int(parameters["cd"])
		var pattern := String(_definition.get("boss_patterns", {}).get(actor["kind"], ""))
		if pattern == "far_ally":
			# Choose once at cast. Dead and out-of-reach allies are excluded; exact
			# distance ties resolve by ID, not by future movement or frame order.
			anchor = _far_boss_anchor(here, target_pos)
			center = anchor
		elif pattern == "sweep" or (pattern.is_empty() and stage == 2):
			# Stage03 Colossus sweeps both phases using its existing phase2 offset.
			# Stage02 retains the exact old phase2-only sequence and parameters.
			pattern_side = int(actor["next_hazard_side"])
			actor["next_hazard_side"] = -pattern_side
			var offset := int(_definition["boss_hazard"]["phase2"]["offset"])
			center.x = clampf(anchor.x + float(pattern_side * offset), float(radius), 360.0 - float(radius))
		# Matron keeps an unshifted engagement-target disc in both phases.
	actor["boss_cd"] = cooldown
	var telegraph := {
		"id": _allocate_id(), "kind": "burst", "pos": center, "radius": radius,
		"duration": duration, "remaining": duration, "damage": _scaled(int(actor["damage"]), power), "source": actor["id"],
	}
	_hazards.append(telegraph)
	var warning := {"id": telegraph["id"], "pos": center, "radius": radius, "ticks": duration}
	if _definition.has("boss_hazard"):
		warning["pattern_side"] = pattern_side
		warning["anchor"] = anchor
	_event("telegraph", warning)


func _far_boss_anchor(origin: Vector2, fallback: Vector2) -> Vector2:
	var selected := fallback
	var farthest := -1.0
	var selected_id := 0
	for ally: Dictionary in _actors:
		if String(ally["side"]) != "ally" or int(ally["hp"]) <= 0:
			continue
		var position: Vector2 = ally["pos"]
		var distance := origin.distance_squared_to(position)
		var id := int(ally["id"])
		if distance > BOSS_CAST_REACH * BOSS_CAST_REACH:
			continue
		if distance > farthest or (distance == farthest and id < selected_id):
			selected = position
			farthest = distance
			selected_id = id
	return selected


func _step_shots() -> void:
	for i: int in range(_shots.size() - 1, -1, -1):
		var shot: Dictionary = _shots[i]
		shot["ttl"] = int(shot["ttl"]) - 1
		var target_id := int(shot["target"])
		var there := CORE_POS
		if target_id != CORE_ID:
			var target := _get_actor(target_id)
			if target.is_empty() or int(target["hp"]) <= 0:
				_shots.remove_at(i)
				continue
			there = target["pos"]
		var here: Vector2 = shot["pos"]
		if here.distance_squared_to(there) <= 13 * 13:
			_damage(target_id, int(shot["damage"]), int(shot["source"]))
			_shots.remove_at(i)
		elif int(shot["ttl"]) == 0:
			_shots.remove_at(i)
		else:
			shot["pos"] = _step_toward(here, there, 12)


func _step_hazards() -> void:
	for i: int in range(_hazards.size() - 1, -1, -1):
		var hazard: Dictionary = _hazards[i]
		hazard["remaining"] = int(hazard["remaining"]) - 1
		if int(hazard["remaining"]) > 0:
			continue
		var center: Vector2 = hazard["pos"]
		var radius := int(hazard["radius"])
		var amount := int(hazard["damage"])
		var source := int(hazard["source"])
		_hazards.remove_at(i)
		_event("burst", {"id": hazard["id"], "pos": center, "radius": radius})
		for actor: Dictionary in _actors:
			if str(actor["side"]) != "ally" or int(actor["hp"]) <= 0:
				continue
			var pos: Vector2 = actor["pos"]
			if center.distance_squared_to(pos) <= radius * radius:
				_damage(int(actor["id"]), amount, source)
		if center.distance_squared_to(CORE_POS) <= radius * radius:
			_damage(CORE_ID, amount, source)


func _damage(target_id: int, amount: int, source: int) -> void:
	if target_id == CORE_ID:
		if _core_hp <= 0:
			return
		var old_hp := _core_hp
		_core_hp = maxi(0, _core_hp - _scaled(amount, 100 - _bonus_guard))
		_event("hit", {"id": source, "target_id": CORE_ID, "amount": old_hp - _core_hp, "pos": CORE_POS})
		return
	var target := _get_actor(target_id)
	if target.is_empty() or int(target["hp"]) <= 0:
		return
	var done := amount
	if str(target["side"]) == "ally":
		done = _scaled(done, 100 - _bonus_guard)
		if str(target["role"]) == "blocker":
			done = _scaled(done, _focus_value if str(target["kind"]) == _focus_id else Data.MONOCYTE_DAMAGE_PERCENT)
		var shield := int(target["shield"])
		var absorbed := mini(shield, done)
		target["shield"] = shield - absorbed
		done -= absorbed
	var before := int(target["hp"])
	var cross_extra := 0
	var attack_rank := int(_synergies["attack"]["rank"])
	var allied_hit: bool = target["side"] == "enemy" and _is_ally_source(source)
	if allied_hit and attack_rank > 0 and done > 0 and _game_tick >= int(target.get("synergy_attack_ready", 0)):
		var mark_source := int(target.get("synergy_mark_source", NO_TARGET))
		var mark_tick := int(target.get("synergy_mark_tick", -1))
		if mark_source != NO_TARGET and mark_source != source and _game_tick - mark_tick <= Data.SYNERGY_ATTACK_WINDOW:
			var amplified := _scaled(done, 100 + int(Data.SYNERGY_VALUES["attack"][attack_rank]))
			cross_extra = mini(before, amplified) - mini(before, done)
			if cross_extra > 0:
				done = amplified
				target.erase("synergy_mark_source")
				target.erase("synergy_mark_tick")
				target["synergy_attack_ready"] = _game_tick + Data.SYNERGY_ATTACK_LOCK
	target["hp"] = maxi(0, before - done)
	var loss := before - int(target["hp"])
	_event("hit", {"id": source, "target_id": target_id, "amount": loss, "pos": target["pos"]})
	if cross_extra > 0:
		_record_synergy("attack", source, target, cross_extra)
	if loss > 0 and int(target["hp"]) > 0:
		if allied_hit and attack_rank > 0 and cross_extra == 0 and _game_tick >= int(target.get("synergy_attack_ready", 0)):
			# Keep the first valid mark; same-source repeats must not refresh
			# the two-second window. The next live hit can prime after expiry.
			if not target.has("synergy_mark_tick") or _game_tick - int(target["synergy_mark_tick"]) > Data.SYNERGY_ATTACK_WINDOW:
				target["synergy_mark_source"] = source
				target["synergy_mark_tick"] = _game_tick
		elif target["side"] == "ally":
			_try_defense_synergy(target)
	if int(target["hp"]) == 0:
		target["anim"] = "death"
		target["target"] = NO_TARGET
		target["death_ticks"] = 10
		_event("death", {"id": target_id, "kind": target["kind"], "side": target["side"], "pos": target["pos"]})
		target.erase("synergy_attack_ready")
		target.erase("synergy_mark_source")
		target.erase("synergy_mark_tick")
		if allied_hit and loss > 0:
			_try_balanced_synergy(source)


func _is_ally_source(source: int) -> bool:
	# Three allies always allocate IDs 1..3 at the start of each run.
	# A projectile already in flight can still hit after its caster dies.
	return source >= 1 and source <= 3


func _record_synergy(family: String, source: int, target: Dictionary, amount: int) -> void:
	var state: Dictionary = _synergies[family]
	state["procs"] = int(state["procs"]) + 1
	state["amount"] = int(state["amount"]) + amount
	_event("synergy", {"family":family, "rank":state["rank"], "id":source,
		"target_id":target["id"], "amount":amount, "pos":target["pos"]})


func _try_defense_synergy(target: Dictionary) -> void:
	var rank := int(_synergies["defense"]["rank"])
	var old_shield := int(target["shield"])
	if rank == 0 or _game_tick < _defense_ready_tick or old_shield >= Data.SYNERGY_SHIELD_CAP:
		return
	var near: Dictionary = {}
	var limit := Data.SYNERGY_GUARD_REACH * Data.SYNERGY_GUARD_REACH
	var distance_best := INF
	var there: Vector2 = target["pos"]
	for other: Dictionary in _actors:
		if other["side"] != "ally" or other["id"] == target["id"] or int(other["hp"]) <= 0:
			continue
		var here: Vector2 = other["pos"]
		var distance := here.distance_squared_to(there)
		if distance <= limit and distance < distance_best:
			distance_best = distance
			near = other
	if near.is_empty():
		return
	var shield := mini(Data.SYNERGY_SHIELD_CAP, old_shield + int(Data.SYNERGY_VALUES["defense"][rank]))
	if shield <= old_shield:
		return
	target["shield"] = shield
	_defense_ready_tick = _game_tick + int(Data.SYNERGY_SHARED_CD["defense"][rank])
	_event("shield", {"id":near["id"], "target_id":target["id"], "amount":shield, "pos":there})
	_record_synergy("defense", int(near["id"]), target, shield - old_shield)


func _try_balanced_synergy(source: int) -> void:
	var rank := int(_synergies["balanced"]["rank"])
	if rank == 0 or _game_tick < _balanced_ready_tick:
		return
	var selected: Dictionary = {}
	var largest := 0
	for other: Dictionary in _actors:
		if other["side"] != "ally" or int(other["id"]) == source or int(other["hp"]) <= 0:
			continue
		var cooldown := int(other["cooldown"])
		if cooldown > largest:
			selected = other
			largest = cooldown
	if selected.is_empty():
		return
	var amount := mini(largest, int(Data.SYNERGY_VALUES["balanced"][rank]))
	selected["cooldown"] = largest - amount
	_balanced_ready_tick = _game_tick + int(Data.SYNERGY_SHARED_CD["balanced"][rank])
	_record_synergy("balanced", source, selected, amount)


func _complete_wave() -> void:
	var serial := _run_serial
	wave_cleared.emit(_wave)
	if serial != _run_serial:
		return
	_event("wave_cleared", {"wave": _wave})
	_shots.clear()
	_hazards.clear()
	_rally_ticks = 0
	if _wave >= _end_wave:
		_finish(true)
	elif Data.PERKS.has(_wave):
		var options: Array = Data.PERKS[_wave]
		_perk_choices.clear()
		for option: Dictionary in options:
			var choice := option.duplicate(true)
			var family := String(choice["family"])
			choice["rank"] = mini(2, int(_synergies[family]["rank"]) + 1)
			choice["description"] = String(choice["base_description"]) + "\n" + String(Data.SYNERGY_DESCRIPTIONS[family][choice["rank"]])
			_perk_choices.append(choice)
		_phase = "perk"
		_perk_ticks = PERK_TICKS
		_event("perk_offered", {"wave": _wave})
	else:
		_enter_intermission()


func _enter_intermission() -> void:
	_phase = "intermission"
	_intermission_ticks = INTERMISSION_TICKS


func _pick_preset_perk() -> void:
	for option: Dictionary in _perk_choices:
		if str(option["preset"]) == _perk_preset:
			choose_perk(str(option["id"]))
			return


func _restore_between_waves() -> void:
	for i: int in range(_actors.size() - 1, -1, -1):
		var actor: Dictionary = _actors[i]
		if str(actor["side"]) == "enemy":
			_actors.remove_at(i)
			continue
		var max_hp := int(actor["max_hp"])
		var hp := int(actor["hp"])
		actor["hp"] = _scaled(max_hp, 57) if hp == 0 else mini(max_hp, hp + _scaled(max_hp, 66))
		actor["shield"] = 0
		actor["shield_cd"] = 70
		actor["target"] = NO_TARGET
		actor["anim"] = "idle"
		actor["pos"] = actor["home"]
		actor["cooldown"] = 0
		actor["action_ticks"] = 0
	_heal_core(11)


func _heal_allies(percent: int) -> void:
	for actor: Dictionary in _actors:
		if str(actor["side"]) == "ally" and int(actor["hp"]) > 0:
			var max_hp := int(actor["max_hp"])
			actor["hp"] = mini(max_hp, int(actor["hp"]) + _scaled(max_hp, percent))


func _heal_core(percent: int) -> void:
	_core_hp = mini(_core_max, _core_hp + _scaled(_core_max, percent))


func _finish(won: bool) -> void:
	if _phase == "result":
		return
	_phase = "result"
	_result = "win" if won else "lose"
	_shots.clear()
	_hazards.clear()
	_event("run_finished", {"won": won, "wave": _wave, "tier": _tier})
	run_finished.emit(won)


func _prune_corpses() -> void:
	for i: int in range(_actors.size() - 1, -1, -1):
		var actor: Dictionary = _actors[i]
		if str(actor["side"]) == "enemy" and int(actor["hp"]) <= 0:
			actor["death_ticks"] = int(actor["death_ticks"]) - 1
			if int(actor["death_ticks"]) <= 0:
				_actors.remove_at(i)


func _get_actor(id: int) -> Dictionary:
	for actor: Dictionary in _actors:
		if int(actor["id"]) == id:
			return actor
	return {}


func _enemy_count() -> int:
	var count := 0
	for actor: Dictionary in _actors:
		if str(actor["side"]) == "enemy" and int(actor["hp"]) > 0:
			count += 1
	return count


func _allocate_id() -> int:
	var id := _next_id
	_next_id += 1
	return id


func _event(kind: String, fields: Dictionary) -> void:
	fields["type"] = kind
	fields["tick"] = _game_tick
	battle_event.emit(fields)


static func _step_toward(from: Vector2, to: Vector2, pixels: int) -> Vector2:
	var delta := to - from
	var major := maxf(absf(delta.x), absf(delta.y))
	if major <= float(pixels):
		return to
	return from + Vector2(roundi(delta.x * pixels / major), roundi(delta.y * pixels / major))


static func _face_towards(actor: Dictionary, to: Vector2) -> void:
	var from: Vector2 = actor["pos"]
	if to.x != from.x:
		actor["facing"] = 1 if to.x > from.x else -1


static func _scaled(base: int, percent: int) -> int:
	return maxi(1, floori(float(base * percent + 50) / 100.0))
