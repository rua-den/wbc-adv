extends RefCounted
## A single writer owns this journal. Every award and its receipt commit together.
const BattleData = preload("res://game/data/battle_data.gd")
const VERSION := 1
const COSTS := [20, 30, 45, 65, 90]
const CLASS_COSTS := [0, 0, 0, 15, 30]
const CLASSES := ["neutrophil", "monocyte", "lymphocyte", "eosinophil", "basophil"]
const TIER1_WAVE_REWARD := 2
const TIER2_WAVE_REWARD := 3
const BOSS_REWARD := 5
const TIER2_FIRST_CLEAR_BONUS := 10
const STAGES := ["stage01", "stage02", "stage03"]
const STAGE2_TIER1_WAVE_REWARD := 3
const STAGE2_TIER2_WAVE_REWARD := 4
const OFFLINE_INTERVAL := 600
const OFFLINE_CAP := 14400
const PRESETS := ["balanced", "attack", "defense"]
const DEFAULT_PATH := "user://wbc-profile-v1"
const MASTERY_FIELDS := ["mastery_xp", "mastery_mask", "focus_next", "run_roster", "run_focus"]
var data: Dictionary = {}
var io_error := ""
var path := DEFAULT_PATH
var web: JavaScriptObject

func open(now: int, custom_path: String = DEFAULT_PATH) -> bool:
	path = custom_path
	io_error = ""
	if OS.has_feature("web"):
		web = JavaScriptBridge.get_interface("WBCSession")
		if web == null or not bool(web.owns_session()):
			io_error = "Tab này không giữ phiên lưu."
			return false
		var raw := String(web.read_profile())
		if raw != "":
			data = _parse(raw)
			if data.is_empty():
				io_error = "Không đọc được dữ liệu đã lưu."
				return false
	else:
		var found := false
		for i in 2:
			var slot := _slot(i)
			if not FileAccess.file_exists(slot):
				continue
			found = true
			var candidate := _parse(FileAccess.get_file_as_string(slot))
			if not candidate.is_empty() and (data.is_empty() or int(candidate.rev) > int(data.rev)):
				data = candidate
		if found and data.is_empty():
			io_error = "Không đọc được dữ liệu đã lưu."
			return false
	if not data.is_empty():
		return true
	var fresh := {
		"schema": VERSION, "rev": 0, "coins": 0, "rank": 0, "cleared": 0,
		"tier": 1, "chosen_tier": 1, "run": 0, "run_tier": 1, "paid_through": 0,
		"class_mask": 0, "perk_preset": "balanced", "wall": maxi(0, now), "carry": 0, "roster": CLASSES.slice(0, 3),
		"tier2_bonus_claimed": false,
		"chosen_stage": "stage01", "run_stage": "stage01", "stage2_tier": 0, "stage2_bonus_mask": 0, "stage3_tier": 0, "stage3_bonus_mask": 0,
	}
	_set_mastery_defaults(fresh)
	return _commit(fresh)

func max_tier(stage_id: String) -> int:
	match stage_id:
		"stage01": return int(data.tier)
		"stage02": return int(data.stage2_tier)
		"stage03": return int(data.stage3_tier)
		_: return 0

func begin_run(tier: int, now: int, stage_id: String = "stage01") -> int:
	if tier < 1 or tier > max_tier(stage_id):
		return 0
	var next := data.duplicate(true)
	next.run = int(next.run) + 1
	next.run_stage = stage_id
	next.run_tier = tier
	next.paid_through = 0
	next.run_roster = roster()
	next.run_focus = next_focus()
	_stamp(next, now)
	return int(next.run) if _commit(next) else 0

func wave_reward(tier: int, stage_id: String = "stage01") -> int:
	if tier not in [1,2]:
		return 0
	match stage_id:
		"stage01": return TIER1_WAVE_REWARD if tier == 1 else TIER2_WAVE_REWARD
		"stage02": return STAGE2_TIER1_WAVE_REWARD if tier == 1 else STAGE2_TIER2_WAVE_REWARD
		"stage03": return 4 if tier == 1 else 5
		_: return 0

