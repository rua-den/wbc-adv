extends SceneTree
## Native actual-scene route integration. Run each case with a fresh XDG_DATA_HOME.
## All outcomes are produced by real Battle.advance and actual UI button callbacks.
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _ok(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",note)

func _named_button(node: Node, caption: String) -> Button:
	if node is Button and node.text == caption:
		return node as Button
	for child in node.get_children():
		var found := _named_button(child,caption)
		if found != null:
			return found
	return null

func _label_named(node: Node, caption: String) -> Label:
	if node is Label and node.text == caption:
		return node as Label
	for child in node.get_children():
		var found := _label_named(child,caption)
		if found != null:
			return found
	return null

func _fixture(mode: String) -> bool:
	var path := "user://wbc-profile-v1.1.json"
	if FileAccess.file_exists(path) or FileAccess.file_exists("user://wbc-profile-v1.0.json"):
		return false
	var stage2 := mode in ["reverse-loss","same-loss","clear02i","clear02ii"]
	var rank := 5 if mode in ["queue-win","clear02ii"] else (1 if mode == "clear02i" else 0)
	var state := {
		"schema":1, "rev":1, "coins":13, "rank":rank, "cleared":40, "tier":2,
		"chosen_tier":1 if mode == "clear02i" else 2, "run":3, "run_tier":1, "paid_through":10, "class_mask":0,
		"perk_preset":"defense" if mode in ["queue-win","clear02ii"] else "balanced",
		"wall":floori(Time.get_unix_time_from_system()), "carry":0,
		"roster":["neutrophil","monocyte","lymphocyte"], "tier2_bonus_claimed":false,
	}
	if stage2:
		state.chosen_stage = "stage02"
		state.run_stage = "stage01"
		state.stage2_tier = 1 if mode == "clear02i" else 2
		state.stage2_bonus_mask = 0 if mode == "clear02i" else 1
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(state))
	file.close()
	return true

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if not args.is_empty() else "queue-win"
	if not mode in ["queue-win","queue-loss","reverse-loss","same-loss","clear02i","clear02ii"] or not _fixture(mode):
		printerr("stage-route test requires supported mode and empty XDG_DATA_HOME")
		quit(1)
		return
	ProjectSettings.set_setting("wbc/production/wave_limit",10)
	seed(104) # Reproducibly seed the normal game entrypoint's random run seed.
	var packed: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	var main := packed.instantiate()
	root.add_child(main)
	main.set_process(false)
	var start := _named_button(main,"Bắt đầu")
	_ok(start != null and start.size.y >= 44,"one-tap home for staged profile")
	if start == null:
		quit(1)
		return
	start.pressed.emit()
	_ok(main.battle != null,"actual game Start produces Battle")
	if main.battle == null:
		quit(1)
		return
	var source_stage := "stage02" if mode in ["reverse-loss","same-loss","clear02i","clear02ii"] else "stage01"
	var source_tier := 1 if mode == "clear02i" else 2
	var target_stage := source_stage if mode in ["same-loss","clear02i","clear02ii"] else ("stage01" if source_stage == "stage02" else "stage02")
	var target_tier := 2 if mode == "clear02ii" else 1
	_ok(main.battle.snapshot().stage_id == source_stage and int(main.battle.snapshot().tier) == source_tier, "started saved difficulty on correct stage")
	_ok(main.field.current_stage == source_stage,"actual source arena selected")
	var run := int(main.run_id)
	var starting_coins := int(main.profile.data.coins)
	var speed := _named_button(main,"×1")
	speed.pressed.emit()
	speed.pressed.emit()
	if mode in ["queue-win","queue-loss","reverse-loss"]:
		_named_button(main,"Ải").pressed.emit()
		var stage_tab := main.find_child("Stage2" if target_stage == "stage02" else "Stage1",true,false) as Button
		_ok(stage_tab != null and stage_tab.size.y >= 44,"stage preview is touch-sized")
		if stage_tab != null:
			stage_tab.pressed.emit()
		_ok(String(main.profile.data.chosen_stage) == source_stage,"preview does not commit choice")
		var tier := main.find_child("Tier1",true,false) as Button
		_ok(tier != null and not tier.disabled,"target I unlocked")
		if tier != null:
			tier.pressed.emit()
		_ok(String(main.profile.data.chosen_stage) == target_stage and int(main.profile.data.chosen_tier) == 1,"actual click queues explicit next stage/tier")
		_ok(main.battle.snapshot().stage_id == source_stage and int(main.battle.snapshot().tier) == 2 and int(main.run_id) == run,"queue preserves active battle receipt and stage")
	var opened_late := false
	for i in 9000:
		main._process(0.05)
		var snap: Dictionary = main.battle.snapshot()
		if snap.phase == "perk":
			# Use the actual highlighted UI option, not a modified combat state.
			var preferred: Dictionary = {}
			for option: Dictionary in snap.perk_choices:
				if option.preset == main.profile.data.perk_preset:
					preferred = option
			if not preferred.is_empty():
				var label := _label_named(main,String(preferred.label))
				if label != null and label.get_parent() is Button:
					label.get_parent().pressed.emit()
		elif snap.phase == "result":
			break
		elif int(snap.wave) >= 7 and not opened_late:
			_named_button(main,"Ải").pressed.emit()
			opened_late = true
	var result: Dictionary = main.battle.snapshot()
	var won := mode in ["queue-win","clear02i","clear02ii"]
	_ok(result.phase == "result" and result.result == ("win" if won else "lose"),"actual combat produces expected " + ("win" if won else "defeat"))
	var paid := int(main.profile.data.paid_through)
	var gained := int(main.profile.data.coins) - starting_coins
	if mode == "queue-win":
		_ok(paid == 10 and gained == 45 and bool(main.profile.data.tier2_bonus_claimed) and int(main.profile.data.stage2_bonus_mask) == 0,"active 01II first completion pays its own 45; queued 02I gets nothing")
	elif mode == "clear02i":
		_ok(paid == 10 and gained == 45 and main.profile.max_tier("stage02") == 2 and int(main.profile.data.stage2_bonus_mask) == 1 and not main.profile.data.tier2_bonus_claimed, "actual Stage02 I first clear pays 45 and unlocks only Stage02 II bonus")
	elif mode == "clear02ii":
		_ok(paid == 10 and gained == 55 and int(main.profile.data.stage2_bonus_mask) == 3 and not main.profile.data.tier2_bonus_claimed, "actual Stage02 II first clear pays 55 without touching old Stage01 II bonus")
	else:
		_ok(paid < 10 and gained == paid * (4 if source_stage == "stage02" else 3),"actual defeated run pays only cleared waves at source-stage rate")
	_ok(String(main.profile.data.chosen_stage) == target_stage and int(main.profile.data.chosen_tier) == target_tier,"after outcome exact explicit queued stage or same-stage fallback retained")
	var source_num := "02" if source_stage == "stage02" else "01"
	var target_num := "02" if target_stage == "stage02" else "01"
	var source_roman := "I" if source_tier == 1 else "II"
	var target_roman := "I" if target_tier == 1 else "II"
	_ok(main.modal_kind == "tier" and _label_named(main,"Đang chơi: %s/%s  ·  Lượt sau: %s/%s" % [source_num,source_roman,target_num,target_roman]) != null, "open result panel reflects true active and queued/fallback identity")
	OS.delay_msec(3150)
	main._process(0.05)
	_ok(int(main.run_id) == run + 1 and main.battle.snapshot().stage_id == target_stage and int(main.battle.snapshot().tier) == target_tier,"visible same replay honors chosen route")
	_ok(main.field.current_stage == target_stage and int(main.profile.data.coins) == starting_coins + gained,"actual replay uses correct authored stage without duplicate payout")
	_ok(main.modal_kind == "tier" and main.preview_stage == target_stage and _label_named(main,"Đang chơi: %s/%s  ·  Lượt sau: %s/%s" % [target_num,target_roman,target_num,target_roman]) != null, "open panel survives cross-stage replay and reflects new active identity")
	var expected_path := "res://assets/art_r01/stage02.png" if target_stage == "stage02" else "res://assets/art_r01/stage01.png"
	var expected_boss := "res://assets/stages/stage02/boss.png" if target_stage == "stage02" else "res://assets/sprites/boss.png"
	_ok(main.field.arena.resource_path == expected_path and main.field.sprites.boss.resource_path == expected_boss,"live renderer switches canonical arena + boss sheet, not placeholder")
	print("WBC stage routing %s: %d/%d PASS (paid %d, +%d; result %s)" % [mode,checks-failures,checks,paid,gained,result.result])
	root.remove_child(main)
	main.queue_free()
	quit(0 if failures == 0 else 1)
