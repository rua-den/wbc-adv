extends SceneTree
## Actual full main-scene results, not synthesized contact events.
var checks := 0
var failures := 0
var last_hit_tick := -1
var last_hit_target := -1
var last_hit_cue: Dictionary = {}
var live_scene: Node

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

func _matching_hit_cue(contacts: Array, target_id: int) -> Dictionary:
	for effect: Dictionary in contacts:
		if int(effect.target_id) == target_id and not bool(effect.shield):
			return effect.duplicate(true)
	return {}

func _record_hit(event: Dictionary) -> void:
	if event.type == "hit" and int(event.amount) > 0:
		last_hit_tick = int(event.tick)
		last_hit_target = int(event.target_id)
		# Main's actual event observer is already connected and handles the hit
		# before this test listener. Record its true cue, including suppression.
		last_hit_cue = _matching_hit_cue(live_scene.field._contacts, last_hit_target)

func _run() -> void:
	if FileAccess.file_exists("user://wbc-profile-v1.0.json") or FileAccess.file_exists("user://wbc-profile-v1.1.json"):
		printerr("Result-contact test needs an isolated empty XDG_DATA_HOME.")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var multiplier := 4 if "--x4" in args else 1
	var require_visible := multiplier == 1 or "--visible-result" in args
	# New tactical damage/cooldown timings legitimately place different final
	# strikes inside a live coalesced cue. Seed104 at ×4 expires on that frame;
	# seed313 at ×4 retains a real cue into result (separate strict fixture).
	seed(313 if "--visible-result" in args else 104)
	ProjectSettings.set_setting("wbc/production/wave_limit",10)
	var packed := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var main := packed.instantiate()
	live_scene = main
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
	var before_frame: Array = []
	for i in 25000:
		before_frame = main.field._contacts.duplicate(true)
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
	if require_visible:
		_ok(not last_hit_cue.is_empty() and not _matching_hit_cue(terminal,last_hit_target).is_empty() and main.replay_left > 0.0, "actual terminal target contact visible at result countdown start")
	else:
		# Last hit targets an already visualized actor at age150ms. The exact
		# prior cue must be retained (no restart/duplication), then expire with
		# the actual 50ms frame. Don't confuse suppression with a frozen cue.
		var prior := _matching_hit_cue(before_frame,last_hit_target)
		_ok(not prior.is_empty() and prior == last_hit_cue and not bool(last_hit_cue.get("fresh",true)) and is_equal_approx(float(last_hit_cue.get("age",-1.0)),0.15) and terminal.is_empty() and main.replay_left > 0.0, "actual same-target terminal hit coalesces and expires at 200ms without fabricated restart")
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
	print("WBC result contact ×%d (%s): %d/%d PASS" % [multiplier,"visible" if require_visible else "coalesced",checks-failures,checks])
	main.battle.battle_event.disconnect(_record_hit)
	live_scene = null
	root.remove_child(main)
	main.queue_free()
	quit(0 if failures == 0 else 1)
