extends SceneTree
## An actual W3 and W6 through the shipped scene. No injected choices or procs.
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _ok(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", note)

func _find_button(node: Node, caption: String) -> Button:
	if node is Button and node.text == caption:
		return node as Button
	for child in node.get_children():
		var found := _find_button(child, caption)
		if found != null:
			return found
	return null

func _layout_fits(node: Node) -> bool:
	for child in node.get_children():
		if child is Control and child.is_visible_in_tree() and child.get_parent() is Control:
			if not child.get_parent().get_global_rect().grow(0.5).encloses(child.get_global_rect()):
				printerr("Out of bounds: ", child.name, " ", child.get_global_rect())
				return false
			if child is Button and minf(child.size.x, child.size.y) < 44.0:
				return false
			if child is Label and child.get_visible_line_count() < child.get_line_count():
				printerr("Truncated label: ", child.text, " (", child.get_visible_line_count(), "/", child.get_line_count(), ")")
				return false
		if not _layout_fits(child):
			return false
	return true

func _advance_to(main: Node, phase: String) -> Dictionary:
	for i in 15000:
		main._process(0.05)
		var snap: Dictionary = main.battle.snapshot()
		if snap.phase in [phase, "result"]:
			return snap
	return main.battle.snapshot()

func _check_cards(main: Node, state: Dictionary, deepen: bool) -> void:
	_ok(state.phase == "perk" and state.perk_choices.size() == 3 and _layout_fits(main.modal), "three visible, readable 44px choices")
	var auto_picks := 0
	for option: Dictionary in state.perk_choices:
		var card := main.find_child("Perk_" + String(option.id), true, false) as Button
		_ok(card != null and not card.disabled, "card is actionable: " + String(option.id))
		if card == null:
			continue
		var icon_ok := false
		for child in card.get_children():
			if child is TextureRect and child.texture != null and child.mouse_filter == Control.MOUSE_FILTER_IGNORE:
				icon_ok = true
		_ok(icon_ok, "visible imported icon does not intercept card tap: " + String(option.id))
		var actual := card.find_child("PerkEffect", true, false) as Label
		var rank := card.find_child("PerkRank", true, false) as Label
		var expected_mechanism := String(option.description).trim_prefix(String(option.base_description) + "\n").get_slice(": ",1)
		_ok(actual != null and actual.text == expected_mechanism and card.tooltip_text == option.description, "concise mechanism and full canonical tooltip: " + String(option.id))
		var bonus := card.find_child("PerkBonus", true, false) as Label
		var heal := card.find_child("PerkHeal", true, false) as Label
		_ok(bonus != null and str(int(option.bonus_percent)) + "%" in bonus.text and ((heal != null and str(int(option.heal_percent)) + "%" in heal.text) if int(option.heal_percent) > 0 else heal == null), "live canonical bonus/heal numbers displayed: " + String(option.id))
		var expected_rank := 2 if deepen and option.family == "attack" else 1
		var expected_verb := "Nâng bậc" if expected_rank == 2 else ("Mở thêm" if deepen else "Mở")
		_ok(int(option.rank) == expected_rank and rank != null and rank.text.begins_with(expected_verb+" · ") and rank.text.ends_with("II" if expected_rank == 2 else " I"), "shown deepen or mix rank: " + String(option.id))
		for child in card.get_children():
			if child is Label and child.text == "TỰ CHỌN":
				auto_picks += 1
				_ok(option.preset == "attack", "highlight denotes actual attack preset")
	_ok(auto_picks == 1, "exactly one auto-highlight")

func _run() -> void:
	if FileAccess.file_exists("user://wbc-profile-v1.0.json") or FileAccess.file_exists("user://wbc-profile-v1.1.json"):
		printerr("Requires isolated empty XDG_DATA_HOME.")
		quit(1)
		return
	var mix := "--mix" in OS.get_cmdline_user_args()
	seed(104)
	ProjectSettings.set_setting("wbc/production/wave_limit",10)
	var packed := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	main.set_process(false)
	_find_button(main, "Tự chọn: Cân bằng").pressed.emit()
	_find_button(main, "Bắt đầu").pressed.emit()
	main.speed_button.pressed.emit()
	main.speed_button.pressed.emit()
	_ok(int(main.battle.snapshot().speed) == 4 and not main.synergy_label.visible, "one-tap real start at ×4 has no phantom synergy")
	var w3 := _advance_to(main, "perk")
	await process_frame # Settle Godot text layout without ticking the disabled game process.
	_ok(int(w3.wave) == 3 and float(w3.perk_remaining) == 10.0, "real W3 opens with exact 10-second choice")
	_check_cards(main,w3,false)
	_ok(not main.synergy_label.visible, "offered ranks do not count as picked status")
	if mix:
		(main.find_child("Perk_surge",true,false) as Button).pressed.emit()
	else:
		# Existing entrypoint_test also exercises literal wall-clock timing;
		# this test advances its monotonic anchor to avoid a duplicate wait.
		main.last_frame_usec -= 9000000
		main._process(0.05)
		_ok(main.battle.snapshot().phase == "perk" and float(main.battle.snapshot().perk_remaining) > 0.0, "no auto-pick at 9 visible seconds")
		main.last_frame_usec -= 1100000
		main._process(0.05)
	var picked: Dictionary = main.battle.snapshot()
	_ok(picked.picked_perks == ["surge"] and int(picked.synergy_summary.attack.rank) == 1, "W3 actual selection activates attack rank one")
	_ok(main.synergy_label.visible and "Liên kích I: 0 lần" in main.synergy_label.text, "HUD reflects actual family and zero procs")
	var w6 := _advance_to(main, "perk")
	await process_frame
	_ok(int(w6.wave) == 6 and int(w6.synergy_summary.attack.procs) > 0 and float(w6.perk_remaining) == 10.0, "actual W4-W6 combat triggers positive procs and next 10-second choice")
	_check_cards(main,w6,true)
	if mix:
		(main.find_child("Perk_aegis",true,false) as Button).pressed.emit()
	else:
		(main.find_child("Perk_precision",true,false) as Button).pressed.emit()
	picked = main.battle.snapshot()
	var rank_attack := 1 if mix else 2
	var rank_defense := 1 if mix else 0
	_ok(int(picked.synergy_summary.attack.rank) == rank_attack and int(picked.synergy_summary.defense.rank) == rank_defense and int(picked.synergy_summary.balanced.rank) == 0, "actual W6 choice mixes or deepens without inventing a family")
	await process_frame
	var current_caption: String = main.synergy_label.text
	_ok(("Hộ vệ I:" in current_caption) == mix and ("Liên kích II:" in current_caption) == not mix, "HUD states only selected ranks")
	_ok(not main.status_label.get_global_rect().intersects(main.synergy_label.get_global_rect()) and not main.synergy_label.get_global_rect().intersects(main.hint_label.get_global_rect()), "HUD rows remain separate: %s / %s / %s" % [main.status_label.get_global_rect(), main.synergy_label.get_global_rect(), main.hint_label.get_global_rect()])
	var worst: String = main._synergy_text({"attack":{"rank":1,"procs":999},"balanced":{"rank":1,"procs":999}})
	var font: Font = main.synergy_label.get_theme_font("font")
	var font_size: int = main.synergy_label.get_theme_font_size("font_size")
	_ok(font.get_string_size(worst,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x <= main.synergy_label.size.x, "longest legal two-family 999-count label fits at logical scale")
	var final := _advance_to(main, "result")
	_ok(final.phase == "result" and final.result == "win" and int(main.profile.data.coins) == 25, "actual full run still pays old 25-token total")
	var before_run := int(main.run_id)
	main.last_frame_usec -= 3100000
	main._process(0.05)
	_ok(int(main.run_id) == before_run + 1 and not main.synergy_label.visible and not main.battle.snapshot().has("synergy_summary"), "automatic replay resets per-run synergy display and model")
	print("WBC synergy UI %s: %d/%d PASS" % ["mix" if mix else "deepen", checks-failures,checks])
	root.remove_child(main)
	main.queue_free()
	quit(0 if failures == 0 else 1)