## Regular payout, excluding one-time completion bonuses.
func tier_clear_reward(tier: int, stage_id: String = "stage01") -> int:
	var base := wave_reward(tier, stage_id)
	return 0 if base == 0 else base * 10 + BOSS_REWARD

## Preview, not an authorization to start a locked stage or difficulty.
func first_clear_bonus_available(tier: int, stage_id: String = "stage01") -> bool:
	if tier not in [1,2]:
		return false
	match stage_id:
		"stage01": return tier == 2 and not bool(data.tier2_bonus_claimed)
		"stage02": return (int(data.stage2_bonus_mask) & (1 << (tier - 1))) == 0
		"stage03": return (int(data.stage3_bonus_mask) & (1 << (tier - 1))) == 0
		_: return false

func credit_wave(run: int, wave: int, now: int) -> int:
	if run <= 0 or run != int(data.run) or wave != int(data.paid_through) + 1 or wave > 10:
		return 0
	var next := data.duplicate(true)
	# Commit reward, unlock, stage-scoped bonus and receipt together. Read
	# only the started run identity, not the player's selected future stage.
	var tier := int(next.run_tier)
	var stage_id := String(next.run_stage)
	var reward := wave_reward(tier, stage_id)
	if wave == 10:
		reward += BOSS_REWARD
		if first_clear_bonus_available(tier, stage_id):
			reward += TIER2_FIRST_CLEAR_BONUS
			if stage_id == "stage01":
				next.tier2_bonus_claimed = true
			elif stage_id == "stage02":
				next.stage2_bonus_mask = int(next.stage2_bonus_mask) | (1 << (tier - 1))
			else:
				next.stage3_bonus_mask = int(next.stage3_bonus_mask) | (1 << (tier - 1))
		if stage_id == "stage01" and tier == 1:
			next.tier = 2
			next.stage2_tier = maxi(1, int(next.stage2_tier))
		elif stage_id == "stage02" and tier == 1:
			next.stage2_tier = 2
			next.stage3_tier = maxi(1, int(next.stage3_tier))
		elif stage_id == "stage03" and tier == 1:
			next.stage3_tier = 2
	next.paid_through = wave
	next.coins = int(next.coins) + reward
	next.cleared = int(next.cleared) + 1
	# The same journal commit pays the wallet and freezes the mastery receipt.
	# A migrated in-flight run has no provable roster and therefore no XP.
	for id in next.run_roster:
		var index := CLASSES.find(id)
		next.mastery_xp[index] = mini(BattleData.MASTERY_XP_REQUIRED, int(next.mastery_xp[index]) + 1)
	_stamp(next, now)
	return reward if _commit(next) else -1

func collect_offline(now: int) -> int:
	if now <= int(data.wall):
		return 0
	var next := data.duplicate(true)
	var earned := 0
	if int(next.cleared) > 0:
		var total := mini(OFFLINE_CAP, now - int(next.wall)) + int(next.carry)
		earned = floori(float(total) / float(OFFLINE_INTERVAL))
		next.carry = total % OFFLINE_INTERVAL
		next.coins = int(next.coins) + earned
	_stamp(next, now)
	return earned if _commit(next) else -1

func touch(now: int) -> bool:
	if now <= int(data.wall):
		return true
	var next := data.duplicate(true)
	_stamp(next, now)
	return _commit(next)

func is_class_unlocked(id: String) -> bool:
	var index := CLASSES.find(id)
	return index >= 0 and _unlocked_index(index, int(data.class_mask))

func buy_class(id: String, now: int) -> bool:
	var index := CLASSES.find(id)
	if index < 3 or is_class_unlocked(id) or int(data.coins) < int(CLASS_COSTS[index]):
		return false
	var next := data.duplicate(true)
	next.coins = int(next.coins) - int(CLASS_COSTS[index])
	next.class_mask = int(next.class_mask) | (1 << (index - 3))
	_stamp(next, now)
	return _commit(next)

