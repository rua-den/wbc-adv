extends SceneTree
## Real Main/receipt/signal route; isolated test profile. Defeat and IO-failure
## probes intentionally use a controlled model endpoint / invalid save path.
var checks := 0
var failed := 0
func _initialize() -> void:
	call_deferred("_run")
func ok(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(detail)
func advance(main, condition: Callable, limit := 9000) -> bool:
	for i in limit:
		if condition.call(): return true
		main._process(.05)
	return condition.call()
func open_main():
	var main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(main)
	main.set_process(false)
	return main
func _run() -> void:
	for filename in ["wbc-profile-v1.0.json", "wbc-profile-v1.1.json", "wbc-profile-v1.json"]:
		if FileAccess.file_exists("user://" + filename):
			push_error("Use an isolated XDG_DATA_HOME for recap QA.")
			quit(1)
			return
	seed(104)
	var main = open_main()
	var button := main.find_child("LatestRun",true,false) as Button
	ok(button != null,"optional recap control exists")
	if button == null:
		quit(1)
		return
	ok(not button.visible and main.latest_recap.is_empty(),"cold start has no stale recap")
	main._start_run()
	main._set_speed()
	main._set_speed()
	ok(not button.visible and main.latest_recap.is_empty(),"unfinished run has no report")
	ok(advance(main,func(): return int(main.profile.data.paid_through) == 1),"actual W1 clear")
	var receipts: int = main.profile.wave_reward(1,"stage01")
	ok(main.run_recap.paid_waves == 1 and main.run_recap.tokens == receipts,"tracks successful receipt")
	main._on_clear(1)
	ok(main.run_recap.paid_waves == 1 and main.run_recap.tokens == receipts,"duplicate receipt ignored")
	var offline: int = main.profile.collect_offline(int(main.profile.data.wall)+14400)
	ok(offline > 0 and main.profile.buy_rank(main._wall()),"offline collection and real purchase occur mid-run")
	ok(int(main.profile.data.rank) == 1 and main.run_recap.rank == 0,"rank captured before purchase")
	ok(advance(main,func(): return main.rendered_phase == "perk"),"actual W3 perk")
	main._pick_perk("bulwark")
	ok(advance(main,func(): return main.rendered_phase == "perk"),"actual W6 perk")
	main.last_frame_usec -= 9000000
	main._process(.05)
	ok(main.rendered_phase == "perk" and button.disabled,"recap cannot interfere before 10 visible seconds")
	main.last_frame_usec -= 1100000
	main._process(.05)
	ok(main.rendered_phase != "perk","real timeout chooses without recap interference")
	var original_roster: Array[String] = main.profile.active_roster()
	var queued_roster: Array[String] = ["neutrophil","monocyte","eosinophil"]
	ok(main.profile.buy_class("eosinophil",main._wall()) and main.profile.select_roster(queued_roster,main._wall()),"real purchase and queued lineup change during run")
	ok(advance(main,func(): return main.rendered_phase == "result"),"actual full clear")
	var final: Dictionary = main.battle.snapshot()
	var recap: Dictionary = main.latest_recap.duplicate(true)
	ok(recap.result == "win" and recap.final_wave == 10 and recap.paid_waves == 10 and recap.tokens == 25,"complete actual receipts include boss and exclude spend/offline")
	ok(recap.picked_perks == final.picked_perks and recap.picked_perks == ["bulwark","flow"] and recap.synergy_summary == final.synergy_summary,"actual manual/auto choices and real synergy counts")
	ok(recap.core_hp == final.core_hp and recap.core_max == final.core_max and recap.preset_start == "balanced","result health and start preset")
	ok(recap.roster == original_roster and recap.roster != queued_roster and recap.focus == "" and recap.rank == 0,"report retains started lineup, focus and rank after queued purchase")
	ok(button.visible and button.size.y >= 44 and button.size.x >= 44 and main.modal_kind == "" and main.replay_left == 3.0,"optional touch target; no automatic modal or replay delay")
	var header_rect := button.get_global_rect()
	ok(not header_rect.intersects(main.hp_bar.get_global_rect()) and not header_rect.intersects(main.hp_label.get_global_rect()) and not header_rect.intersects(main.wave_label.get_global_rect()) and not header_rect.intersects(main.speed_button.get_global_rect()),"recap hitbox does not intersect health, wave or speed")
	ok(main.stage_label.visible and main.stage_label.text == "Ải 01" and main.footer.all(func(b): return b.size == Vector2(104,48)),"stage stays readable and existing footer unchanged")
	button.pressed.emit()
	ok(main.modal_kind == "recap" and main.find_child("RecapTokens",true,false).text == "25 mảnh","real summary entry and exact amount")
	await process_frame
	var panel: Panel = main.modal.get_child(main.modal.get_child_count()-1)
	var layout_ok := true
	for child in panel.get_children():
		if child is Label:
			var font: Font = child.get_theme_font("font")
			var font_size: int = child.get_theme_font_size("font_size")
			var fits: bool = font.get_string_size(child.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x <= child.size.x and panel.get_global_rect().encloses(child.get_global_rect())
			if not fits:
				print("Overflow: ",child.text," | ",child.get_global_rect()," | width ",font.get_string_size(child.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size))
			layout_ok = layout_ok and fits
	ok(layout_ok,"actual recap label/font bounds fit the 320 logical panel")
	var previous_run: int = main.run_id
	main.last_frame_usec -= 3100000
	main._process(.05)
	ok(main.run_id == previous_run+1 and main.latest_recap == recap and main.modal_kind == "recap","replay proceeds with previous report visible")
	ok(main.profile.active_roster() == queued_roster and main.run_recap.roster == queued_roster,"new run uses queued lineup while old report retains prior order")
	ok(advance(main,func(): return int(main.profile.data.paid_through) == 1 and main.rendered_phase == "battle"),"next run W1 paid while recap open")
	var tick = main.battle.snapshot().battle_tick
	ok(main.latest_recap == recap and main.run_recap.paid_waves == 1,"old report immutable during current attempt")
	main._process(.05)
	ok(main.battle.snapshot().battle_tick > tick,"open recap does not halt combat")
	# Controlled defeat after an earned W1; use the real combat tick/result callback.
	main.battle._core_hp = 0
	main._process(.05)
	var loss: Dictionary = main.latest_recap.duplicate(true)
	ok(loss.result == "lose" and loss.final_wave == 2 and loss.paid_waves == 1 and loss.tokens == receipts and loss.core_hp == 0,"defeat distinguishes reached and credited waves")
	ok(main.modal_kind == "recap" and main.find_child("RecapTokens",true,false).text == "%d mảnh" % receipts,"open report replaced only after result")
	main.last_frame_usec -= 3100000
	main._process(.05)
	ok(advance(main,func(): return main.rendered_phase == "perk"),"later W3 auto-closes open recap")
	ok(main.modal_kind == "perk" and button.disabled and main.latest_recap == loss,"perk takes precedence and preserves report")
	main.queue_free()
	await process_frame
	main = open_main()
	button = main.find_child("LatestRun",true,false)
	ok(main.latest_recap.is_empty() and not button.visible,"cold reopen preserves profile but not session report")
	main._start_run()
	# Deny a real receipt write without changing the journal or prior saved bytes.
	main.profile.path = "user://nonexistent-recap-dir/never-writes"
	main._set_speed()
	main._set_speed()
	ok(advance(main,func(): return main.stopped),"failed journal receipt stops session")
	ok(main.run_recap.paid_waves == 0 and main.run_recap.tokens == 0 and main.latest_recap.is_empty(),"failed receipt creates no false paid report")
	main.free()
	print("WBC R04B recap: %d/%d PASS" % [checks-failed,checks])
	quit(0 if failed == 0 else 1)
