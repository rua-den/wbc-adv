extends SceneTree

const Model = preload("res://game/profile/profile.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _ok(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", note)

func _run() -> void:
	var prefix := "user://profile-proof-%d" % Time.get_ticks_usec()
	var p := Model.new()
	_ok(p.open(1000,prefix), "first boot")
	_ok(p.roster() == ["neutrophil","monocyte","lymphocyte"], "three starter classes")
	_ok(not p.is_class_unlocked("eosinophil") and not p.is_class_unlocked("basophil"), "two paid classes start locked")
	_ok(p.collect_offline(2000) == 0 and int(p.data.carry) == 0, "no idle economy until first cleared wave")
	_ok(p.begin_run(2,2000) == 0, "cannot start Tier II before unlock")
	var first := p.begin_run(1,2000)
	_ok(first == 1, "first run ID persisted")
	_ok(p.credit_wave(first,2,2000) == 0, "no skipped wave credit")
	_ok(p.credit_wave(first,1,2000) == 2, "first clear +2")
	_ok(p.credit_wave(first,1,2000) == 0, "duplicate wave safe")
	_ok(p.collect_offline(2599) == 0 and int(p.data.carry) == 599, "carry 599-second remainder")
	var re := Model.new()
	_ok(re.open(2599,prefix) and int(re.data.carry) == 599, "reload preserves fractional remainder")
	_ok(re.collect_offline(2599) == 0 and re.collect_offline(2200) == 0 and int(re.data.wall) == 2599, "same timestamp and rollback harmless")
	_ok(re.collect_offline(2600) == 1 and int(re.data.carry) == 0, "remainder crosses interval exactly")
	_ok(re.collect_offline(2650) == 0 and int(re.data.carry) == 50, "sub-interval carry")
	_ok(re.collect_offline(2650 + 14400 + 3600) == 24 and int(re.data.carry) == 50, "4h cap with carry retained")
	_ok(re.collect_offline(2650 + 14400 + 3600) == 0 and int(re.data.paid_through) == 1, "no duplicate payout or offline wave progress")
	_ok(re.buy_class("eosinophil",20650) and int(re.data.coins) == 12, "class purchase spends exactly 15")
	_ok(not re.buy_class("eosinophil",20650) and not re.buy_class("basophil",20650), "duplicate and unaffordable class purchases rejected")
	var picks: Array[String] = ["neutrophil","monocyte","eosinophil"]
	var rejected: Array[String] = ["neutrophil","monocyte","basophil"]
	_ok(not re.select_roster(rejected,20650) and re.select_roster(picks,20650), "only three distinct unlocked classes selectable")
	for wave in range(2,11):
		_ok(re.credit_wave(first,wave,20650) == (7 if wave == 10 else 2), "ordered reward for wave %d" % wave)
	_ok(re.credit_wave(first,10,20650) == 0 and int(re.data.tier) == 2 and int(re.data.coins) == 35, "only actual wave 10 earns +5 and unlocks Tier II")
	_ok(re.buy_class("basophil",20650) and int(re.data.coins) == 5, "second class purchase spends exactly 30")
	_ok(re.choose_tier(2,20650), "manual choice of unlocked tier")
	var second := re.begin_run(2,20650)
	_ok(second == first + 1 and re.credit_wave(first,1,20650) == 0, "stale run callback rejected")
	_ok(re.credit_wave(second,1,20650) == 2, "same wave new run paid once")
	_ok(re.set_preset("defense",20650) and not re.set_preset("invalid",20650), "only three supported autoplay presets can be saved")
	var walk := Model.new()
	_ok(walk.open(20650,prefix) and walk.roster() == picks and int(walk.data.chosen_tier) == 2 and int(walk.data.coins) == 7, "cold boot restores roster, tier, wallet")
	_ok(String(walk.data.perk_preset) == "defense", "cold boot restores autoplay preset")
	_ok(walk.is_class_unlocked("eosinophil") and walk.is_class_unlocked("basophil"), "cold boot restores both purchases")
	_ok(not walk.buy_rank(20650), "unaffordable rank cannot mutate wallet")
	for i in 12:
		walk.collect_offline(20650 + (i + 1) * 14400)
	var before := int(walk.data.coins)
	var cost := 0
	for i in Model.COSTS.size():
		cost += int(Model.COSTS[i])
		_ok(walk.buy_rank(200000) and int(walk.data.rank) == i + 1 and int(walk.data.coins) == before - cost, "rank %d price" % (i + 1))
	_ok(not walk.buy_rank(200000), "rank cap at five")
	_ok(not walk.touch(190000) or int(walk.data.wall) >= 200000, "clock touch cannot roll backwards")
	for i in 2:
		var file := ProjectSettings.globalize_path("%s.%d.json" % [prefix,i])
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("WBC profile: %d/%d PASS" % [checks - failures,checks])
	quit(0 if failures == 0 else 1)
