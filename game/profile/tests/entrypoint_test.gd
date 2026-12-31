extends SceneTree
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _ok(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", note)

func _button_named(node: Node, value: String) -> Button:
	if node is Button and node.text == value:
		return node as Button
	for child in node.get_children():
		var candidate := _button_named(child,value)
		if candidate != null:
			return candidate
	return null

func _label_named(node: Node, value: String) -> Label:
	if node is Label and node.text == value:
		return node as Label
	for child in node.get_children():
		var candidate := _label_named(child,value)
		if candidate != null:
			return candidate
	return null

func _labels_fit(node: Node) -> bool:
	for child in node.get_children():
		if child is Label and child.is_visible_in_tree() and child.get_parent() is Control:
			var bounds: Rect2 = child.get_parent().get_global_rect().grow(0.5)
			if not bounds.encloses(child.get_global_rect()):
				printerr("Layout overflow: ", child.text)
				return false
		if not _labels_fit(child):
			return false
	return true

func _ready_for(main: Node, expected: Array) -> Dictionary:
	for i in 5000:
		main._process(0.05)
		var snap: Dictionary = main.battle.snapshot()
		if snap.phase in expected:
			return snap
	return main.battle.snapshot()

func _write_v1_returning_fixture() -> bool:
	# Only run in a fresh XDG_DATA_HOME; never overwrite a real profile.
	var path := "user://wbc-profile-v1.1.json"
	if FileAccess.file_exists(path) or FileAccess.file_exists("user://wbc-profile-v1.0.json"):
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({
		"schema":1, "rev":1, "coins":13, "rank":2, "cleared":10, "tier":2,
		"chosen_tier":2, "run":3, "run_tier":1, "paid_through":10, "class_mask":1,
		"perk_preset":"defense", "wall":floori(Time.get_unix_time_from_system()),
		"carry":0, "roster":["monocyte","lymphocyte","eosinophil"],
	}))
	file.close()
	return true

