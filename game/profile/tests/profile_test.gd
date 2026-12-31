extends SceneTree

const Model = preload("res://game/profile/profile.gd")
const Data = preload("res://game/data/battle_data.gd")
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
	_ok(p.data.tier2_bonus_claimed == false and p.first_clear_bonus_available(2), "fresh profile has unclaimed Tier II preview before unlock")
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
	_ok(re.credit_wave(second,1,20650) == 3, "same wave new Tier II run uses boosted reward")
	_ok(re.set_preset("defense",20650) and not re.set_preset("invalid",20650), "only three supported autoplay presets can be saved")
	var walk := Model.new()
	_ok(walk.open(20650,prefix) and walk.roster() == picks and int(walk.data.chosen_tier) == 2 and int(walk.data.coins) == 8, "cold boot restores roster, tier, wallet")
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
	_test_tier2_and_migration(prefix + "-v02a")
	_test_stage2_and_migration(prefix + "-v02b")
	_test_mastery(prefix + "-v03a")
	print("WBC profile: %d/%d PASS" % [checks - failures,checks])
	quit(0 if failures == 0 else 1)


func _test_tier2_and_migration(prefix: String) -> void:
	# This is raw V0.1 data, NOT a newly serialized V0.2 profile with a flag.
	# It had already reached the old Tier II W10, but had no bonus provenance.
	var legacy := {
		"schema": 1, "rev": 41, "coins": 73, "rank": 3, "cleared": 40,
		"tier": 2, "chosen_tier": 1, "run": 7, "run_tier": 2,
		"paid_through": 10, "class_mask": 3, "perk_preset": "attack",
		"wall": 8000, "carry": 217,
		"roster": ["basophil", "monocyte", "eosinophil"],
	}
	var old_raw := JSON.stringify(legacy)
	_ok(_write_fixture(prefix + ".1.json", old_raw), "raw legacy journal exists before migration")
	var p := Model.new()
	_ok(p.open(8000, prefix), "legacy schema-1 slot opens")
	var expected := legacy.duplicate(true)
	expected.tier2_bonus_claimed = false
	expected.chosen_stage = "stage01"
	expected.run_stage = "stage01"
	expected.stage2_tier = 1
	expected.stage2_bonus_mask = 0
	expected.stage3_tier = 0
	expected.stage3_bonus_mask = 0
	expected.merge(_empty_mastery())
	_ok(p.data == expected, "all legacy progress, revision, wallet and settings preserved exactly")
	_ok(FileAccess.get_file_as_string(prefix + ".1.json") == old_raw, "opening old journal does not rewrite it or grant a bonus")
	_ok(p.tier_clear_reward(1) == 25 and p.tier_clear_reward(2) == 35 and p.tier_clear_reward(0) == 0 and p.tier_clear_reward(3) == 0, "payout previews return only supported tier base totals")
	_ok(not p.first_clear_bonus_available(1) and p.first_clear_bonus_available(2) and not p.first_clear_bonus_available(3), "legacy Tier II bonus preview available, other tiers never eligible")
	_ok(p.credit_wave(7, 10, 8000) == 0 and p.data == expected, "old completed Tier II receipt cannot retroactively grant a new reward")
	_ok(p.collect_offline(8000) == 0 and p.collect_offline(7000) == 0 and p.data == expected, "migration does not alter offline remainder or clock-backward policy")

	# Lose after nine waves of a new Tier II run and fall back as UI does.
	_ok(p.choose_tier(2, 8000) and p.first_clear_bonus_available(2), "manual advance does not itself consume the bonus")
	var failed := p.begin_run(2, 8000)
	_ok(failed == 8 and p.credit_wave(failed, 10, 8000) == 0, "skipped terminal wave is never credited")
	for wave in range(1, 10):
		_ok(p.credit_wave(failed, wave, 8000) == 3, "Tier II wave %d credits +3" % wave)
	_ok(int(p.data.coins) == 100 and p.first_clear_bonus_available(2), "partial Tier II grants only its 27 real-wave tokens")
	_ok(p.choose_tier(1, 8000), "fallback selects unlocked Tier I")
	var lower := p.begin_run(1, 8000)
	_ok(lower == 9 and p.credit_wave(failed, 10, 8000) == 0, "stale losing Tier II run cannot complete after fallback")
	for wave in range(1, 11):
		_ok(p.credit_wave(lower, wave, 8000) == (7 if wave == 10 else 2), "Tier I remains unchanged after Tier II unlock: wave %d" % wave)
	_ok(int(p.data.coins) == 125 and p.first_clear_bonus_available(2) and int(p.data.chosen_tier) == 1 and int(p.data.tier) == 2, "Tier I fallback grants exactly 25; no auto-advance or Tier II bonus")

	# A manually selected new Tier II run owns its reward, even if the UI
	# changes the future selected tier while this run is in progress.
	_ok(p.choose_tier(2, 8000), "manual Tier II recovery")
	var successful := p.begin_run(2, 8000)
	for wave in range(1, 10):
		_ok(p.credit_wave(successful, wave, 8000) == 3, "first eligible Tier II receipt wave %d" % wave)
	_ok(p.choose_tier(1, 8000), "future Tier I selection during an active Tier II run")
	_ok(int(p.data.coins) == 152 and int(p.data.run_tier) == 2 and int(p.data.paid_through) == 9 and p.first_clear_bonus_available(2), "reward authority remains anchored to started Tier II receipt")

	# Real filesystem failure at the next journal write: obstruct only this
	# test profile's temp target. The committed slot must remain intact.
	var before := p.data.duplicate(true)
	var blocked_temp := ProjectSettings.globalize_path("%s.%d.json.tmp" % [prefix, (int(before.rev) + 1) % 2])
	_ok(DirAccess.make_dir_absolute(blocked_temp) == OK, "prepare fixture-only journal write obstruction")
	_ok(p.credit_wave(successful, 10, 8000) == -1 and not p.io_error.is_empty(), "atomic award reports actual write failure")
	_ok(p.data == before and p.first_clear_bonus_available(2), "failed write changes neither wallet, receipt, nor bonus flag in memory")
	var after_failure := Model.new()
	_ok(after_failure.open(8000, prefix) and after_failure.data == before, "fresh read of journal after failed award retains entire previous receipt")
	_ok(DirAccess.remove_absolute(blocked_temp) == OK, "clear fixture-only journal obstruction")
	_ok(after_failure.credit_wave(successful, 10, 8000) == 18, "retry commits +8 W10 base and +10 one-time bonus together")
	_ok(int(after_failure.data.coins) == 170 and int(after_failure.data.paid_through) == 10 and bool(after_failure.data.tier2_bonus_claimed) and not after_failure.first_clear_bonus_available(2), "wallet and claimed receipt commit together")
	_ok(int(after_failure.data.chosen_tier) == 1, "actual Tier II clear leaves explicit next-run selection untouched")
	var reopened := Model.new()
	_ok(reopened.open(8000, prefix) and reopened.data == after_failure.data and not reopened.first_clear_bonus_available(2), "cold boot preserves bonus receipt and wallet")
	_ok(reopened.credit_wave(successful, 10, 8000) == 0 and int(reopened.data.coins) == 170, "duplicate after restart cannot re-award Tier II boss or bonus")

	_ok(reopened.choose_tier(2, 8000), "choose Tier II again")
	var repeated := reopened.begin_run(2, 8000)
	for wave in range(1, 11):
		_ok(reopened.credit_wave(repeated, wave, 8000) == (8 if wave == 10 else 3), "ordinary subsequent Tier II receipt wave %d" % wave)
	_ok(int(reopened.data.coins) == 205 and reopened.data.tier2_bonus_claimed, "subsequent Tier II yields only 35 regular tokens")
	_ok(reopened.credit_wave(successful, 10, 8000) == 0 and int(reopened.data.coins) == 205, "prior run's completion remains stale")

	# A malicious/corrupt type is not equivalent to a legitimate legacy field
	# absence. Ignore the invalid newer slot rather than interpreting it.
	var corrupt := reopened.data.duplicate(true)
	corrupt.rev = int(corrupt.rev) + 1
	corrupt.tier2_bonus_claimed = "false"
	_ok(_write_fixture("%s.%d.json" % [prefix, int(corrupt.rev) % 2], JSON.stringify(corrupt)), "prepare corrupt newer fixture slot")
	var recovered := Model.new()
	_ok(recovered.open(8000, prefix) and recovered.data == reopened.data, "non-boolean bonus flag rejected; latest valid journal survives")
	_cleanup_fixture(prefix)

	# Also migrate an earlier Tier I save that predates the optional preset.
	var early_prefix := prefix + "-early"
	var early := {
		"schema": 1, "rev": 4, "coins": 8, "rank": 0, "cleared": 2,
		"tier": 1, "chosen_tier": 1, "run": 1, "run_tier": 1,
		"paid_through": 2, "class_mask": 0, "wall": 8500, "carry": 11,
		"roster": ["neutrophil", "monocyte", "lymphocyte"],
	}
	_ok(_write_fixture(early_prefix + ".0.json", JSON.stringify(early)), "raw early Tier I journal exists")
	var first := Model.new()
	_ok(first.open(8500, early_prefix) and first.data.perk_preset == "balanced" and first.first_clear_bonus_available(2), "early schema-1 migration retains old optional preset default")
	_ok(first.data.coins == 8 and first.data.paid_through == 2 and first.data.carry == 11 and not first.choose_tier(2, 8500), "early migration retains wallet, receipt, carry and tier gate")
	for wave in range(3, 11):
		_ok(first.credit_wave(1, wave, 8500) == (7 if wave == 10 else 2), "resumed legacy Tier I wave %d uses unchanged reward" % wave)
	_ok(first.data.coins == 29 and first.data.tier == 2 and first.data.chosen_tier == 1 and not first.data.tier2_bonus_claimed, "legacy Tier I actual W10 unlocks Tier II without granting or consuming its bonus")
	_cleanup_fixture(early_prefix)


