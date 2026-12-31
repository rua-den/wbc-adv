extends SceneTree
var failed := 0
func _initialize() -> void:
	call_deferred("_run")
func _check(ok: bool, desc: String) -> void:
	print("PASS: " if ok else "FAIL: ",desc)
	if not ok:
		failed += 1
func _run() -> void:
	var main = load("res://game/ui/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	var rounded := true
	for button: Button in main.footer + [main.speed_button]:
		var s = button.get_theme_stylebox("normal")
		rounded = rounded and s is StyleBoxFlat and s.corner_radius_top_left >= 10 and s.anti_aliasing and button.size.y >= 44
	_check(rounded,"navigation uses antialiased rounded, touch-sized buttons")
	_check(main.hp_bar is ProgressBar,"native round health track")
	_check(main.field.position == Vector2(0,70) and main.field.size == Vector2(360,440),"unchanged arena rectangle")
	_check(main.modal.get_child(main.modal.get_child_count()-1).get_theme_stylebox("panel").corner_radius_top_left >= 10,"rounded home modal")
	main._start_run()
	main._present(0.0)
	var snapshot: Dictionary = main.battle.snapshot()
	if main.hp_bar is ProgressBar:
		_check(is_equal_approx(main.hp_bar.value,float(snapshot.core_hp)/float(snapshot.core_max)),"HP reflects authoritative fraction")
	else:
		_check(false,"HP reflects authoritative fraction")
	_check(main.hp_label.text == "%d/%d" % [snapshot.core_hp,snapshot.core_max],"HP retains exact numeric label")
	if main.hp_bar is ProgressBar:
		# Presenter-only test: inject health into the real model fixture, not the live profile.
		main.battle._core_hp = 1
		main._present(0.0)
		_check(is_equal_approx(main.hp_bar.value,1.0/320.0) and main.hp_fill.bg_color == main.ROSE,"low HP warning uses exact fraction")
		main.battle._core_hp = 0
		main._present(0.0)
		_check(is_zero_approx(main.hp_bar.value) and main.hp_label.text == "0/320","zero HP no visible fill and exact value")
	_check(main.coin_label.get_rect().end.x <= 294,"wallet stays inside its pill")
	_check(main.hp_label.get_rect().end.y <= 70,"health labels stay out of arena")
	main._show_roster()
	_check(main.modal_kind == "roster","footer navigation still opens roster")
	root.remove_child(main)
	main.free()
	quit(1 if failed else 0)
