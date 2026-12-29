extends SceneTree
## Actual full main-scene results, not synthesized contact events.
var checks := 0
var failures := 0
var last_hit_tick := -1

func _initialize() -> void:
	call_deferred("_run")

func _ok(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", note)

func _button(node: Node, caption: String) -> Button:
	if node is Button and node.text == caption:
		return node as Button
	for child in node.get_children():
		var found := _button(child, caption)
		if found != null:
			return found
	return null

func _record_hit(event: Dictionary) -> void:
	if event.type == "hit" and int(event.amount) > 0:
		last_hit_tick = int(event.tick)

func _run() -> void:
	if FileAccess.file_exists("user://wbc-profile-v1.0.json") or FileAccess.file_exists("user://wbc-profile-v1.1.json"):
		printerr("Result-contact test needs an isolated empty XDG_DATA_HOME.")
		quit(1)
		return
	var multiplier := 4 if "--x4" in OS.get_cmdline_user_args() else 1
	seed(104)
	ProjectSettings.set_setting("wbc/production/wave_limit",10)
	var packed := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	main.set_process(false)
	_button(main, "Bắt đầu").pressed.emit()
	if multiplier == 4:
		main.speed_button.pressed.emit()
		main.speed_button.pressed.emit()
	main.battle.battle_event.connect(_record_hit)
	_ok(main.field.contact_vfx != null, "real contact atlas imported")
	_ok(int(main.battle.snapshot().speed) == multiplier, "actual requested gameplay speed")
	var start_run := int(main.run_id)
	for i in 25000:
		main._process(0.05)
		var state: Dictionary = main.battle.snapshot()
		if state.phase == "result":
			break
		if state.phase == "perk":
			main._pick_perk("tempo" if int(state.wave) == 3 else "flow")
	var result: Dictionary = main.battle.snapshot()
	_ok(result.phase == "result" and result.result == "win" and int(main.profile.data.paid_through) == 10, "actual full W10 win and paid receipt")
	_ok(last_hit_tick == int(result.battle_tick), "terminal battle tick contains actual positive hit event")
	var terminal: Array = main.field._contacts.duplicate(true)
	_ok(not terminal.is_empty() and main.replay_left > 0.0, "real contact visible at result countdown start")
	main.native_paused = true
	for i in 5:
		main._process(0.05)
	_ok(main.field._contacts == terminal, "hidden result does not consume contact lifetime")
	main.native_paused = false
	main._process(0.05)
	_ok(main.field._contacts == terminal, "resume skips accumulated hidden delta")
	# Four 50 ms visible presentation frames must consume a 200 ms contact;
	# allow one extra frame for floating-point rounding at the exact threshold.
	for i in 5:
		main._process(0.05)
	_ok(main.field._contacts.is_empty(), "final-hit contacts expire before replay, at real-time lifetime for this speed")
	_ok(main.run_id == start_run and main.replay_left > 0.0 and main.battle.snapshot() == result and int(main.profile.data.coins) == 25, "countdown remains active without ticking combat or paying again")
	print("WBC result contact ×%d: %d/%d PASS" % [multiplier,checks-failures,checks])
	root.remove_child(main)
	main.queue_free()
	quit(0 if failures == 0 else 1)