func roster() -> Array[String]:
	var selected: Array[String] = []
	selected.assign(data.roster)
	return selected

func select_roster(new_roster: Array[String], now: int) -> bool:
	if not _valid_roster(new_roster, int(data.class_mask)):
		return false
	var next := data.duplicate(true)
	next.roster = new_roster.duplicate()
	if String(next.focus_next) not in new_roster:
		next.focus_next = ""
	_stamp(next, now)
	return _commit(next)

func mastery_xp(id: String) -> int:
	var index := CLASSES.find(id)
	return 0 if index < 0 else int(data.mastery_xp[index])

func has_mastery(id: String) -> bool:
	var index := CLASSES.find(id)
	return index >= 0 and (int(data.mastery_mask) & (1 << index)) != 0

func buy_mastery(id: String, now: int) -> bool:
	if not is_class_unlocked(id) or has_mastery(id) or mastery_xp(id) < BattleData.MASTERY_XP_REQUIRED or int(data.coins) < BattleData.MASTERY_COST:
		return false
	var next := data.duplicate(true)
	next.coins = int(next.coins) - BattleData.MASTERY_COST
	next.mastery_mask = int(next.mastery_mask) | (1 << CLASSES.find(id))
	_stamp(next, now)
	return _commit(next)

func select_focus(id: String, now: int) -> bool:
	if not id.is_empty() and (not has_mastery(id) or id not in data.roster):
		return false
	if id == next_focus():
		return true
	var next := data.duplicate(true)
	next.focus_next = id
	_stamp(next, now)
	return _commit(next)

func next_focus() -> String:
	return String(data.focus_next)

func active_roster() -> Array[String]:
	var active: Array[String] = []
	active.assign(data.run_roster)
	return active

func active_focus() -> String:
	return String(data.run_focus)

func set_preset(preset: String, now: int) -> bool:
	if preset not in PRESETS:
		return false
	if preset == String(data.perk_preset):
		return true
	var next := data.duplicate(true)
	next.perk_preset = preset
	_stamp(next, now)
	return _commit(next)

# Historical API keeps choosing Stage01. New stage-aware callers use choose_stage.
func choose_tier(tier: int, now: int) -> bool:
	return choose_stage("stage01", tier, now)

func choose_stage(stage_id: String, tier: int, now: int) -> bool:
	if tier < 1 or tier > max_tier(stage_id):
		return false
	if stage_id == String(data.chosen_stage) and tier == int(data.chosen_tier):
		return true
	var next := data.duplicate(true)
	next.chosen_stage = stage_id
	next.chosen_tier = tier
	_stamp(next, now)
	return _commit(next)

## Resolve only the active run. A manual next selection must never be overridden.
func backoff_defeat(run: int, now: int) -> bool:
	if run != int(data.run) or run <= 0:
		return false
	if int(data.run_tier) != 2 or String(data.run_stage) != String(data.chosen_stage) or int(data.chosen_tier) != 2:
		return true
	return choose_stage(String(data.run_stage), 1, now)

func buy_rank(now: int) -> bool:
	var rank := int(data.rank)
	if rank >= COSTS.size() or int(data.coins) < COSTS[rank]:
		return false
	var next := data.duplicate(true)
	next.coins = int(next.coins) - int(COSTS[rank])
	next.rank = rank + 1
	_stamp(next, now)
	return _commit(next)

func _slot(index: int) -> String:
	return "%s.%d.json" % [path, index]

func _stamp(next: Dictionary, now: int) -> void:
	next.wall = maxi(int(next.wall), now)

