extends SceneTree
## Ordered roster and optional boss intel through actual Main controls.
var checks := 0
var failures := 0
const DEFAULT := ["neutrophil","monocyte","lymphocyte"]
func _initialize() -> void:
	call_deferred("_run")
func ok(value: bool, note: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ",note)
func find_button(node: Node, caption: String) -> Button:
	if node is Button and node.text == caption: return node
	for child in node.get_children():
		var found := find_button(child,caption)
		if found: return found
	return null
func click(main, name: String) -> bool:
	var button := main.find_child(name,true,false) as Button
	if not button or button.disabled: return false
	button.pressed.emit()
	return true
func press(main, caption: String) -> bool:
	var button := find_button(main,caption)
	if not button or button.disabled: return false
	button.pressed.emit()
	return true
func advance(main, condition: Callable, cap := 16000) -> bool:
	for i in cap:
		if condition.call(): return true
		if main.rendered_phase == "perk":
			main.last_frame_usec -= 11000000
		main._process(.05)
	return condition.call()
func open_main():
	var main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(main)
	main.set_process(false)
	return main
func positions(main, lineup: Array) -> bool:
	var i := 0
	for actor in main.battle.snapshot().actors:
		if actor.side != "ally": continue
		if i >= 3 or actor.kind != lineup[i] or actor.pos.x != 100+80*i: return false
		i += 1
	return i == 3
func label_fits(label: Label, allowed: Rect2) -> bool:
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	return allowed.encloses(label.get_global_rect()) and font.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x <= label.size.x
func _run() -> void:
	for filename in ["wbc-profile-v1.0.json", "wbc-profile-v1.1.json", "wbc-profile-v1.json"]:
		if FileAccess.file_exists("user://"+filename): quit(1); return
	# Earned legacy entitlement fixture; existing mastery and one bench class,
	# no modification of a real player's journal.
	var fixture := {"schema":1,"rev":1,"coins":25,"rank":5,"cleared":40,"tier":2,"chosen_tier":1,"run":3,"run_tier":1,"paid_through":10,"class_mask":1,"perk_preset":"defense","wall":floori(Time.get_unix_time_from_system()),"carry":0,"roster":DEFAULT,"tier2_bonus_claimed":false,"chosen_stage":"stage02","run_stage":"stage02","stage2_tier":2,"stage2_bonus_mask":1,"mastery_xp":[20,20,20,0,0],"mastery_mask":1,"focus_next":"neutrophil","run_roster":DEFAULT,"run_focus":"neutrophil"}
	var file := FileAccess.open("user://wbc-profile-v1.1.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(fixture))
	file.close()
	seed(104)
	var main = open_main()
	ok(main.modal_kind == "home" and main.profile.max_tier("stage03") == 1,"earned fixture at Home")
	ok(click(main,"HomeStagePicker") and click(main,"Stage3"),"normal optional Stage03 preview")
	var rev: int = main.profile.data.rev
	var intel := main.find_child("StageIntel",true,false) as Button
	ok(intel != null,"optional boss intel control")
	if intel == null: quit(1); return
	ok(intel.size.y >= 44 and click(main,"StageIntel") and main.modal_kind == "stage_intel","explicit intel access")
	for id in ["acid_matron","phage_tyrant","spore_colossus"]:
		var box := main.find_child("Intel_"+id,true,false) as Control
		ok(box != null and box.get_child_count() == 1 and box.get_child(0).texture.atlas == main.field.sprites[id],"actual canonical atlas portrait: "+id)
	await process_frame
	var intel_panel: Panel = main.modal.get_child(main.modal.get_child_count()-1)
	var intel_fit := true
	for child in intel_panel.get_children():
		if child is Label:
			var fits := label_fits(child,intel_panel.get_global_rect())
			if not fits: printerr("Intel overflow: ",child.text," ",child.size)
			intel_fit = intel_fit and fits
	ok(intel_fit,"intel text and boss hint labels fit actual logical controls")
	ok(main.profile.data.rev == rev and main.profile.data.chosen_stage == "stage02" and main.battle == null,"intel is read-only; no choice or start")
	ok(click(main,"BackIntel") and main.modal_kind == "tier" and main.preview_stage == "stage03" and main.stage_picker_from_home,"intel Back retains home preview")
	ok(press(main,"×") and main.modal_kind == "home" and main.profile.data.chosen_stage == "stage02","home cancel has no stage selection")
	ok(click(main,"HomeStagePicker") and click(main,"Stage3") and click(main,"Tier1") and press(main,"Bắt đầu"),"normal single Start after explicit Stage03 choice")
	ok(positions(main,DEFAULT) and main.battle.active_focus() == "neutrophil","default authored start positions and focus unchanged")
	main._set_speed(); main._set_speed()
	ok(press(main,"Đội hình"),"open roster through existing footer")
	var slot := main.find_child("FormationSlot0",true,false) as Button
	ok(slot != null,"ordered roster controls present")
	if slot == null: quit(1); return
	await process_frame
	var layout_ok := true
	for i in 3:
		var b := main.find_child("FormationSlot%d"%i,true,false) as Button
		layout_ok = layout_ok and b.size.x >= 88 and b.size.y >= 48
		for child in b.get_children():
			if child is Label: layout_ok = layout_ok and label_fits(child,b.get_global_rect())
	for id in main.profile.CLASSES:
		var row := main.find_child("Select_"+id,true,false) as Button
		var detail := main.find_child("Details_"+id,true,false) as Button
		layout_ok = layout_ok and row.size.y >= 44 and detail.size.y >= 44 and not row.get_global_rect().intersects(detail.get_global_rect())
	var roster_panel: Panel = main.modal.get_child(main.modal.get_child_count()-1)
	var controls: Array[Button] = []
	for child in roster_panel.get_children():
		if child is Button: controls.append(child)
		if child is Label:
			var fits := label_fits(child,roster_panel.get_global_rect())
			if not fits: printerr("Roster label overflow: ",child.text," ",child.size)
			layout_ok = layout_ok and fits
	for i in controls.size():
		layout_ok = layout_ok and roster_panel.get_global_rect().encloses(controls[i].get_global_rect())
		for j in range(i+1,controls.size()):
			layout_ok = layout_ok and not controls[i].get_global_rect().intersects(controls[j].get_global_rect())
	ok(layout_ok,"three ordered slot tiles, labels and five retained class/detail touch rows fit without overlap")
	rev = int(main.profile.data.rev)
	ok(click(main,"FormationSlot0") and main.selected_formation_slot == 0,"first slot selects")
	var selected: Button = main.find_child("FormationSlot0",true,false)
	ok("Đang chọn" in selected.accessibility_name and selected.get_theme_stylebox("normal").bg_color == main.MINT and selected.get_child_count() == 4,"highlighted and check-marked tile has explicit accessible selected name")
	ok(click(main,"FormationSlot0") and main.selected_formation_slot == -1,"same-slot tap cancels pending selection")
	ok(click(main,"FormationSlot1") and press(main,"×") and main.selected_formation_slot == -1 and press(main,"Đội hình") and main.draft_roster == DEFAULT,"close clears selection and resets draft")
	ok(main.profile.data.rev == rev,"no write on highlight or close")
	# Six different orders including starter order, each subsequent one via a
	# single adjacent swap and original unchanged Save callback.
	var orders := [DEFAULT,["monocyte","neutrophil","lymphocyte"],["monocyte","lymphocyte","neutrophil"],["lymphocyte","monocyte","neutrophil"],["lymphocyte","neutrophil","monocyte"],["neutrophil","lymphocyte","monocyte"]]
	for i in range(1,6):
		var left := 0 if i%2 == 1 else 1
		rev = int(main.profile.data.rev)
		ok(click(main,"FormationSlot%d"%left) and click(main,"FormationSlot%d"%(left+1)) and main.draft_roster == orders[i] and main.selected_formation_slot == -1,"draft order %d"%i)
		ok(main.profile.data.rev == rev and main.profile.roster() == orders[i-1] and positions(main,DEFAULT),"draft order %d leaves receipt and current actors unchanged"%i)
		ok(click(main,"FormationSave") and main.profile.roster() == orders[i] and main.profile.active_roster() == DEFAULT and main.profile.next_focus() == "neutrophil" and main.profile.active_focus() == "neutrophil","order %d saved exactly once for next run, focus retained"%i)
		ok(press(main,"Đội hình"),"reopen roster order %d"%i)
	var queued: Array = orders[5]
	ok(click(main,"FormationSlot0") and click(main,"Details_neutrophil") and main.selected_formation_slot == -1 and press(main,"×") and main.draft_roster == queued,"details keep draft but clear pending slot")
	ok(click(main,"FormationSlot1") and click(main,"Select_eosinophil") and main.selected_formation_slot == -1 and click(main,"Replace_lymphocyte") and main.draft_roster.has("eosinophil"),"bench replacement clears pending without disabling existing swap")
	ok(press(main,"×") and press(main,"Đội hình") and main.draft_roster == queued and main.profile.roster() == queued,"close discards unsaved bench replacement")
	ok(click(main,"FormationSlot2") and advance(main,func(): return main.rendered_phase == "perk"),"real W3 auto-closes the pending formation panel")
	ok(main.modal_kind == "perk" and main.selected_formation_slot == -1 and main.profile.roster() == queued,"perk clears pending state but keeps queued order")
	main.last_frame_usec -= 11000000
	main._process(.05)
	ok(main.rendered_phase != "perk","automatic W3 choice unaffected")
	ok(press(main,"Ải") and click(main,"Stage2") and click(main,"StageIntel") and main.modal_kind == "stage_intel" and click(main,"BackIntel") and main.preview_stage == "stage02" and not main.stage_picker_from_home,"live stage preview and Back remain distinct, no selection")
	ok(main.profile.data.chosen_stage == "stage03" and press(main,"×"),"live intel never queues another stage")
	ok(advance(main,func(): return main.rendered_phase == "result") and main.battle.snapshot().result == "win" and main.latest_recap.tokens == 55,"Stage03 actual no-press clear pays exact 55 first clear")
	var finished_run: int = main.run_id
	main.last_frame_usec -= 3100000
	main._process(.05)
	ok(main.run_id == finished_run+1 and main.profile.active_roster() == queued and positions(main,queued) and main.battle.active_focus() == "neutrophil","automatic next run adopts saved order and retained focus")
	main.free()
	main = open_main()
	ok(main.modal_kind == "home" and main.profile.roster() == queued and main.profile.next_focus() == "neutrophil" and main.selected_formation_slot == -1,"cold journal restores exact chosen order, no pending UI state")
	ok(press(main,"Bắt đầu") and positions(main,queued),"cold one tap starts saved formation")
	main.free()
	print("WBC R04C formation: %d/%d PASS"%[checks-failures,checks])
	quit(0 if failures == 0 else 1)
