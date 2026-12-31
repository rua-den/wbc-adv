extends SceneTree
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func ok(value: bool, note: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ",note)
func button(node: Node, caption: String) -> Button:
	if node is Button and node.text == caption:
		return node
	for child in node.get_children():
		var found := button(child,caption)
		if found != null:
			return found
	return null
func label(node: Node, caption: String) -> Label:
	if node is Label and node.text == caption:
		return node
	for child in node.get_children():
		var found := label(child,caption)
		if found != null:
			return found
	return null
func _run() -> void:
	if FileAccess.file_exists("user://wbc-profile-v1.1.json") or FileAccess.file_exists("user://wbc-profile-v1.0.json"):
		quit(1)
		return
	# Real legacy save format, pre-R03 and already won Stage02 I.
	var fixture := {"schema":1,"rev":1,"coins":13,"rank":5,"cleared":40,"tier":2,"chosen_tier":1,"run":3,"run_tier":1,"paid_through":10,"class_mask":0,"perk_preset":"defense","wall":floori(Time.get_unix_time_from_system()),"carry":0,"roster":["neutrophil","monocyte","lymphocyte"],"tier2_bonus_claimed":false,"chosen_stage":"stage02","run_stage":"stage02","stage2_tier":2,"stage2_bonus_mask":1}
	var file := FileAccess.open("user://wbc-profile-v1.1.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(fixture))
	file.close()
	ProjectSettings.set_setting("wbc/production/wave_limit",10)
	seed(104)
	var main: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(main)
	main.set_process(false)
	ok(main.profile.max_tier("stage03") == 1 and main.profile.data.coins == 13,"legacy Stage02 victory unlocks 03 without payout")
	(main.find_child("HomeStagePicker",true,false) as Button).pressed.emit()
	var card := main.find_child("Stage3",true,false) as Button
	ok(card != null and card.size.y >= 44,"third stage card")
	card.pressed.emit()
	var tier := main.find_child("Tier1",true,false) as Button
	ok(not tier.disabled and main.find_child("Tier2",true,false).disabled,"Stage03 I selectable, II locked")
	tier.pressed.emit()
	button(main,"Bắt đầu").pressed.emit()
	ok(main.battle != null and main.battle.snapshot().stage_id == "stage03" and main.field.current_stage == "stage03","actual start loads the map")
	var seen := {}
	var atlas_ok := true
	button(main,"×1").pressed.emit()
	button(main,"×2").pressed.emit()
	for i in range(18000):
		main._process(0.05)
		var snap: Dictionary = main.battle.snapshot()
		for actor in snap.actors:
			if actor.side == "enemy":
				seen[actor.kind] = true
				var tex: Texture2D = main.field._actor_texture(actor)
				if tex == null or tex.get_width() != 2 * tex.get_height():
					atlas_ok = false
		if snap.phase == "perk":
			for option in snap.perk_choices:
				if option.preset == main.profile.data.perk_preset:
					var choice := label(main,String(option.label))
					if choice != null and choice.get_parent() is Button:
						choice.get_parent().pressed.emit()
					break
		if snap.phase == "result":
			break
	var final: Dictionary = main.battle.snapshot()
	ok(final.phase == "result" and final.result == "win" and main.profile.data.paid_through == 10,"real scene stage03 win")
	ok(seen.size() == 9 and atlas_ok,"all nine species render through native atlas")
	ok(main.profile.max_tier("stage03") == 2 and main.profile.data.stage3_bonus_mask == 1 and main.profile.data.coins == 68,"exact 55 token first clear and II opens")
	print("WBC Stage03 entrypoint: %d/%d PASS" % [checks-failures,checks])
	main.free()
	quit(0 if failures == 0 else 1)