func _commit(next: Dictionary) -> bool:
	next.rev = int(next.rev) + 1
	if OS.has_feature("web"):
		if web == null or not bool(web.owns_session()) or not bool(web.write_profile(JSON.stringify(next))):
			io_error = "Trình duyệt không lưu được dữ liệu."
			return false
	else:
		var target := ProjectSettings.globalize_path(_slot(int(next.rev) % 2))
		var temporary := target + ".tmp"
		var file := FileAccess.open(temporary, FileAccess.WRITE)
		if file == null:
			io_error = "Không mở được tệp lưu."
			return false
		file.store_string(JSON.stringify(next))
		file.flush()
		var wrote := file.get_error() == OK
		file.close()
		# Never remove the currently committed slot. The alternate slot is expendable.
		if not wrote or (FileAccess.file_exists(target) and DirAccess.remove_absolute(target) != OK) or DirAccess.rename_absolute(temporary, target) != OK:
			io_error = "Không ghi được tệp lưu."
			return false
	data = next
	io_error = ""
	return true

func _parse(raw: String) -> Dictionary:
	var decoded: Variant = JSON.parse_string(raw)
	if not decoded is Dictionary:
		return {}
	var state := decoded as Dictionary
	state.perk_preset = state.get("perk_preset", "balanced")
	if state.perk_preset not in PRESETS:
		return {}
	# Legacy schema-1 records have no receipt for the new bonus. Preserve all
	# progress; initialize only the new flag, without inferring a retroactive win.
	var bonus_claimed: Variant = state.get("tier2_bonus_claimed", false)
	if not bonus_claimed is bool:
		return {}
	state.tier2_bonus_claimed = bonus_claimed
	for key in ["schema", "rev", "coins", "rank", "cleared", "tier", "chosen_tier", "run", "run_tier", "paid_through", "class_mask", "wall", "carry"]:
		var v: Variant = state.get(key)
		if not (v is int or v is float) or not is_finite(float(v)) or float(v) < 0 or float(v) >= 9007199254740992.0 or floorf(float(v)) != float(v):
			return {}
		state[key] = int(v)
	if state.schema != VERSION or state.rev < 1 or state.rank > 5 or state.tier < 1 or state.tier > 2 or state.chosen_tier < 1 or state.chosen_tier > 2 or state.run_tier < 1 or state.run_tier > 2 or state.paid_through > 10 or state.paid_through > state.cleared or state.class_mask > 3 or state.carry >= OFFLINE_INTERVAL:
		return {}
	# Legacy A/V1 records contain none of the four stage fields.
	# Reject partial fields instead of resetting an already earned receipt.
	var stage_fields := ["chosen_stage", "run_stage", "stage2_tier", "stage2_bonus_mask"]
	var stage_field_count := 0
	for key in stage_fields:
		if state.has(key):
			stage_field_count += 1
	if stage_field_count == 0:
		state.chosen_stage = "stage01"
		state.run_stage = "stage01"
		state.stage2_tier = 1 if state.tier == 2 else 0
		state.stage2_bonus_mask = 0
	elif stage_field_count != stage_fields.size():
		return {}
	for key in ["chosen_stage", "run_stage"]:
		if not state[key] is String or state[key] not in STAGES:
			return {}
	for key in ["stage2_tier", "stage2_bonus_mask"]:
		var value: Variant = state[key]
		if not (value is int or value is float) or not is_finite(float(value)) or float(value) < 0 or float(value) > 3 or floorf(float(value)) != float(value):
			return {}
		state[key] = int(value)
	if state.stage2_tier > 2 or (state.tier == 1 and state.stage2_tier != 0) or (state.tier == 2 and state.stage2_tier == 0):
		return {}
	# The first Stage02-I clear both opens II and claims bit0; bit1 cannot
	# exist without bit0. These combinations are produced only by one journal commit.
	if (state.stage2_tier < 2 and state.stage2_bonus_mask != 0) or (state.stage2_tier == 2 and state.stage2_bonus_mask not in [1,3]):
		return {}
	# Migrate only after verifying the previous Stage02 receipt. A V0.3B
	# Stage02-I victory is sufficient to open Stage03; no retroactive payout.
	if not state.has("stage3_tier") and not state.has("stage3_bonus_mask"):
		state.stage3_tier = 1 if state.stage2_tier == 2 else 0
		state.stage3_bonus_mask = 0
	elif not state.has("stage3_tier") or not state.has("stage3_bonus_mask"):
		return {}
	if not _bounded_int(state.stage3_tier, 2) or not _bounded_int(state.stage3_bonus_mask, 3):
		return {}
	state.stage3_tier = int(state.stage3_tier)
	state.stage3_bonus_mask = int(state.stage3_bonus_mask)
	if (state.stage2_tier < 2 and state.stage3_tier != 0) or (state.stage2_tier == 2 and state.stage3_tier == 0):
		return {}
	if (state.stage3_tier < 2 and state.stage3_bonus_mask != 0) or (state.stage3_tier == 2 and state.stage3_bonus_mask not in [1,3]):
		return {}
	var maxima := {"stage01": int(state.tier), "stage02": int(state.stage2_tier), "stage03": int(state.stage3_tier)}
	var chosen_max: int = maxima[state.chosen_stage]
	var run_max: int = maxima[state.run_stage]
	if int(state.chosen_tier) > chosen_max or int(state.run_tier) > run_max:
		return {}
	if not _valid_roster(state.get("roster"), int(state.class_mask)):
		return {}
	var mastery_field_count := 0
	for key in MASTERY_FIELDS:
		if state.has(key):
			mastery_field_count += 1
	if mastery_field_count == 0:
		_set_mastery_defaults(state)
	elif mastery_field_count != MASTERY_FIELDS.size() or not _valid_mastery(state):
		return {}
	return state