func _run() -> void:
	var full := "--full" in OS.get_cmdline_user_args()
	var returning_stage2 := "--returning-stage2" in OS.get_cmdline_user_args()
	var returning := "--returning" in OS.get_cmdline_user_args() or returning_stage2
	if returning and not _write_v1_returning_fixture():
		printerr("RETURNING TEST requires isolated empty XDG_DATA_HOME")
		quit(1)
		return
	ProjectSettings.set_setting("wbc/production/wave_limit",10 if full else 3)
	var scene_path: String = ProjectSettings.get_setting("application/run/main_scene")
	var packed: PackedScene = load(scene_path)
	var main := packed.instantiate()
	root.add_child(main)
	main.set_process(false)
	_ok(_labels_fit(main.modal), "home labels contained within portrait panel")
	var controls_ok := true
	for button: Button in main.footer:
		controls_ok = controls_ok and button.icon != null and button.size.y >= 44 and button.size.x <= 104.5
	_ok(controls_ok, "footer navigation has imported icon art and preserves 44px targets")
	_ok(main._ui_texture("heart") == main._ui_texture("heart") and main._ui_texture("heart") != null, "icon texture cache uses the same imported Texture2D")
	_ok(_label_named(main,"ẢI 01  /  " + ("TRỞ LẠI" if returning else "BẮT ĐẦU")) != null, "onboarding marks stage and first/returning state correctly")
	_ok(_label_named(main,"ĐỘ KHÓ " + ("II" if returning else "I")) != null, "home displays the actual saved difficulty")
	_ok(_label_named(main,"%d đợt%s" % [10 if full else 3, " · Boss cuối" if full else ""]) != null, "home goal matches actual configured waves")
	if returning:
		_ok(int(main.profile.data.coins) == 13 and int(main.profile.data.rank) == 2 and String(main.profile.data.perk_preset) == "defense", "V1 saved wallet, rank and preset restored")
		_ok(main.profile.roster() == ["monocyte","lymphocyte","eosinophil"], "V1 saved roster restored")
		if returning_stage2:
			var original_run := int(main.profile.data.run)
			var picker := main.find_child("HomeStagePicker",true,false) as Button
			_ok(picker != null and picker.size.y >= 44, "optional pre-Start stage picker touch size")
			picker.pressed.emit()
			(main.find_child("Stage2",true,false) as Button).pressed.emit()
			_button_named(main,"×").pressed.emit()
			_ok(main.modal_kind == "home" and main.profile.data.chosen_stage == "stage01" and main.field.current_stage == "stage01" and int(main.profile.data.run) == original_run, "close optional picker returns Home with no choice or run")
			picker = main.find_child("HomeStagePicker",true,false) as Button
			picker.pressed.emit()
			(main.find_child("Stage2",true,false) as Button).pressed.emit()
			var tier_i := main.find_child("Tier1",true,false) as Button
			_ok(tier_i != null and not tier_i.disabled, "migrated old profile has Stage02 I available before Start")
			tier_i.pressed.emit()
			_ok(main.modal_kind == "home" and main.profile.data.chosen_stage == "stage02" and int(main.profile.data.chosen_tier) == 1 and main.field.current_stage == "stage02" and int(main.profile.data.run) == original_run and main.battle == null, "optional stage choice returns Home, switches actual preview, does not journal battle")
			_ok(_label_named(main,"ẢI 02  /  TRỞ LẠI") != null and _label_named(main,"ĐỘ KHÓ I") != null and _labels_fit(main.modal), "Home reflects chosen stage and remains within portrait")
	elif full:
		var preset := _button_named(main,"Tự chọn: Cân bằng")
		_ok(preset != null, "preset available before Start")
		if preset != null:
			preset.pressed.emit()
			_button_named(main,"Tự chọn: Tấn công").pressed.emit()
			_ok(String(main.profile.data.perk_preset) == "defense", "preset chosen and committed through actual UI")
	var launch := _button_named(main,"Bắt đầu")
	_ok(launch != null and launch.size.y >= 44, "main scene has touch-sized Start")
	_ok(launch != null and absf(launch.get_global_rect().get_center().y - 441.0) < 0.1, "one-tap Start preserves validated portrait target")
	if launch == null:
		quit(1)
		return
	launch.pressed.emit()
	_ok(main.battle != null and int(main.run_id) > 0, "Start begins actual battle and journaled run")
	_ok(main.battle.snapshot().actors.size() == 3, "three allied actors in new battle")
	_ok(main.modal_kind == "", "no additional tutorial modal after Start")
	if returning:
		var expected_tier := 1 if returning_stage2 else 2
		var expected_stage := "stage02" if returning_stage2 else "stage01"
		_ok(int(main.battle.snapshot().tier) == expected_tier and int(main.profile.data.chosen_tier) == expected_tier and main.battle.snapshot().stage_id == expected_stage, "returning profile launches selected difficulty and stage in one Start tap")
		var kinds: Array = []
		for actor in main.battle.snapshot().actors:
			kinds.append(String(actor.kind))
		_ok(kinds == ["monocyte","lymphocyte","eosinophil"], "returning saved roster used by actual battle")
		print("WBC native returning-V1 UI: %d/%d PASS" % [checks-failures,checks])
		root.remove_child(main)
		main.queue_free()
		quit(0 if failures == 0 else 1)
		return

	_button_named(main,"Đội hình").pressed.emit()
	_ok(_labels_fit(main.modal), "roster labels remain within their cards")
	var selected := main.find_child("Select_neutrophil",true,false) as Button
	_ok(selected != null and selected.size.y >= 44, "icon-first roster with touch-size selection")
	if selected != null:
		selected.pressed.emit()
	_ok(main.modal_kind == "role" and main.draft_roster.size() == 3, "in-team card opens details without emptying a roster slot")
	var back_from_selected := _button_named(main,"Quay lại đội hình")
	if back_from_selected != null:
		back_from_selected.pressed.emit()
	var detail := main.find_child("Details_basophil",true,false) as Button
	_ok(detail != null and detail.size.x >= 44 and detail.size.y >= 44 and not detail.disabled, "locked class details remain readable without purchase")
	if detail != null:
		detail.pressed.emit()
	_ok(main.modal_kind == "role" and _label_named(main,"151") != null and _label_named(main,"18") != null and _label_named(main,"1.10 s") != null and _label_named(main,"96 px") != null, "role popup shows canonical Basophil base stats")
	_ok(_labels_fit(main.modal), "role skill/stats labels remain within portrait panel")
	var back := _button_named(main,"Quay lại đội hình")
	if back != null:
		back.pressed.emit()
	_ok(main.modal_kind == "roster" and main.draft_roster == ["neutrophil","monocyte","lymphocyte"], "detail back preserves complete draft without purchase or reset")
	var save := _button_named(main,"Lưu đội hình")
	_ok(save.disabled and main.profile.roster() == main.draft_roster, "unchanged starter team needs no additional save tap")
	_button_named(main,"×").pressed.emit()

	_button_named(main,"Ải").pressed.emit()
	_ok(_labels_fit(main.modal), "tier and reward labels remain within their panels")
	var tier2 := main.find_child("Tier2",true,false) as Button
	_ok(tier2 != null and tier2.disabled and _label_named(main,"10 đợt: 35 mảnh") != null and _label_named(main,"+10 mảnh lần đầu từ V0.2") != null, "Tier II locked with honest base and one-time rewards")
	_ok(_label_named(main,"10 đợt: 25 mảnh") != null, "Tier I base clear reward explicit")
	var stage2 := main.find_child("Stage2",true,false) as Button
	_ok(stage2 != null and stage2.size.y >= 44 and not stage2.disabled, "locked Stage02 has inspectable touch preview")
	if stage2 != null:
		stage2.pressed.emit()
	_ok(_labels_fit(main.modal), "Stage02 locked preview fits portrait panel")
	var locked_i := main.find_child("Tier1",true,false) as Button
	var locked_ii := main.find_child("Tier2",true,false) as Button
	_ok(locked_i != null and locked_i.disabled and locked_ii != null and locked_ii.disabled and _label_named(main,"10 đợt: 45 mảnh") != null, "locked Stage02 shows honest future tier rewards without selectable runs")
	_ok(main.profile.data.chosen_stage == "stage01" and int(main.profile.data.chosen_tier) == 1, "locked stage preview never commits or changes active battle")
	var stage3 := main.find_child("Stage3",true,false) as Button
	_ok(stage3 != null and stage3.size.y >= 44,"Stage03 touch preview")
	if stage3 != null:
		stage3.pressed.emit()
		_ok(_labels_fit(main.modal) and main.find_child("Tier1",true,false).disabled and main.profile.data.chosen_stage == "stage01","Stage03 locked preview fits without changing route")
	_button_named(main,"×").pressed.emit()
	var speed := _button_named(main,"×1")
	speed.pressed.emit()
	speed.pressed.emit()
	_ok(main.battle.snapshot().speed == 4, "speed control wired to battle")
	main._process(0.1)
	var tick := int(main.battle.snapshot().battle_tick)
	main.native_paused = true
	for i in 8:
		main._process(0.25)
	_ok(int(main.battle.snapshot().battle_tick) == tick, "hidden app does not simulate")
	main.native_paused = false
	main._process(10.0)
	_ok(int(main.battle.snapshot().battle_tick) == tick, "resume skips accumulated frame delta")
	for i in 5000:
		main._process(0.05)
		if int(main.profile.data.paid_through) >= 1:
			break
	_ok(int(main.profile.data.paid_through) == 1 and int(main.profile.data.coins) == 2 and main.modal_kind == "", "W1 clears and pays via actual gameplay with no forced tutorial")
	if full:
		var offered := _ready_for(main,["perk","result"])
		_ok(offered.phase == "perk" and offered.perk_choices.size() == 3, "entrypoint renders three real perk choices")
		_ok(absf(float(offered.perk_remaining) - 10.0) < 0.001 and main.modal_kind == "perk", "perk starts with exact 10 visible seconds at ×4")
		var highlighted := _label_named(main,"TỰ CHỌN")
		_ok(highlighted != null and _label_named(highlighted.get_parent(),"Khiên lõi") != null, "highlight matches the persisted defense preset")
		if offered.phase == "perk":
			main.native_paused = true
			main._process(0.05)
			OS.delay_msec(1200)
			main._process(0.05)
			_ok(absf(float(main.battle.snapshot().perk_remaining) - 10.0) < 0.001, "perk timer stops while hidden")
			main.native_paused = false
			main._process(0.05)
			var frozen_tick := int(main.battle.snapshot().battle_tick)
			OS.delay_msec(9000)
			main._process(0.05)
			_ok(main.battle.snapshot().phase == "perk" and float(main.battle.snapshot().perk_remaining) <= 1.05, "real nine-second visible hitch counts at ×4")
			OS.delay_msec(1100)
			main._process(0.05)
			_ok(main.battle.snapshot().picked_perks == ["bulwark"], "10 visible seconds auto-pick highlighted defense option")
			_ok(main.modal_kind != "perk" and int(main.battle.snapshot().battle_tick) == frozen_tick, "timeout dismisses modal with no catch-up combat")
			var second := _ready_for(main,["perk","result"])
			_ok(second.phase == "perk" and int(second.wave) == 6, "second perk reached through actual battle")
			var button_label := _label_named(main,"Chính xác")
			_ok(button_label != null and button_label.get_parent() is Button, "second perk has a manual option button")
			if button_label != null:
				button_label.get_parent().pressed.emit()
			_ok(main.battle.snapshot().picked_perks == ["bulwark","precision"], "manual selection overrides autoplay default")
	if full:
		_button_named(main,"Ải").pressed.emit()
		stage2 = main.find_child("Stage2",true,false) as Button
		stage2.pressed.emit()
		_ok(main.modal_kind == "tier" and main.preview_stage == "stage02" and (main.find_child("Tier1",true,false) as Button).disabled, "locked Stage02 preview remains open before W10")
	var result := _ready_for(main,["result"])
	_ok(result.result == "win", "native entrypoint reaches tier win")
	_ok(int(main.profile.data.coins) == (25 if full else 6), "actual wave rewards plus boss only in full 10-wave run")
	_ok(int(main.profile.data.tier) == (2 if full else 1), "tier II unlocked only by full clear")
	if full:
		var newly_open := main.find_child("Tier1",true,false) as Button
		_ok(main.modal_kind == "tier" and main.preview_stage == "stage02" and newly_open != null and not newly_open.disabled, "W10 refresh opens Stage02 I in place, preserves preview")
	var first_run := int(main.run_id)
	OS.delay_msec(2600)
	main._process(0.05)
	_ok(int(main.run_id) == first_run, "replay waits three visible seconds")
	OS.delay_msec(500)
	main._process(0.05)
	_ok(int(main.run_id) == first_run + 1 and int(main.battle.snapshot().tier) == 1, "fresh same-tier replay after three seconds")
	_ok(int(main.profile.data.coins) == (25 if full else 6), "replay does not duplicate old run rewards")
	if full:
		_ok(main.modal_kind == "tier" and main.preview_stage == "stage02" and _label_named(main,"Đang chơi: 01/I  ·  Lượt sau: 01/I") != null, "open panel survives automatic replay and refreshes actual identity")
		var open_i := main.find_child("Tier1",true,false) as Button
		var closed_ii := main.find_child("Tier2",true,false) as Button
		_ok(open_i != null and not open_i.disabled and closed_ii != null and closed_ii.disabled, "actual Stage01 W10 unlocks only Stage02 I")
		var stage1 := main.find_child("Stage1",true,false) as Button
		stage1.pressed.emit()
		tier2 = main.find_child("Tier2",true,false) as Button
		_ok(tier2 != null and not tier2.disabled, "clear unlocks difficulty II in the actual difficulty panel")
		if tier2 != null:
			tier2.pressed.emit()
		_ok(int(main.battle.snapshot().tier) == 1 and int(main.profile.data.chosen_tier) == 2, "manual difficulty choice applies only next run")
	print("WBC native entrypoint %s: %d/%d PASS" % ["S2" if full else "S1",checks-failures,checks])
	root.remove_child(main)
	main.queue_free()
	quit(0 if failures == 0 else 1)
