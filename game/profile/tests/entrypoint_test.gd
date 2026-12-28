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

func _ready_for(main: Node, expected: Array) -> Dictionary:
	for i in 5000:
		main._process(0.05)
		var snap: Dictionary = main.battle.snapshot()
		if snap.phase in expected:
			return snap
	return main.battle.snapshot()

func _run() -> void:
	var full := "--full" in OS.get_cmdline_user_args()
	ProjectSettings.set_setting("wbc/production/wave_limit",10 if full else 3)
	var scene_path: String = ProjectSettings.get_setting("application/run/main_scene")
	var packed: PackedScene = load(scene_path)
	var main := packed.instantiate()
	root.add_child(main)
	main.set_process(false)
	if full:
		var preset := _button_named(main,"Tự chọn: Cân bằng")
		_ok(preset != null, "preset available before Start")
		if preset != null:
			preset.pressed.emit()
			_button_named(main,"Tự chọn: Tấn công").pressed.emit()
			_ok(String(main.profile.data.perk_preset) == "defense", "preset chosen and committed through actual UI")
	var launch := _button_named(main,"Bắt đầu")
	_ok(launch != null and launch.size.y >= 44, "main scene has touch-sized Start")
	if launch == null:
		quit(1)
		return
	launch.pressed.emit()
	_ok(main.battle != null and int(main.run_id) > 0, "Start begins actual battle and journaled run")
	_ok(main.battle.snapshot().actors.size() == 3, "three allied actors in new battle")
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
	var result := _ready_for(main,["result"])
	_ok(result.result == "win", "native entrypoint reaches tier win")
	_ok(int(main.profile.data.coins) == (25 if full else 6), "actual wave rewards plus boss only in full 10-wave run")
	_ok(int(main.profile.data.tier) == (2 if full else 1), "tier II unlocked only by full clear")
	var first_run := int(main.run_id)
	OS.delay_msec(2600)
	main._process(0.05)
	_ok(int(main.run_id) == first_run, "replay waits three visible seconds")
	OS.delay_msec(500)
	main._process(0.05)
	_ok(int(main.run_id) == first_run + 1 and int(main.battle.snapshot().tier) == 1, "fresh same-tier replay after three seconds")
	_ok(int(main.profile.data.coins) == (25 if full else 6), "replay does not duplicate old run rewards")
	print("WBC native entrypoint %s: %d/%d PASS" % ["S2" if full else "S1",checks-failures,checks])
	root.remove_child(main)
	main.queue_free()
	quit(0 if failures == 0 else 1)
