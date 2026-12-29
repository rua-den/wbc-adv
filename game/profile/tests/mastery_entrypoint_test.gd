extends SceneTree

const Data = preload("res://game/data/battle_data.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _ok(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func _text_node(node: Node, text: String, find_button: bool = false) -> Control:
	var is_wanted := node is Button if find_button else node is Label
	if is_wanted and node.text == text:
		return node as Control
	for child in node.get_children():
		var result := _text_node(child, text, find_button)
		if result != null:
			return result
	return null

func _click(node: Node, name: String) -> bool:
	var button := node.find_child(name, true, false) as Button
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true

func _press(node: Node, text: String) -> bool:
	var button := _text_node(node,text,true) as Button
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true

func _layout_fits(node: Node) -> bool:
	for child in node.get_children():
		if child is Control and child.is_visible_in_tree() and child.get_parent() is Control:
			var bounds: Rect2 = child.get_parent().get_global_rect().grow(0.5)
			if not bounds.encloses(child.get_global_rect()):
				printerr("Layout overflow: ", child.name, " ", child.get_global_rect(), " vs ", bounds)
				return false
			if child is Button and minf(child.size.x, child.size.y) < 44.0:
				printerr("Button smaller than 44 px: ", child.name)
				return false
		if not _layout_fits(child):
			return false
	return true

func _actual_roster(main: Node) -> Array[String]:
	var ids: Array[String] = []
	for actor in main.battle.snapshot().actors:
		if actor.side == "ally":
			ids.append(String(actor.kind))
	return ids

func _battle_frame(main: Node) -> Dictionary:
	main._process(0.05)
	var snap: Dictionary = main.battle.snapshot()
	if snap.phase == "perk":
		var wanted := "Nhịp bền" if snap.wave == 3 else "Đồng nhịp"
		var option := _text_node(main.modal,wanted)
		if option == null or not option.get_parent() is Button:
			return {}
		option.get_parent().pressed.emit()
	return snap

func _finish_run(main: Node) -> bool:
	for i in 15000:
		var snap := _battle_frame(main)
		if snap.is_empty():
			return false
		if snap.phase == "result":
			return snap.result == "win"
	return false

func _until_wave(main: Node, required: int) -> bool:
	for i in 15000:
		if int(main.profile.data.paid_through) >= required:
			return true
		var snap := _battle_frame(main)
		if snap.is_empty() or snap.phase == "result":
			return false
	return false

func _run() -> void:
	var had_profile := FileAccess.file_exists("user://wbc-profile-v1.0.json") or FileAccess.file_exists("user://wbc-profile-v1.1.json")
	if had_profile:
		printerr("Test needs an isolated empty XDG_DATA_HOME.")
		quit(1)
		return
	seed(104)
	var scene_path: String = ProjectSettings.get_setting("application/run/main_scene")
	var packed: PackedScene = load(scene_path)
	var main := packed.instantiate()
	root.add_child(main)
	main.set_process(false)
	var first: Array[String] = ["neutrophil","monocyte","lymphocyte"]
	var queued: Array[String] = ["eosinophil","monocyte","lymphocyte"]
	_ok(_press(main,"Bắt đầu") and main.modal_kind == "" and _actual_roster(main) == first, "one tap Start uses real starter roster without mastery or additional overlays")
	_ok(_press(main,"Đội hình") and _click(main,"Details_neutrophil"), "open the mastery detail through visible entrypoint controls")
	var early := main.find_child("MasteryAction",true,false) as Button
	_ok(_layout_fits(main.modal) and early != null and early.disabled and early.text == "Học · 30 mảnh", "mastery action has valid touch/layout and explicitly displays 30-token XP-gated learn")
	var xp := main.find_child("MasteryXp",true,false) as Label
	_ok(xp != null and xp.text == "0/20 XP" and _text_node(main.modal,Data.MASTERY_TECHNIQUES.neutrophil.description) != null, "detail shows canonical effect and fresh zero XP")
	for i in 5000:
		main._process(0.05)
		if int(main.profile.data.paid_through) >= 1:
			break
	_ok(xp.text == "1/20 XP" and main.modal_kind == "role", "actual W1 earns XP and updates the open role detail without swapping the panel")
	_ok(_press(main,"×") and _press(main,"×") and _until_wave(main,7), "reach W7 with the original starter team")
	_ok(_press(main,"Đội hình"), "watch affordability change on the real open roster panel")
	var buy_row := main.find_child("Select_eosinophil",true,false) as Button
	_ok(buy_row != null and buy_row.disabled and main.profile.data.coins == 14, "locked 15-token class disabled at 14 earned tokens")
	_ok(_until_wave(main,8) and main.modal_kind == "roster" and main.find_child("Select_eosinophil",true,false) == buy_row and not buy_row.disabled and main.profile.data.coins == 16, "actual W8 wallet top-up enables the same open buy row immediately")
	_ok(_press(main,"×") and _finish_run(main), "first actual Starter win")
	_ok(main.profile.data.coins == 25 and main.profile.mastery_xp("neutrophil") == 10, "full run pays original 25 and 10 XP")
	main.replay_left = 0.0 # Existing entrypoint_test covers the real 3-second timing.
	main._process(0.05)
	_ok(_finish_run(main), "second actual Starter win")
	_ok(main.profile.data.coins == 50 and main.profile.mastery_xp("neutrophil") == 20 and main.profile.mastery_xp("eosinophil") == 0, "second run naturally reaches learn threshold, reserve class still earns zero")
	_ok(_press(main,"Đội hình") and _layout_fits(main.modal) and _click(main,"Details_neutrophil"), "open eligible role detail")
	_ok(_click(main,"MasteryAction") and main.profile.has_mastery("neutrophil") and main.profile.next_focus() == "" and main.profile.data.coins == 20, "actual learn spends 30 without auto-equipping")
	_ok(_click(main,"MasteryAction") and main.profile.next_focus() == "neutrophil" and main.battle.active_focus() == "", "actual equip queues technique but running battle is not mutated")
	main.replay_left = 0.0
	main._process(0.05)
	var status := main.find_child("MasteryStatus",true,false) as Label
	_ok(main.battle.active_focus() == "neutrophil" and main.profile.active_focus() == "neutrophil" and status != null and "Đang dùng: Có" in status.text, "next real run activates selected technique and updates live status")
	_ok(_press(main,"Quay lại đội hình") and _click(main,"Select_eosinophil") and main.modal_kind == "roster" and main.profile.data.coins == 5, "locked-class tap explicitly buys it without altering lineup")
	_ok(main.profile.roster() == first and main.draft_roster == first, "purchase cannot silently select a class")
	_ok(_click(main,"Select_eosinophil") and main.modal_kind == "replacement" and _layout_fits(main.modal), "available reserve opens clear, 44px replacement choices")
	_ok(_press(main,"×") and main.draft_roster == first and main.profile.roster() == first, "replacement can be canceled without changing a slot")
	_ok(_click(main,"Select_eosinophil") and _click(main,"Replace_neutrophil"), "one press replaces the selected outgoing slot")
	_ok(main.draft_roster == queued and main.profile.roster() == first and _actual_roster(main) == first and main.profile.next_focus() == "neutrophil", "draft only: actual team, persisted next team and focus stay unchanged before Save")
	_ok(_press(main,"Lưu đội hình") and main.modal_kind == "" and main.profile.roster() == queued and main.profile.next_focus() == "", "Save queues exactly three and clears removed class future focus")
	_ok(main.profile.active_roster() == first and main.battle.active_focus() == "neutrophil" and _actual_roster(main) == first, "saving never mutates in-flight actors or active focus")
	_ok(_press(main,"Đội hình"), "reopen lineup to compare live versus next")
	var live := main.find_child("ActiveLineup",true,false) as Label
	var next := main.find_child("QueuedLineup",true,false) as Label
	_ok(live != null and "Neutrophil" in live.text and next != null and "Eosinophil" in next.text and _layout_fits(main.modal), "roster visibly names distinct live and saved next teams")
	_ok(_press(main,"×") and _finish_run(main), "current fight continues to completion after saving")
	_ok(main.profile.mastery_xp("eosinophil") == 0, "queued soldier gains no XP from the old actual roster")
	main.replay_left = 0.0
	main._process(0.05)
	_ok(_actual_roster(main) == queued and main.profile.active_roster() == queued and main.battle.active_focus() == "", "automatic replay spawns exactly queued team with removed mastery inactive")
	print("WBC native mastery/swap entrypoint: %d/%d PASS" % [checks-failures,checks])
	root.remove_child(main)
	main.queue_free()
	quit(0 if failures == 0 else 1)