func _test_stage2_and_migration(prefix: String) -> void:
	var fresh_prefix := prefix + "-fresh"
	var fresh := Model.new()
	_ok(fresh.open(4000, fresh_prefix), "fresh B opens")
	_ok(fresh.max_tier("stage01") == 1 and fresh.max_tier("stage02") == 0 and fresh.max_tier("bad") == 0, "fresh Stage01 I only")
	_ok(not fresh.choose_stage("stage02",1,4000) and fresh.begin_run(1,4000,"stage02") == 0, "cannot choose or start locked Stage02")
	var run := fresh.begin_run(1,4000,"stage01")
	for wave in range(1,10):
		_ok(fresh.credit_wave(run,wave,4000) == 2, "Stage01 I unchanged wave %d" % wave)
	_ok(fresh.max_tier("stage02") == 0, "Stage02 cannot unlock before actual W10")
	_ok(fresh.credit_wave(run,10,4000) == 7 and int(fresh.data.coins) == 25, "Stage01 I W10 total exactly 25")
	_ok(fresh.max_tier("stage01") == 2 and fresh.max_tier("stage02") == 1 and fresh.data.chosen_stage == "stage01" and int(fresh.data.chosen_tier) == 1, "actual 01I clear opens both 01II and 02I without auto selection")
	_cleanup_fixture(fresh_prefix)

	# Raw A save shipped on the old origin, already claimed its 01II bonus.
	var legacy := {
		"schema":1, "rev":31, "coins":71, "rank":3, "cleared":40,
		"tier":2, "chosen_tier":2, "run":9, "run_tier":2, "paid_through":10,
		"class_mask":3, "perk_preset":"defense", "wall":9000, "carry":57,
		"roster":["basophil","monocyte","eosinophil"], "tier2_bonus_claimed":true,
	}
	var raw := JSON.stringify(legacy)
	_ok(_write_fixture(prefix + ".1.json",raw), "raw A journal fixture")
	var p := Model.new()
	_ok(p.open(9000,prefix), "raw A migrates")
	var expected := legacy.duplicate(true)
	expected.chosen_stage = "stage01"
	expected.run_stage = "stage01"
	expected.stage2_tier = 1
	expected.stage2_bonus_mask = 0
	expected.stage3_tier = 0
	expected.stage3_bonus_mask = 0
	expected.merge(_empty_mastery())
	_ok(p.data == expected and FileAccess.get_file_as_string(prefix + ".1.json") == raw, "A migration preserves every old field, slot, wallet, and old 01II claimed bonus")
	_ok(p.tier_clear_reward(1) == 25 and p.tier_clear_reward(2) == 35 and p.tier_clear_reward(1,"stage02") == 35 and p.tier_clear_reward(2,"stage02") == 45, "all four regular reward previews")
	_ok(p.first_clear_bonus_available(1,"stage02") and p.first_clear_bonus_available(2,"stage02") and not p.first_clear_bonus_available(2) and not p.first_clear_bonus_available(1,"bad"), "stage2 bonuses separate from old receipt and invalid stage")
	_ok(p.credit_wave(9,10,9000) == 0 and p.data == expected, "legacy completed receipt cannot grant new bonus")
	_ok(not p.choose_stage("stage02",2,9000) and not p.choose_stage("bad",1,9000), "stage-scoped gates reject invalid or locked tier")

	_ok(p.choose_stage("stage02",1,9000), "choose Stage02 I explicitly")
	var first := p.begin_run(1,9000,"stage02")
	_ok(first == 10 and p.data.run_stage == "stage02", "new stage uses globally monotonic receipt")
	for wave in range(1,10):
		_ok(p.credit_wave(first,wave,9000) == 3, "Stage02 I wave %d pays only 3" % wave)
	_ok(p.max_tier("stage02") == 1 and p.first_clear_bonus_available(1,"stage02"), "W9 does not consume bonus or open II")
	_ok(p.choose_stage("stage01",2,9000), "manual other-stage future selection")
	var before := p.data.duplicate(true)
	var blocked := ProjectSettings.globalize_path("%s.%d.json.tmp" % [prefix,(int(before.rev)+1)%2])
	_ok(DirAccess.make_dir_absolute(blocked) == OK, "obstruct Stage02 W10 journal temp")
	_ok(p.credit_wave(first,10,9000) == -1 and p.data == before, "failed stage2 bonus commit changes neither receipt, wallet, unlock nor future selection")
	var re := Model.new()
	_ok(re.open(9000,prefix) and re.data == before, "cold recovery retains old committed stage scoped receipt")
	_ok(DirAccess.remove_absolute(blocked) == OK, "clear obstruction")
	_ok(re.credit_wave(first,10,9000) == 18 and int(re.data.coins) == 116, "Stage02 I first actual W10 total 45")
	_ok(re.max_tier("stage02") == 2 and int(re.data.stage2_bonus_mask) == 1 and re.data.chosen_stage == "stage01" and int(re.data.chosen_tier) == 2, "W10 commits bonus and unlock while preserving explicit other-stage choice")
	var again := Model.new()
	_ok(again.open(9000,prefix) and again.data == re.data and again.credit_wave(first,10,9000) == 0, "cold replay cannot duplicate Stage02 I W10")
	var base_run := again.begin_run(1,9000,"stage02")
	for wave in range(1,11):
		_ok(again.credit_wave(base_run,wave,9000) == (8 if wave == 10 else 3), "subsequent Stage02 I wave %d" % wave)
	_ok(int(again.data.coins) == 151 and int(again.data.stage2_bonus_mask) == 1, "repeat Stage02 I gives 35 only")

	_ok(again.choose_stage("stage02",2,9000), "choose unlocked Stage02 II")
	var fail_run := again.begin_run(2,9000,"stage02")
	_ok(again.credit_wave(fail_run,1,9000) == 4, "partial II rewards actual clear only")
	_ok(again.backoff_defeat(fail_run,9000) and again.data.chosen_stage == "stage02" and int(again.data.chosen_tier) == 1, "loss backoff stays in failed Stage02")
	_ok(again.first_clear_bonus_available(2,"stage02"), "loss cannot consume completion bonus")
	var retry := again.begin_run(1,9000,"stage02")
	_ok(retry > fail_run and again.credit_wave(fail_run,2,9000) == 0 and not again.backoff_defeat(fail_run,9000), "stale stage receipt or defeat rejected")
	_ok(again.choose_stage("stage02",2,9000), "explicit retry II")
	var other_loss := again.begin_run(2,9000,"stage02")
	_ok(again.choose_stage("stage01",2,9000) and again.backoff_defeat(other_loss,9000) and again.data.chosen_stage == "stage01" and int(again.data.chosen_tier) == 2, "defeat cannot replace manual next selection in another stage")
	_ok(again.choose_stage("stage02",2,9000), "choose Stage02 II for completion")
	var success := again.begin_run(2,9000,"stage02")
	for wave in range(1,10):
		_ok(again.credit_wave(success,wave,9000) == 4, "Stage02 II first wave %d" % wave)
	_ok(again.credit_wave(success,10,9000) == 19 and int(again.data.coins) == 210, "Stage02 II first actual run pays 55 plus earlier partial wave credit")
	_ok(int(again.data.stage2_bonus_mask) == 3 and not again.first_clear_bonus_available(1,"stage02") and not again.first_clear_bonus_available(2,"stage02"), "separate Stage02 tier bonus flags")
	var last := again.begin_run(2,9000,"stage02")
	for wave in range(1,11):
		_ok(again.credit_wave(last,wave,9000) == (9 if wave == 10 else 4), "subsequent Stage02 II wave %d" % wave)
	_ok(int(again.data.coins) == 255 and bool(again.data.tier2_bonus_claimed), "repeat Stage02 II yields 45, preserves old 01II flag")
	var final := Model.new()
	_ok(final.open(9000,prefix) and final.data == again.data and final.credit_wave(last,10,9000) == 0, "cold reload preserves full state and no duplicate")
	_ok(final.collect_offline(9543) == 1 and int(final.data.coins) == 256 and final.data.run_stage == "stage02" and int(final.data.paid_through) == 10, "one shared offline wallet and stage unchanged")

	var invalid := final.data.duplicate(true)
	invalid.rev = int(invalid.rev) + 1
	invalid.erase("stage2_bonus_mask")
	_ok(_write_fixture("%s.%d.json" % [prefix,int(invalid.rev)%2],JSON.stringify(invalid)), "fixture partial stage migration")
	var recovered := Model.new()
	_ok(recovered.open(9543,prefix) and recovered.data == final.data, "partial stage record rejected, valid alternate slot retained")
	_ok(recovered.choose_stage("stage01",2,9543), "queue arbitration start 01II")
	var old_stage := recovered.begin_run(2,9543,"stage01")
	_ok(recovered.choose_stage("stage02",1,9543), "queue 02I while active 01II")
	for wave in range(1,11):
		_ok(recovered.credit_wave(old_stage,wave,9543) == (8 if wave == 10 else 3), "active 01II receipt ignores queued 02I: wave%d" % wave)
	_ok(int(recovered.data.coins) == 291 and recovered.data.chosen_stage == "stage02" and int(recovered.data.chosen_tier) == 1, "01II win pays its own 35 before explicit 02I")
	var queued := recovered.begin_run(1,9543,"stage02")
	_ok(queued > old_stage and recovered.data.run_stage == "stage02", "next run honors 02I")
	_ok(recovered.choose_stage("stage01",2,9543), "choose 01II for defeat arbitration")
	var lost_01 := recovered.begin_run(2,9543,"stage01")
	_ok(recovered.choose_stage("stage02",1,9543) and recovered.backoff_defeat(lost_01,9543) and recovered.data.chosen_stage == "stage02" and int(recovered.data.chosen_tier) == 1, "01II defeat does not override queued 02I")
	_ok(recovered.choose_stage("stage02",2,9543), "choose 02II for reverse defeat")
	var lost_02 := recovered.begin_run(2,9543,"stage02")
	_ok(recovered.choose_stage("stage01",1,9543) and recovered.backoff_defeat(lost_02,9543) and recovered.data.chosen_stage == "stage01" and int(recovered.data.chosen_tier) == 1, "02II defeat does not override queued 01I")
	_cleanup_fixture(prefix)