func _set_mastery_defaults(state: Dictionary) -> void:
	state.mastery_xp = [0, 0, 0, 0, 0]
	state.mastery_mask = 0
	state.focus_next = ""
	state.run_roster = []
	state.run_focus = ""

func _valid_roster(picks: Variant, class_mask: int) -> bool:
	if not picks is Array or picks.size() != 3:
		return false
	var unique := {}
	for id in picks:
		if not id is String:
			return false
		var index := CLASSES.find(id)
		if index < 0 or not _unlocked_index(index, class_mask) or unique.has(id):
			return false
		unique[id] = true
	return true

func _unlocked_index(index: int, class_mask: int) -> bool:
	return index < 3 or (class_mask & (1 << (index - 3))) != 0

func _bounded_int(value: Variant, cap: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 0 and float(value) <= cap and floorf(float(value)) == float(value)

func _valid_mastery(state: Dictionary) -> bool:
	var xp: Variant = state.mastery_xp
	var mask: Variant = state.mastery_mask
	if not xp is Array or xp.size() != CLASSES.size() or not _bounded_int(mask, (1 << CLASSES.size()) - 1):
		return false
	state.mastery_mask = int(mask)
	for index in CLASSES.size():
		if not _bounded_int(xp[index], BattleData.MASTERY_XP_REQUIRED):
			return false
		xp[index] = int(xp[index])
		if not _unlocked_index(index, int(state.class_mask)) and xp[index] != 0:
			return false
		if (int(mask) & (1 << index)) != 0 and xp[index] != BattleData.MASTERY_XP_REQUIRED:
			return false
	var active: Variant = state.run_roster
	if not active is Array or (not active.is_empty() and (int(state.run) == 0 or not _valid_roster(active, int(state.class_mask)))):
		return false
	return _valid_focus(state.focus_next, state.roster, int(mask)) and _valid_focus(state.run_focus, active, int(mask))

func _valid_focus(id: Variant, picks: Array, mask: int) -> bool:
	if not id is String:
		return false
	if id.is_empty():
		return true
	var index := CLASSES.find(id)
	return index >= 0 and id in picks and (mask & (1 << index)) != 0