func _empty_mastery() -> Dictionary:
	return {"mastery_xp":[0,0,0,0,0], "mastery_mask":0, "focus_next":"", "run_roster":[], "run_focus":""}

func _test_mastery(prefix: String) -> void:
	var legacy := {
		"schema":1, "rev":1, "coins":15, "rank":0, "cleared":40,
		"tier":2, "chosen_tier":2, "run":9, "run_tier":2, "paid_through":3, "class_mask":0,
		"perk_preset":"defense", "wall":9000, "carry":57,
		"roster":["neutrophil","monocyte","lymphocyte"], "tier2_bonus_claimed":true,
		"chosen_stage":"stage01", "run_stage":"stage01", "stage2_tier":1, "stage2_bonus_mask":0,
	}
	var old_raw := JSON.stringify(legacy)
	_ok(_write_fixture(prefix + ".1.json", old_raw), "raw V0.2B journal fixture")
	var p := Model.new()
	var expected := legacy.duplicate(true)
	expected.merge({"stage3_tier":0,"stage3_bonus_mask":0})
	expected.merge(_empty_mastery())
	_ok(p.open(9000,prefix) and p.data == expected and FileAccess.get_file_as_string(prefix + ".1.json") == old_raw, "V0.2B open preserves all old fields and bytes with no retro XP")
	_ok(p.active_roster().is_empty() and p.active_focus().is_empty() and p.next_focus().is_empty(), "legacy active roster sentinel does not infer old team")
	_ok(p.credit_wave(9,3,9000) == 0 and p.credit_wave(9,4,9000) == 3 and p.data.mastery_xp == [0,0,0,0,0], "legacy run can still pay native next-wave tokens without guessing XP")
	_ok(p.collect_offline(9543) == 1 and p.data.mastery_xp == [0,0,0,0,0], "offline tokens/clock complete with no XP")
	_ok(not p.buy_mastery("bad",9543) and not p.buy_mastery("basophil",9543) and not p.buy_mastery("neutrophil",9543) and not p.select_focus("neutrophil",9543), "invalid, locked, XP-gated and unlearned actions rejected")

	var first := p.begin_run(1,9543)
	_ok(first == 10 and p.active_roster() == p.roster() and p.active_focus().is_empty(), "new run freezes roster and empty focus")
	var before := p.data.duplicate(true)
	var obstruct := _obstruct_next_slot(prefix, p)
	_ok(not obstruct.is_empty(), "prepare real write fault for XP receipt")
	_ok(p.credit_wave(first,1,9543) == -1 and p.data == before, "journal failure changes neither wallet, receipt, XP nor run roster")
	var re := Model.new()
	_ok(re.open(9543,prefix) and re.data == before and DirAccess.remove_absolute(obstruct) == OK, "cold recovery and obstruction removal")
	_ok(re.credit_wave(first,1,9543) == 2 and re.data.mastery_xp == [1,1,1,0,0], "next write commits exactly one XP to active roster alongside tokens")
	_ok(re.credit_wave(first,1,9543) == 0 and re.credit_wave(first,3,9543) == 0 and re.data.mastery_xp == [1,1,1,0,0], "duplicate and skipped awards grant no extra XP")
	var bench: Array[String] = ["eosinophil","monocyte","lymphocyte"]
	_ok(re.buy_class("eosinophil",9543) and re.select_roster(bench,9543), "queue a bench replacement midrun")
	_ok(re.active_roster() == ["neutrophil","monocyte","lymphocyte"] and re.roster() == bench, "actual and next roster independent")
	for wave in range(2,11):
		re.credit_wave(first,wave,9543)
	_ok(re.data.mastery_xp == [10,10,10,0,0], "all 10 wins including boss are one XP per frozen starter; bench gets none")
	var second := re.begin_run(1,9543,"stage02")
	_ok(re.active_roster() == bench and re.credit_wave(first,10,9543) == 0 and re.data.mastery_xp == [10,10,10,0,0], "next run takes queued team; stale callback harmless")
	for wave in range(1,11):
		re.credit_wave(second,wave,9543)
	_ok(re.data.mastery_xp == [10,20,20,10,0] and int(re.data.stage2_bonus_mask) == 1, "stage first-clear bonuses do not multiply XP")
	var wallet := int(re.data.coins)
	before = re.data.duplicate(true)
	obstruct = _obstruct_next_slot(prefix, re)
	_ok(not obstruct.is_empty(), "prepare real write fault for learn")
	_ok(not re.buy_mastery("monocyte",9543) and re.data == before and not re.has_mastery("monocyte"), "failed buy leaves wallet, mastery and focus untouched")
	_ok(DirAccess.remove_absolute(obstruct) == OK, "clear buy obstruction")
	_ok(re.buy_mastery("monocyte",9543) and re.has_mastery("monocyte") and int(re.data.coins) == wallet - Data.MASTERY_COST and re.next_focus().is_empty(), "explicit learn spends exactly 30 and never auto-picks")
	_ok(not re.buy_mastery("monocyte",9543) and int(re.data.coins) == wallet - Data.MASTERY_COST, "duplicate learn cannot spend")
	_ok(re.select_focus("monocyte",9543) and re.next_focus() == "monocyte" and re.active_focus().is_empty(), "focus queues only for next run")
	var third := re.begin_run(1,9543)
	_ok(re.active_focus() == "monocyte" and re.active_roster() == bench, "begin-run commits queued focus and roster")
	var replacement: Array[String] = ["eosinophil","neutrophil","lymphocyte"]
	_ok(re.select_roster(replacement,9543) and re.next_focus().is_empty() and re.active_focus() == "monocyte", "saving roster removing focus clears only pending focus")
	_ok(not re.select_focus("monocyte",9543) and re.buy_mastery("lymphocyte",9543), "learned bench cannot equip, eligible active class can learn")
	var spent := int(re.data.coins)
	_ok(re.select_focus("lymphocyte",9543) and re.select_focus("",9543) and re.select_focus("lymphocyte",9543) and int(re.data.coins) == spent and re.active_focus() == "monocyte", "choose and clear free; old active focus unchanged")
	var cold := Model.new()
	_ok(cold.open(9543,prefix) and cold.data == re.data and cold.next_focus() == "lymphocyte" and cold.active_focus() == "monocyte", "active and queued focus survive cold reopen")
	for wave in range(1,11):
		cold.credit_wave(third,wave,9543)
	_ok(cold.data.mastery_xp == [10,20,20,20,0], "XP caps at 20 and uses originally started roster across queued changes")
	_ok(cold.buy_rank(9543) and int(cold.data.coins) < Data.MASTERY_COST and not cold.buy_mastery("eosinophil",9543), "eligible XP alone cannot learn after prior rank spend leaves fewer than 30 tokens")
	var last := cold.begin_run(1,9543)
	_ok(last > third and cold.active_focus() == "lymphocyte" and cold.active_roster() == replacement, "next run takes replacement and queued focus")

	var malformations := [
		["mastery_xp", [10,20,21,20,0]], ["mastery_xp", [10,20,20,20]],
		["mastery_xp", [10,20,20,20,1]], ["mastery_xp", [10,20.5,20,20,0]],
		["mastery_mask", 32], ["mastery_mask", 7], ["mastery_mask", "6"],
		["run_roster", ["eosinophil","eosinophil","lymphocyte"]], ["run_roster", ["eosinophil","basophil","lymphocyte"]],
		["run_roster", []], ["focus_next", "monocyte"], ["run_focus", false],
	]
	for sample in malformations:
		var malformed := cold.data.duplicate(true)
		malformed[sample[0]] = sample[1]
		_assert_invalid_mastery_slot(prefix,cold,malformed,str(sample))
	var partial := cold.data.duplicate(true)
	partial.erase("run_focus")
	_assert_invalid_mastery_slot(prefix,cold,partial,"partial record")
	_cleanup_fixture(prefix)

func _obstruct_next_slot(prefix: String, p: RefCounted) -> String:
	var path := ProjectSettings.globalize_path("%s.%d.json.tmp" % [prefix,(int(p.data.rev)+1)%2])
	return path if DirAccess.make_dir_absolute(path) == OK else ""

func _assert_invalid_mastery_slot(prefix: String, good: RefCounted, bad: Dictionary, note: String) -> void:
	bad.rev = int(good.data.rev) + 1
	var wrote := _write_fixture("%s.%d.json" % [prefix,int(bad.rev)%2], JSON.stringify(bad))
	var read := Model.new()
	_ok(wrote and read.open(9543,prefix) and read.data == good.data, "reject malformed newest mastery slot: " + note)

func _write_fixture(path: String, contents: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(contents)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok


func _cleanup_fixture(prefix: String) -> void:
	for i in 2:
		var path := ProjectSettings.globalize_path("%s.%d.json" % [prefix, i])
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
