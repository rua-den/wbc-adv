extends Control
const ProfileModel = preload("res://game/profile/profile.gd")
const ArenaView = preload("res://game/ui/arena.gd")
const BattleModel = preload("res://game/combat/battle.gd")
const BattleData = preload("res://game/data/battle_data.gd")
const ROLE_NAMES := {"melee":"Cận chiến", "blocker":"Chống chịu", "ranged":"Tầm xa", "area":"Diện rộng", "support":"Hỗ trợ"}
const ROLE_SKILLS := {
	"melee": "Đòn áp sát vào một mục tiêu.",
	"blocker": "Địch trong 48 px ưu tiên đánh.\nNhận ít hơn 26% sát thương.",
	"ranged": "Bắn đạn từ xa vào mục tiêu.",
	"area": "Lan sang địch khác trong 43 px,\nvới 63% sát thương.",
	"support": "Mỗi 5s cấp 24 khiên cho đồng đội\nít HP trong 112 px; tối đa 36.",
}
const INK := Color("#101f30")
const PANEL := Color("#1b3042")
const EDGE := Color("#36546a")
const TEXT := Color("#eff6f8")
const SUB := Color("#acc4d5")
const MINT := Color("#9ae9cd")
const GOLD := Color("#ffda85")
const ROSE := Color("#ff9494")
const PRESET_NAMES := {"balanced": "Cân bằng", "attack": "Tấn công", "defense": "Phòng thủ"}
const SYNERGY_ORDER := ["attack", "defense", "balanced"]
const SYNERGY_NAMES := {"attack": "Liên kích", "defense": "Hộ vệ", "balanced": "Tiếp nhịp"}
const CLASS_NAMES := ["Neutrophil", "Monocyte", "Lymphocyte", "Eosinophil", "Basophil"]
var profile := ProfileModel.new()
var battle: Battle
var field: ArenaView
var wave_label: Label
var stage_label: Label
var coin_label: Label
var hp_label: Label
var hp_bar: ProgressBar
var hp_fill: StyleBoxFlat
var status_label: Label
var hint_label: Label
var synergy_label: Label
var synergy_icon: TextureRect
var ui_textures: Dictionary = {}
var shown_synergy: Dictionary = {}
var speed_button: Button
var footer: Array[Button] = []
var modal: Control
var modal_kind := ""
var perk_meter: ColorRect
var perk_timer: Label
var visibility_bridge: JavaScriptObject
var visibility_callback: JavaScriptObject
var visible_game := false
var skip_delta := false
var last_frame_usec := 0
var initialized := false
var native_paused := false
var stopped := false
var run_id := 0
var speed := 1
var run_tier := 1
var run_stage := "stage01"
var preview_stage := "stage01"
var stage_picker_from_home := false
var replay_left := -1.0
var rendered_phase := ""
var next_checkpoint := 0
var toast := ""
var toast_left := 0.0
var perk_labels := {}
var draft_roster: Array[String] = []
var selected_formation_slot := -1
var roster_rows: Array[Button] = []
var roster_actual: Label
var roster_queued: Label
var roster_focus_active: Label
var roster_focus_next: Label
var role_id := ""
var role_mastery_xp: Label
var role_mastery_status: Label
var role_mastery_action: Button
var wave_limit := 3
# Presentation-only bounded session data: one in-flight ledger, one completed recap.
# The profile owns all receipts and persistence; no extra save keys or writes.
var run_recap: Dictionary = {}
var latest_recap: Dictionary = {}
var recap_button: Button
var brand_label: Label

func _ready() -> void:
	# UI is rendered at display density; only ArenaView and atlas thumbnails use nearest.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_setup_ui()
	if ProjectSettings.has_setting("wbc/production/wave_limit"):
		wave_limit = clampi(int(ProjectSettings.get_setting("wbc/production/wave_limit")), 3, 10)
	if OS.has_feature("web"):
		visibility_bridge = JavaScriptBridge.get_interface("WBCSession")
		if visibility_bridge != null:
			visibility_callback = JavaScriptBridge.create_callback(_on_web_visibility)
			visibility_bridge.set_visibility_listener(visibility_callback)
	if not profile.open(_wall()):
		_stop(profile.io_error)
		return
	if not field.set_stage(String(profile.data.chosen_stage)):
		_stop("Thiếu hình ảnh của ải đã chọn.")
		return
	initialized = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_set_visible(_is_visible())
	_refresh_profile()
	if not stopped:
		_show_home()

func _exit_tree() -> void:
	if initialized and visible_game:
		profile.touch(_wall())
	if visibility_bridge != null:
		visibility_bridge.set_visibility_listener(null)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		native_paused = true
		if initialized and not OS.has_feature("web"):
			_set_visible(false)
	if what == NOTIFICATION_APPLICATION_RESUMED:
		native_paused = false
		if initialized and not OS.has_feature("web"):
			_set_visible(_is_visible())

func _wall() -> int:
	return floori(Time.get_unix_time_from_system())

func _on_web_visibility(args: Array) -> void:
	if initialized and not args.is_empty():
		_set_visible(not bool(args[0]) and _is_visible())

func _is_visible() -> bool:
	if OS.has_feature("web"):
		return visibility_bridge != null and bool(visibility_bridge.is_visible())
	return not native_paused and (DisplayServer.get_name() == "headless" or DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_MINIMIZED)

func _set_visible(now_visible: bool) -> void:
	if now_visible == visible_game:
		return
	visible_game = now_visible
	if stopped or not initialized:
		return
	var wall := _wall()
	if not now_visible:
		if not profile.touch(wall):
			_stop(profile.io_error)
		return
	var coins := profile.collect_offline(wall)
	if coins < 0:
		_stop(profile.io_error)
		return
	if coins > 0:
		_notice("+%d mảnh khi vắng mặt" % coins, 5.0)
	next_checkpoint = wall + 10
	skip_delta = true
	last_frame_usec = Time.get_ticks_usec()
	_refresh_profile()

func _process(raw_delta: float) -> void:
	if not initialized or stopped:
		return
	_set_visible(_is_visible())
	if not visible_game or stopped:
		return
	var frame_usec := Time.get_ticks_usec()
	var visible_elapsed := 0.0 if skip_delta else float(frame_usec - last_frame_usec) / 1000000.0
	last_frame_usec = frame_usec
	var delta := 0.0 if skip_delta else clampf(raw_delta, 0.0, 0.25)
	skip_delta = false
	var wall := _wall()
	if wall >= next_checkpoint:
		next_checkpoint = wall + 10
		if not profile.touch(wall):
			_stop(profile.io_error)
			return
	if toast_left > 0.0:
		toast_left = maxf(0.0, toast_left - delta)
	if battle == null:
		_update_hint()
		return
	if replay_left >= 0.0:
		replay_left -= visible_elapsed
		if replay_left <= 0.0:
			_start_run()
		else:
			_present(delta)
		return
	if rendered_phase == "perk":
		# A frame hitch spends real visible perk time but never fast-forwards the next wave.
		var remaining := float(battle.snapshot().get("perk_remaining", 0.0))
		battle.advance(minf(visible_elapsed, remaining))
	else:
		battle.advance(delta)
	if not stopped:
		_present(delta)

func _start_run() -> void:
	if not visible_game or stopped:
		return
	if modal_kind == "home":
		_close_modal()
	run_stage = String(profile.data.chosen_stage)
	stage_label.text = "Ải " + _stage_number(run_stage)
	run_tier = int(profile.data.chosen_tier)
	if not field.set_stage(run_stage):
		_stop("Không tải được hình ảnh của ải đã chọn.")
		return
	run_id = profile.begin_run(run_tier, _wall(), run_stage)
	if run_id == 0:
		_stop(profile.io_error)
		return
	replay_left = -1.0
	rendered_phase = ""
	field.reset_presentation()
	battle = BattleModel.new()
	battle.wave_limit = wave_limit
	battle.wave_cleared.connect(_on_clear)
	battle.run_finished.connect(_on_result)
	battle.battle_event.connect(_on_battle_event)
	perk_labels.clear()
	if not battle.start_run(run_tier, profile.active_roster(), int(profile.data.rank), randi(), run_stage, profile.active_focus()):
		_stop("Không thể bắt đầu trận với đội hình đã lưu.")
		return
	battle.set_perk_preset(String(profile.data.perk_preset))
	battle.set_speed(speed)
	run_recap = {"run_id": run_id, "stage_id": run_stage, "tier": run_tier,
		"roster": profile.active_roster().duplicate(), "focus": profile.active_focus(),
		"rank": int(profile.data.rank), "preset_start": String(profile.data.perk_preset),
		"paid_waves": 0, "tokens": 0}
	_present(0.0)
	if modal_kind == "recap":
		_show_recap() # Preserve last completed data; refresh actual/queued lineup only.
	if modal_kind == "tier":
		_render_tiers() # Keep the same preview while refreshing actual active/next identity.
	_refresh_mastery_panel()
	if run_id == 1:
		_notice("Tự đánh · Chạm để tập hợp · ×4 tăng tốc", 6.0)

func _on_clear(wave: int) -> void:
	var before_max := profile.max_tier(run_stage)
	var before_stage2 := profile.max_tier("stage02")
	var before_stage3 := profile.max_tier("stage03")
	var before_bonus := profile.first_clear_bonus_available(run_tier, run_stage)
	var reward := profile.credit_wave(run_id, wave, _wall())
	if reward < 0:
		_stop(profile.io_error)
		return
	if reward <= 0:
		return
	# A positive atomic receipt is the only source of reported income/waves.
	if int(run_recap.get("run_id", -1)) == run_id:
		run_recap.paid_waves += 1
		run_recap.tokens += reward
	var opened_tier := profile.max_tier(run_stage) > before_max
	var opened_stage3 := before_stage3 == 0 and profile.max_tier("stage03") == 1
	var opened_stage := (before_stage2 == 0 and profile.max_tier("stage02") == 1) or opened_stage3
	var claimed_bonus := before_bonus and not profile.first_clear_bonus_available(run_tier, run_stage)
	if opened_stage:
		_notice("+%d mảnh · Mở II và Ải %s" % [reward, "03" if opened_stage3 else "02"], 5.0)
	elif claimed_bonus and opened_tier:
		_notice("+%d · +10 lần đầu · Mở độ khó II" % reward, 5.0)
	elif claimed_bonus:
		_notice("+%d mảnh · gồm %d thưởng lần đầu" % [reward, ProfileModel.TIER2_FIRST_CLEAR_BONUS], 5.0)
	elif opened_tier:
		_notice("+%d mảnh · Mở độ khó II" % reward, 5.0)
	else:
		_notice("+%d mảnh %s" % [reward, "• thưởng Boss" if wave == 10 else "• hạ đợt %02d" % wave])
	_refresh_profile()
	if modal_kind == "tier" and (opened_stage or opened_tier or claimed_bonus):
		_render_tiers() # Only receipt-driven entitlement changes refresh the open panel.

func _on_result(won: bool) -> void:
	if stopped:
		return
	if not won:
		var selected_stage := String(profile.data.chosen_stage)
		var selected_tier := int(profile.data.chosen_tier)
		if not profile.backoff_defeat(run_id, _wall()):
			_stop(profile.io_error)
			return
		if selected_stage == run_stage and selected_tier == 2 and int(profile.data.chosen_tier) == 1:
			_notice("Thua: về I tại Ải " + _stage_number(run_stage), 4.0)
			if modal_kind == "tier":
				_render_tiers()
	replay_left = 3.0
	if int(run_recap.get("run_id", -1)) == run_id:
		var terminal := battle.snapshot()
		if terminal.phase == "result":
			run_recap.merge({"result": String(terminal.result), "final_wave": int(terminal.wave),
				"wave_limit": int(terminal.wave_limit), "core_hp": int(terminal.core_hp),
				"core_max": int(terminal.core_max), "picked_perks": terminal.picked_perks.duplicate(),
				"synergy_summary": terminal.get("synergy_summary", {}).duplicate(true)})
			latest_recap = run_recap
			run_recap = {}
			brand_label.hide()
			recap_button.show()
			if modal_kind == "recap":
				_show_recap() # No automatic opening; only replace an already-open report.

func _on_battle_event(event: Dictionary) -> void:
	field.observe_event(event)
	if String(event.get("type", "")) == "perk_selected":
		var id: String = event.get("id", "")
		if perk_labels.has(id):
			_notice("Đã nhận: " + String(perk_labels[id]), 3.0)

func _present(delta: float) -> void:
	var snap := battle.snapshot()
	field.present(snap, delta * float(speed))
	var phase := String(snap.get("phase", "battle"))
	var wave := int(snap.get("wave", 1))
	var hp := int(snap.get("core_hp", 0))
	var cap := int(snap.get("core_max", 1))
	wave_label.text = "%s  ·  %02d/%02d" % [_tier(run_tier), wave, wave_limit]
	hp_label.text = "%d/%d" % [hp, cap]
	hp_bar.value = clampf(float(hp) / float(maxi(1,cap)), 0.0, 1.0)
	var hp_tint := MINT if hp * 3 > cap else ROSE
	if hp_fill.bg_color != hp_tint:
		hp_fill.bg_color = hp_tint
	if phase != rendered_phase:
		rendered_phase = phase
		if phase == "perk":
			_close_modal()
			_show_perks(snap.get("perk_choices", []), snap.get("synergy_summary", {}))
			last_frame_usec = Time.get_ticks_usec()
		elif modal_kind == "perk":
			_close_modal()
		for item in footer:
			item.disabled = phase == "perk"
		speed_button.disabled = phase == "perk"
		recap_button.disabled = phase == "perk"
	if phase == "perk":
		var remaining := clampf(float(snap.get("perk_remaining", 0.0)), 0.0, 10.0)
		if is_instance_valid(perk_timer):
			perk_timer.text = "%d s" % ceili(remaining)
			perk_meter.size.x = 264.0 * remaining / 10.0
		status_label.text = "Chọn 1 trợ lực"
	elif phase == "result":
		var won := String(snap.get("result", "")) == "win"
		var next := int(profile.data.chosen_tier)
		status_label.text = "%s · %s/%s sau %d s" % ["Thắng" if won else "Thất thủ", _stage_number(String(profile.data.chosen_stage)), _tier(next), maxi(1, ceili(replay_left))]
	elif phase == "intermission":
		status_label.text = "Đợt tiếp theo đang tới"
	else:
		status_label.text = "Phòng thủ · Đợt %02d" % wave
	_update_synergy_summary(snap.get("synergy_summary", {}))
	_update_hint(float(snap.get("rally_cooldown", 0.0)))

func _rank_name(rank: int) -> String:
	return "II" if rank == 2 else "I"

func _synergy_text(summary: Dictionary) -> String:
	var entries := PackedStringArray()
	for family in SYNERGY_ORDER:
		var state: Dictionary = summary.get(family, {})
		var rank := int(state.get("rank", 0))
		if rank > 0:
			entries.append("%s %s: %d lần" % [SYNERGY_NAMES[family], _rank_name(rank), int(state.get("procs", 0))])
	return " · ".join(entries)

func _update_synergy_summary(summary: Dictionary) -> void:
	if summary == shown_synergy:
		return
	shown_synergy = summary.duplicate(true)
	var current := _synergy_text(summary)
	var has_synergy := not current.is_empty()
	synergy_label.text = current if has_synergy else ""
	if synergy_label.visible != has_synergy:
		synergy_label.visible = has_synergy
		synergy_icon.visible = has_synergy
		status_label.add_theme_font_size_override("font_size", 14 if has_synergy else 16)
		hint_label.add_theme_font_size_override("font_size", 12 if has_synergy else 13)
		_place(status_label, Rect2(14,512,332,20) if has_synergy else Rect2(14,514,332,27))
		_place(hint_label, Rect2(14,555,332,20) if has_synergy else Rect2(14,540,332,23))

func _notice(message: String, seconds: float = 3.0) -> void:
	toast = message
	toast_left = seconds
	_update_hint()

func _update_hint(cooldown: float = 0.0) -> void:
	if toast_left > 0.0:
		if hint_label.text != toast:
			hint_label.text = toast
		if hint_label.get_theme_color("font_color") != MINT:
			hint_label.add_theme_color_override("font_color", MINT)
		return
	if hint_label.get_theme_color("font_color") != SUB:
		hint_label.add_theme_color_override("font_color", SUB)
	if battle == null:
		hint_label.text = "Tế bào tự chiến đấu"
	elif rendered_phase == "perk":
		hint_label.text = "Không chọn thì tự nhận sau 10 s"
	elif rendered_phase == "result":
		hint_label.text = "Ải/độ khó đã chọn sẽ chạy tiếp"
	elif cooldown > 0.0:
		hint_label.text = "Tập hợp hồi sau %d s" % ceili(cooldown)
	else:
		hint_label.text = "Chạm sân để tập hợp tế bào"

func _set_speed() -> void:
	if stopped or rendered_phase == "perk":
		return
	speed = 1 if speed == 4 else speed * 2
	speed_button.text = "×%d" % speed
	if battle != null:
		battle.set_speed(speed)

func _field_input(event: InputEvent) -> void:
	if stopped or not visible_game or battle == null or modal != null or rendered_phase != "battle":
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if battle.rally(event.position):
			_notice("Điểm tập hợp đã đặt", 1.3)
		field.accept_event()

func _tier(id: int) -> String:
	return "I" if id == 1 else "II"

func _stage_number(stage_id: String) -> String:
	return "%02d" % (ProfileModel.STAGES.find(stage_id) + 1)

func _refresh_profile() -> void:
	if profile.data.is_empty():
		return
	coin_label.text = "%d" % int(profile.data.coins)
	coin_label.add_theme_font_size_override("font_size", 15 if coin_label.text.length() <= 4 else 11)
	coin_label.tooltip_text = coin_label.text + " mảnh"
	coin_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if battle == null:
		stage_label.text = "Ải " + _stage_number(String(profile.data.chosen_stage))
		wave_label.text = "%s  ·  —/%02d" % [_tier(int(profile.data.chosen_tier)), wave_limit]
	_refresh_mastery_panel()
	_update_hint()

func _setup_ui() -> void:
	_color(self, Rect2(0,0,360,640), INK)
	_color(self, Rect2(0,0,360,70), Color("#142638"))
	_surface(self, Rect2(8,4,344,62), Color("#1b3042"), Color("#29485d"), 13)
	recap_button = _button(self, "", Rect2(10,3,98,44), _show_recap)
	recap_button.name = "LatestRun"
	recap_button.tooltip_text = "Xem lượt trước trong phiên này"
	recap_button.accessibility_name = "Lượt trước"
	recap_button.accessibility_description = recap_button.tooltip_text
	_ui_icon(recap_button, "info", Rect2(5,6,14,14), MINT)
	_recap_label(recap_button, "Lượt trước", Rect2(23,3,71,20), 12, MINT)
	recap_button.hide()
	brand_label = _label(self, "WBC ADV", Rect2(16,6,94,23), 15, TEXT)
	_ui_icon(self, "stage", Rect2(16,29,14,14), SUB)
	stage_label = _label(self, "Ải 01", Rect2(34,28,77,16), 11, SUB)
	_surface(self, Rect2(111,9,99,34), Color("#223e50"), Color("#385f70"), 12)
	_ui_icon(self, "wave", Rect2(118,17,17,17), MINT)
	wave_label = _label(self, "I  ·  —/03", Rect2(136,8,69,36), 13, MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_surface(self, Rect2(215,9,79,34), Color("#332e37"), Color("#665540"), 12)
	_ui_icon(self, "token", Rect2(221,16,19,19), GOLD)
	coin_label = _label(self, "0", Rect2(242,8,45,36), 15, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	speed_button = _button(self, "×1", Rect2(302,5,44,44), _set_speed)
	speed_button.tooltip_text = "Tốc độ tự chiến đấu"
	hp_bar = ProgressBar.new()
	hp_bar.name = "CoreHealth"
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.min_value = 0.0
	hp_bar.max_value = 1.0
	hp_bar.step = 0.0
	hp_bar.value = 1.0
	hp_bar.show_percentage = false
	var track := _style(Color("#0c1a28"), Color.TRANSPARENT, 7)
	track.set_border_width_all(0)
	hp_fill = _style(MINT, Color.TRANSPARENT, 7)
	hp_fill.set_border_width_all(0)
	hp_bar.add_theme_stylebox_override("background", track)
	hp_bar.add_theme_stylebox_override("fill", hp_fill)
	_place(hp_bar, Rect2(36,50,304,12))
	add_child(hp_bar)
	_ui_icon(self, "heart", Rect2(15,47,18,18), MINT)
	hp_label = _label(self, "320/320", Rect2(36,47,304,18), 12, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	hp_label.add_theme_color_override("font_outline_color", INK)
	hp_label.add_theme_constant_override("outline_size", 4)
	hp_label.tooltip_text = "HP lõi"
	field = ArenaView.new()
	_place(field, Rect2(0,70,360,440))
	field.gui_input.connect(_field_input)
	add_child(field)
	_color(self, Rect2(0,510,360,130), Color("#142638"))
	_surface(self, Rect2(8,512,344,65), PANEL, Color("#304c61"), 14)
	status_label = _label(self, "Phòng tuyến của bạn", Rect2(14,514,332,27), 16, TEXT)
	hint_label = _label(self, "", Rect2(14,540,332,23), 13, SUB)
	synergy_icon = _ui_icon(self, "link", Rect2(14,535,16,16), GOLD)
	synergy_icon.hide()
	synergy_label = _label(self, "", Rect2(34,532,312,23), 12, GOLD)
	synergy_label.name = "SynergyStatus"
	synergy_label.tooltip_text = "Hiệp lực · số lần kích hoạt thật"
	synergy_label.hide()
	footer.append(_button(self, "Đội hình", Rect2(12,583,104,48), _show_roster))
	footer.append(_button(self, "Nâng cấp", Rect2(128,583,104,48), _show_upgrade))
	footer.append(_button(self, "Ải", Rect2(244,583,104,48), _show_tiers))
	for i in footer.size():
		_button_icon(footer[i], ["team","upgrade","stage"][i], MINT, 20, 13)

func _show_home() -> void:
	stage_picker_from_home = false
	var box := _open_modal("home", Rect2(28,96,304,386))
	var first := int(profile.data.run) == 0
	var chosen_stage := String(profile.data.chosen_stage)
	_ui_icon(box, "stage", Rect2(20,16,18,18), MINT)
	_label(box, "ẢI " + _stage_number(chosen_stage) + "  /  " + ("BẮT ĐẦU" if first else "TRỞ LẠI"), Rect2(44,14,150,22), 13, MINT)
	var picker := _button(box, "", Rect2(196,6,88,44), _show_home_tiers)
	picker.name = "HomeStagePicker"
	_label(picker, "ĐỘ KHÓ " + _tier(int(profile.data.chosen_tier)), Rect2(3,2,82,19), 10, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_label(picker, "Chọn ải", Rect2(3,21,82,19), 11, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_label(box, "RỪNG\nBẠCH HUYẾT" if chosen_stage == "stage03" else ("NGÃ BA\nMẠCH" if chosen_stage == "stage02" else "PHÒNG TUYẾN\nMẠCH MÁU"), Rect2(20,40,264,64), 24, TEXT)
	_surface(box, Rect2(20,112,264,30), INK, Color("#29485d"), 10)
	_ui_icon(box, "heart", Rect2(30,117,20,20), GOLD)
	_label(box, "%d đợt%s" % [wave_limit, " · Boss cuối" if wave_limit == 10 else ""], Rect2(57,114,217,26), 14, GOLD)
	# Keep a single Start tap, regardless of first or returning profile.
	# The three rows are informative; no tutorial overlay blocks actual play.
	_home_tip(box, "team", "Tự đánh · Chạm sân tập hợp", 155)
	_home_tip(box, "clock", "Tăng tốc ×1 / ×2 / ×4", 186)
	_home_tip(box, "auto", "10s tự chọn hiệp lực", 217)
	_label(box, "Tự chơi lại · Đổi ải ở nút Ải", Rect2(20,242,264,23), 13, SUB)
	_button_icon(_button(box, _preset_caption(), Rect2(20,263,264,44), func() -> void: _cycle_preset("home")), "auto", TEXT)
	_button_icon(_button(box, "Bắt đầu", Rect2(20,321,264,48), _start_run, true), "play", INK, 22)

func _home_tip(box: Control, marker: String, content: String, y: int) -> void:
	_surface(box, Rect2(20,y,34,25), Color("#243f50"), Color.TRANSPARENT, 9)
	_ui_icon(box, marker, Rect2(27,y+3,20,20), MINT)
	_label(box, content, Rect2(62,y,222,25), 12, TEXT)

func _perk_mechanism(option: Dictionary) -> String:
	var family := String(option.family)
	var rank := int(option.rank)
	var full := String(option.description)
	var mechanism := full.trim_prefix(String(option.base_description) + "\n")
	return mechanism.trim_prefix("%s %s: " % [SYNERGY_NAMES[family], _rank_name(rank)])

func _perk_row_value(parent: Control, icon: String, caption: String, at: Vector2, tint: Color, node_name: String) -> void:
	_ui_icon(parent, icon, Rect2(at,Vector2(17,17)), tint)
	var item := _label(parent, caption, Rect2(at + Vector2(21,-3),Vector2(104,23)), 12, tint)
	item.name = node_name

func _show_perks(options: Array, summary: Dictionary) -> void:
	var box := _open_modal("perk", Rect2(28,82,304,476))
	_ui_icon(box, "link", Rect2(20,18,22,22), MINT)
	_label(box, "HIỆP LỰC / CHỌN 1", Rect2(50,13,190,30), 16, MINT)
	perk_timer = _label(box, "10 s", Rect2(241,13,43,30), 16, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	perk_timer.name = "PerkTimer"
	_color(box, Rect2(20,49,264,4), EDGE)
	perk_meter = _color(box, Rect2(20,49,264,4), GOLD)
	perk_labels.clear()
	var current := _synergy_text(summary)
	_label(box, "Đang có: " + current if not current.is_empty() else "Hiệu lực đến hết lượt.", Rect2(20,54,264,21), 12, SUB)
	var preset := String(profile.data.perk_preset)
	for i in mini(3, options.size()):
		var option: Dictionary = options[i]
		var id := String(option.id)
		var title := String(option.label)
		var family := String(option.family)
		var rank := int(option.rank)
		var icon := String({"attack":"attack", "defense":"shield", "balanced":"clock"}[family])
		var bonus := int(option.bonus_percent)
		var heal := int(option.heal_percent)
		var auto_default := String(option.preset) == preset
		var foreground := INK if auto_default else TEXT
		var secondary := INK if auto_default else SUB
		perk_labels[id] = title
		var btn := _button(box, "", Rect2(20,77+i*122,264,116), func() -> void: _pick_perk(id), auto_default)
		btn.name = "Perk_" + id
		btn.tooltip_text = String(option.description)
		_ui_icon(btn, icon, Rect2(10,6,23,23), INK if auto_default else MINT)
		_label(btn, title, Rect2(40,4,132,26), 16, foreground)
		if auto_default:
			_ui_icon(btn, "auto", Rect2(163,8,14,14), INK)
			_label(btn, "TỰ CHỌN", Rect2(180,5,74,22), 10, INK, HORIZONTAL_ALIGNMENT_RIGHT)
		var action := "Nâng bậc" if rank == 2 else ("Mở thêm" if not current.is_empty() else "Mở")
		var rank_label := _label(btn, "%s · %s %s" % [action, SYNERGY_NAMES[family], _rank_name(rank)], Rect2(10,26,244,20), 13, INK if auto_default else MINT)
		rank_label.name = "PerkRank"
		var caption := "+%d%% ATK" % bonus if family == "attack" else ("−%d%% ST nhận" % bonus if family == "defense" else "−%d%% hồi đòn" % bonus)
		_perk_row_value(btn, icon, caption, Vector2(10,48), foreground, "PerkBonus")
		if heal > 0:
			_perk_row_value(btn, "heart", "+%d%% %s" % [heal, "lõi" if family == "defense" else "đội"], Vector2(138,48), foreground, "PerkHeal")
		var desc := _label(btn, "", Rect2(10,68,244,43), 12, secondary)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.text = _perk_mechanism(option)
		desc.name = "PerkEffect"
	_label(box, "Hết giờ: tự chọn thẻ sáng.", Rect2(20,449,264,23), 12, SUB)

func _preset_caption() -> String:
	return "Tự chọn: %s" % PRESET_NAMES.get(String(profile.data.perk_preset), "Cân bằng")

func _cycle_preset(restore: String) -> void:
	if not visible_game or stopped or rendered_phase == "perk":
		return
	var order: Array = ProfileModel.PRESETS
	var current := order.find(String(profile.data.perk_preset))
	var next := String(order[(current + 1) % order.size()])
	if not profile.set_preset(next, _wall()):
		_stop(profile.io_error)
		return
	if battle != null:
		battle.set_perk_preset(next)
	if restore == "home":
		_show_home()
	else:
		_show_tiers()

func _pick_perk(id: String) -> void:
	if visible_game and not stopped and battle != null and rendered_phase == "perk":
		battle.choose_perk(id)
		_present(0.0)

func _show_roster() -> void:
	if not _may_open():
		return
	draft_roster = profile.roster()
	_render_roster()

func _render_roster(pending_slot: int = -1) -> void:
	var box := _open_modal("roster", Rect2(20,6,320,628))
	selected_formation_slot = pending_slot
	_ui_icon(box, "team", Rect2(16,15,24,24), MINT)
	_label(box, "ĐỘI HÌNH", Rect2(47,12,162,30), 19, TEXT)
	_button(box, "×", Rect2(260,7,44,44), _close_modal)
	var dirty := draft_roster != profile.roster()
	_recap_label(box, "Chưa lưu · Áp dụng lượt sau" if dirty else "3/3 tế bào · Đổi cho lượt sau", Rect2(16,49,288,23), 13, GOLD if dirty else SUB)
	_ui_icon(box, "swap", Rect2(16,73,17,17), MINT)
	_recap_label(box, "Chạm hai ô · Đổi vị trí đầu mỗi đợt", Rect2(39,69,265,24), 12, SUB)
	for slot in draft_roster.size():
		var id := draft_roster[slot]
		var chosen := selected_formation_slot == slot
		var title: String = ["Trái","Giữa","Phải"][slot]
		var tile := _button(box, "", Rect2(16+98*slot,94,92,60), func() -> void: _tap_formation_slot(slot), chosen)
		tile.name = "FormationSlot%d" % slot
		tile.accessibility_name = "%s: %s%s" % [title, _focus_name(id), " · Đang chọn" if chosen else ""]
		tile.tooltip_text = "Chạm để hủy chọn" if chosen else "Chọn vị trí " + title
		var fg := INK if chosen else TEXT
		_recap_label(tile,title,Rect2(3,1,86,18),12,fg,HORIZONTAL_ALIGNMENT_CENTER)
		if chosen:
			_ui_icon(tile,"check",Rect2(72,5,15,15),INK)
		var portrait := Control.new()
		_place(portrait,Rect2(34,19,24,24))
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(portrait)
		field.icon(id,portrait)
		_recap_label(tile,_focus_name(id),Rect2(2,43,88,17),11,fg,HORIZONTAL_ALIGNMENT_CENTER)
	_ui_icon(box, "info", Rect2(16,160,16,16), MINT)
	_recap_label(box, "Kỹ năng & Tinh thông", Rect2(38,157,266,22), 12, SUB)
	for i in CLASS_NAMES.size():
		var id: String = ProfileModel.CLASSES[i]
		var info: Dictionary = BattleData.ALLIES[id]
		var is_locked := not profile.is_class_unlocked(id)
		var cost := int(ProfileModel.CLASS_COSTS[i])
		var is_selected := id in draft_roster
		var row := _button(box, "", Rect2(16,182 + i * 54,236,50), func() -> void: _toggle_class(id), is_selected)
		row.name = "Select_" + id
		row.accessibility_name = CLASS_NAMES[i]
		roster_rows.append(row)
		var image_box := Control.new()
		_place(image_box, Rect2(7,7,36,36))
		image_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(image_box)
		field.icon(id, image_box)
		_recap_label(row, CLASS_NAMES[i], Rect2(49,1,121,24), 14, INK if is_selected else TEXT)
		var role := String(ROLE_NAMES[info.role])
		_recap_label(row, role, Rect2(49,25,116,22), 12, INK if is_selected else SUB)
		if is_locked:
			_ui_icon(row, "lock", Rect2(174,16,17,17), GOLD)
			_recap_label(row, str(cost), Rect2(194,7,22,35), 12, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
			_ui_icon(row, "token", Rect2(216,16,14,14), GOLD)
			row.tooltip_text = "Mở " + CLASS_NAMES[i] + " · %d mảnh" % cost
		elif is_selected:
			_ui_icon(row, "check", Rect2(200,13,24,24), INK)
			row.tooltip_text = "Đã chọn " + CLASS_NAMES[i]
		else:
			_ui_icon(row, "swap", Rect2(174,15,20,20), MINT)
			_recap_label(row, "Đổi", Rect2(196,7,34,35), 12, MINT)
			row.tooltip_text = "Đổi vào đội lượt sau"
		var detail_btn := _button(box, "", Rect2(260,183 + i * 54,44,48), func() -> void: _show_role(id))
		detail_btn.name = "Details_" + id
		_ui_icon(detail_btn, "info", Rect2(10,12,24,24), TEXT)
		detail_btn.tooltip_text = "Kỹ năng và chỉ số " + CLASS_NAMES[i]
		detail_btn.accessibility_name = detail_btn.tooltip_text
	_surface(box, Rect2(16,454,288,96), INK, EDGE, 12)
	roster_actual = _recap_label(box, "", Rect2(20,458,280,20), 11, TEXT)
	roster_actual.name = "ActiveLineup"
	roster_queued = _recap_label(box, "", Rect2(20,480,280,20), 11, TEXT)
	roster_queued.name = "QueuedLineup"
	roster_focus_active = _recap_label(box, "", Rect2(20,503,280,20), 12, SUB)
	roster_focus_active.name = "ActiveFocus"
	roster_focus_next = _recap_label(box, "", Rect2(20,524,280,20), 12, MINT)
	roster_focus_next.name = "NextFocus"
	_refresh_mastery_panel()
	var apply := _button(box, "Lưu đội hình", Rect2(16,560,288,48), _save_roster, true)
	apply.name = "FormationSave"
	_button_icon(apply, "check", INK)
	apply.disabled = not dirty

func _tap_formation_slot(slot: int) -> void:
	if not _may_open() or modal_kind != "roster" or slot < 0 or slot >= draft_roster.size():
		return
	var previous := find_child("FormationSlot%d" % slot,true,false) as Button
	var restore_focus := previous != null and previous.has_focus()
	if selected_formation_slot < 0:
		_render_roster(slot)
	else:
		if selected_formation_slot != slot:
			var from := selected_formation_slot
			var prior := draft_roster[from]
			draft_roster[from] = draft_roster[slot]
			draft_roster[slot] = prior
		# Same slot cancels selection; a different slot swaps only the ordered draft.
		_render_roster()
	if restore_focus:
		(find_child("FormationSlot%d" % slot,true,false) as Button).grab_focus()

func _show_role(id: String) -> void:
	if not _may_open() or modal_kind != "roster":
		return
	var info: Dictionary = BattleData.ALLIES[id]
	var role := String(info.role)
	var index := ProfileModel.CLASSES.find(id)
	var box := _open_modal("role", Rect2(28,18,304,604))
	role_id = id
	_ui_icon(box, "info", Rect2(16,14,20,20), MINT)
	_label(box, "CHI TIẾT TẾ BÀO", Rect2(43,11,188,26), 13, MINT)
	_button(box, "×", Rect2(244,7,44,44), _render_roster)
	var portrait_box := Control.new()
	_place(portrait_box, Rect2(16,50,72,72))
	portrait_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(portrait_box)
	field.icon(id, portrait_box)
	_label(box, CLASS_NAMES[index], Rect2(100,55,188,30), 20, TEXT)
	_label(box, String(ROLE_NAMES[role]), Rect2(100,87,188,26), 14, GOLD)
	_label(box, "KỸ NĂNG", Rect2(16,132,272,22), 12, MINT)
	_label(box, String(ROLE_SKILLS[role]), Rect2(16,155,272,48), 13, TEXT)
	_stat_card(box, "heart", "HP gốc", str(info.hp), Vector2(16,214))
	_stat_card(box, "attack", "ATK gốc", str(info.damage), Vector2(156,214))
	_stat_card(box, "clock", "Hồi đòn", "%.2f s" % (float(info.interval) / float(BattleModel.TICKS_PER_SECOND)), Vector2(16,266))
	_stat_card(box, "range", "Tầm đánh", "%d px" % int(info.range), Vector2(156,266))
	var technique: Dictionary = BattleData.MASTERY_TECHNIQUES[id]
	_surface(box, Rect2(16,322,272,153), INK, EDGE, 12)
	_ui_icon(box, "link", Rect2(26,330,18,18), MINT)
	_label(box, "Tinh thông", Rect2(50,329,116,22), 14, MINT)
	_ui_icon(box, "xp", Rect2(174,331,16,16), GOLD)
	role_mastery_xp = _label(box, "", Rect2(193,329,85,22), 12, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	role_mastery_xp.name = "MasteryXp"
	_label(box, String(technique.label), Rect2(26,353,252,22), 15, TEXT)
	var description := _label(box, "", Rect2(26,376,252,37), 13, SUB)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.text = String(technique.description)
	description.name = "MasteryEffect"
	role_mastery_status = _label(box, "", Rect2(26,416,252,23), 11, MINT)
	role_mastery_status.name = "MasteryStatus"
	_label(box, "1 kỹ thuật · Hiệu lực lượt sau", Rect2(26,440,252,23), 12, SUB)
	role_mastery_action = _button(box, "", Rect2(16,482,272,46), func() -> void: _mastery_action(id), true)
	role_mastery_action.name = "MasteryAction"
	_button_icon(role_mastery_action, "link", INK)
	_button_icon(_button(box, "Quay lại đội hình", Rect2(16,546,272,44), _render_roster), "team", TEXT)
	_refresh_mastery_panel()

func _focus_name(id: String) -> String:
	var index := ProfileModel.CLASSES.find(id)
	return "Không có" if index < 0 else CLASS_NAMES[index]

func _lineup_names(ids: Array[String]) -> String:
	var labels := PackedStringArray()
	for id in ids:
		labels.append(_focus_name(id))
	return "Chưa bắt đầu" if labels.is_empty() else " · ".join(labels)

func _refresh_mastery_panel() -> void:
	if modal_kind == "roster":
		var coins := int(profile.data.coins)
		for i in roster_rows.size():
			roster_rows[i].disabled = not profile.is_class_unlocked(ProfileModel.CLASSES[i]) and coins < int(ProfileModel.CLASS_COSTS[i])
		var active := profile.active_focus() if battle != null else ""
		roster_actual.text = "Đang chơi:  " + _lineup_names(profile.active_roster() if battle != null else [])
		roster_queued.text = "Lượt sau:  " + _lineup_names(profile.roster())
		roster_focus_active.text = "Tinh thông đang dùng:  " + _focus_name(active)
		roster_focus_next.text = "Tinh thông lượt sau:  " + _focus_name(profile.next_focus())
	if modal_kind != "role":
		return
	var xp := profile.mastery_xp(role_id)
	var required := BattleData.MASTERY_XP_REQUIRED
	var cost := BattleData.MASTERY_COST
	var learned := profile.has_mastery(role_id)
	var pending := profile.next_focus() == role_id
	var live := battle != null and profile.active_focus() == role_id
	var unlocked := profile.is_class_unlocked(role_id)
	role_mastery_xp.text = "%d/%d XP" % [xp, required]
	if not unlocked:
		role_mastery_status.text = "Cần mở tế bào để nhận XP"
	elif learned:
		role_mastery_status.text = "Đã học  ·  Đang dùng: %s  ·  Lượt sau: %s" % ["Có" if live else "Không", "Có" if pending else "Không"]
	elif xp < required:
		role_mastery_status.text = "+1 XP mỗi đợt thắng khi có trong đội"
	elif int(profile.data.coins) < cost:
		role_mastery_status.text = "Cần %d mảnh · Bạn có %d" % [cost, int(profile.data.coins)]
	else:
		role_mastery_status.text = "Đủ XP · Học xong mới chọn dùng"
	if not learned:
		role_mastery_action.text = "Học · %d mảnh" % cost
		role_mastery_action.disabled = not unlocked or xp < required or int(profile.data.coins) < cost
	elif role_id not in profile.roster():
		role_mastery_action.text = "Cần lưu vào đội hình"
		role_mastery_action.disabled = true
	else:
		role_mastery_action.text = "Bỏ chọn lượt sau" if pending else "Chọn cho lượt sau"
		role_mastery_action.disabled = false

func _mastery_action(id: String) -> void:
	if not _may_open() or modal_kind != "role" or id != role_id:
		return
	var learned := profile.has_mastery(id)
	var focus := "" if profile.next_focus() == id else id
	var ok := profile.select_focus(focus, _wall()) if learned else profile.buy_mastery(id, _wall())
	if ok:
		_refresh_profile()
	elif not profile.io_error.is_empty():
		_stop(profile.io_error)

func _stat_card(box: Control, icon: String, title: String, value: String, at: Vector2) -> void:
	_surface(box, Rect2(at,Vector2(132,45)), INK, EDGE, 10)
	_ui_icon(box, icon, Rect2(at+Vector2(9,11),Vector2(23,23)), MINT)
	_label(box, title, Rect2(at + Vector2(40,2),Vector2(84,18)), 11, SUB)
	_label(box, value, Rect2(at + Vector2(40,19),Vector2(84,24)), 16, MINT)

func _toggle_class(id: String) -> void:
	if not _may_open() or modal_kind != "roster":
		return
	if id in draft_roster:
		_show_role(id)
		return
	if not profile.is_class_unlocked(id):
		if not profile.buy_class(id, _wall()):
			if not profile.io_error.is_empty():
				_stop(profile.io_error)
			return
		_refresh_profile()
		_notice("Đã mở %s; đội hình vẫn chưa đổi" % _focus_name(id))
		_render_roster()
		return
	_show_replacement(id)

func _show_replacement(incoming: String) -> void:
	if not _may_open() or modal_kind != "roster" or incoming in draft_roster or not profile.is_class_unlocked(incoming):
		return
	var box := _open_modal("replacement", Rect2(28,141,304,358))
	_label(box, "Đổi %s với ai?" % _focus_name(incoming), Rect2(16,11,224,32), 17, TEXT)
	_button(box, "×", Rect2(244,7,44,44), _render_roster)
	_ui_icon(box, "swap", Rect2(16,58,20,20), MINT)
	_label(box, "Chọn tế bào thay thế", Rect2(43,55,245,25), 13, SUB)
	for slot in draft_roster.size():
		var outgoing := draft_roster[slot]
		var button := _button(box, "", Rect2(16,91 + slot * 65,272,55), func() -> void: _replace_slot(incoming, outgoing))
		button.name = "Replace_" + outgoing
		var portrait := Control.new()
		_place(portrait, Rect2(8,8,36,36))
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(portrait)
		field.icon(outgoing, portrait)
		_label(button, _focus_name(outgoing), Rect2(52,2,194,48), 16, TEXT)
	_label(box, "Lưu để áp dụng lượt sau.", Rect2(16,289,272,22), 13, MINT)
	_label(box, "Trận này không đổi.", Rect2(16,317,272,22), 12, SUB)

func _replace_slot(incoming: String, outgoing: String) -> void:
	if not _may_open() or modal_kind != "replacement" or incoming in draft_roster or not profile.is_class_unlocked(incoming):
		return
	var slot := draft_roster.find(outgoing)
	if slot < 0:
		return
	draft_roster[slot] = incoming
	_render_roster()

func _save_roster() -> void:
	if not _may_open() or modal_kind != "roster" or draft_roster == profile.roster():
		return
	var before_focus := profile.next_focus()
	if profile.select_roster(draft_roster, _wall()):
		_close_modal()
		_notice("Lượt sau bỏ Tinh thông đã chọn" if not before_focus.is_empty() and profile.next_focus().is_empty() else "Đã lưu đội hình cho lượt sau")
	elif not profile.io_error.is_empty():
		_stop(profile.io_error)

func _recap_pick(id: String) -> String:
	for wave in [3, 6]:
		for option in BattleData.PERKS[wave]:
			if String(option.id) == id:
				return String(option.label)
	return "—"

# Labels are fitted after attachment so the parent/root actual font, not the
# detached default minimum size, determines the bounded text region.
func _recap_label(box: Control, value: String, rect: Rect2, size_px: int, tint: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := _label(box,value,rect,size_px,tint,align)
	label.clip_text = true
	_place(label,rect)
	return label

func _recap_metric(box: Control, icon: String, caption: String, value: String, x: int, tint: Color) -> Label:
	_surface(box, Rect2(x,104,92,61), INK, EDGE, 10)
	_ui_icon(box, icon, Rect2(x+6,112,16,16), tint)
	_recap_label(box, caption, Rect2(x+24,106,66,25), 11, SUB)
	return _recap_label(box, value, Rect2(x+3,130,86,27), 14, tint, HORIZONTAL_ALIGNMENT_CENTER)

func _show_recap() -> void:
	if not _may_open() or latest_recap.is_empty():
		return
	var report := latest_recap
	var box := _open_modal("recap", Rect2(20,99,320,442))
	_ui_icon(box, "info", Rect2(16,15,24,24), MINT)
	_recap_label(box, "LƯỢT TRƯỚC", Rect2(48,12,204,30), 18, TEXT)
	_button(box, "×", Rect2(260,7,44,44), _close_modal)
	var won := String(report.result) == "win"
	var tone := MINT if won else ROSE
	_recap_label(box, "%s · Ải %s/%s" % ["Thắng" if won else "Thất thủ", _stage_number(report.stage_id), _tier(report.tier)], Rect2(16,48,288,27), 19, tone)
	_recap_label(box, "Đợt đã tới: %02d/%02d" % [report.final_wave, report.wave_limit], Rect2(16,77,288,24), 12, SUB)
	_recap_metric(box, "wave", "Đã thưởng", "%d/%d" % [report.paid_waves, report.wave_limit], 16, MINT)
	_recap_metric(box, "heart", "HP lõi", "%d/%d" % [report.core_hp,report.core_max], 114, TEXT)
	var earned := _recap_metric(box, "token", "Đã nhận", "%d mảnh" % report.tokens, 212, GOLD)
	earned.name = "RecapTokens"
	_recap_label(box, "Đội hình lượt trước", Rect2(16,172,288,22), 13, SUB)
	for i in report.roster.size():
		var id: String = report.roster[i]
		var x: int = 16 + 98*i
		var portrait := Control.new()
		_place(portrait, Rect2(x,194,29,29))
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(portrait)
		field.icon(id,portrait)
		_recap_label(box,_focus_name(id),Rect2(x,223,92,18),11,TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	_recap_label(box, "ATK +%d%%  ·  Tinh thông: %s" % [int(report.rank)*4, _focus_name(report.focus)], Rect2(16,245,288,20), 12, SUB)
	_recap_label(box, "Tự chọn đầu lượt: " + String(PRESET_NAMES[report.preset_start]), Rect2(16,266,288,20), 12, SUB)
	var picks: Array = report.picked_perks
	var first := _recap_pick(String(picks[0])) if picks.size() > 0 else "—"
	var second := _recap_pick(String(picks[1])) if picks.size() > 1 else "—"
	_recap_label(box, "W3: %s  ·  W6: %s" % [first,second], Rect2(16,290,288,22), 13, TEXT)
	var proc_text := _synergy_text(report.synergy_summary)
	_ui_icon(box, "link", Rect2(16,313,16,16), GOLD)
	_recap_label(box, proc_text if not proc_text.is_empty() else "Chưa có hiệp lực", Rect2(36,306,268,32), 11, GOLD)
	_recap_label(box, "Đội hiện tại: " + _lineup_names(profile.active_roster()), Rect2(16,337,288,20), 11, TEXT)
	_recap_label(box, "Lượt sau: " + _lineup_names(profile.roster()), Rect2(16,359,288,20), 11, SUB)
	_recap_label(box, "Chỉ trong phiên này · Không tính mảnh offline", Rect2(16,385,288,23), 11, SUB)
	_recap_label(box, "Trận vẫn tự chạy", Rect2(16,408,288,22), 12, MINT)

func _show_upgrade() -> void:
	if not _may_open():
		return
	var box := _open_modal("upgrade", Rect2(28,181,304,252))
	_ui_icon(box, "upgrade", Rect2(20,17,24,24), MINT)
	_label(box, "NÂNG CẤP", Rect2(52,13,158,32), 19, TEXT)
	_button(box, "×", Rect2(244,7,44,44), _close_modal)
	var rank := int(profile.data.rank)
	_ui_icon(box, "attack", Rect2(20,70,28,28), MINT)
	_label(box, "ATK  %d/5   ·   +%d%%" % [rank, rank * 4], Rect2(56,61,228,39), 23, MINT)
	_label(box, "+4% mỗi bậc · Lượt sau", Rect2(20,108,264,24), 13, SUB)
	_ui_icon(box, "token", Rect2(20,143,20,20), GOLD)
	_label(box, "%d mảnh" % int(profile.data.coins), Rect2(47,139,237,25), 14, GOLD)
	var maxed := rank >= ProfileModel.COSTS.size()
	var cost := 0 if maxed else int(ProfileModel.COSTS[rank])
	var btn := _button(box, "Đã tối đa" if maxed else "Nâng cấp   ·   %d mảnh" % cost, Rect2(20,181,264,48), _buy_upgrade, true)
	_button_icon(btn, "upgrade", INK)
	btn.disabled = maxed or int(profile.data.coins) < cost

func _buy_upgrade() -> void:
	if not _may_open():
		return
	if profile.buy_rank(_wall()):
		_refresh_profile()
		_show_upgrade()
		_notice("ATK mới áp dụng từ lượt sau")
	elif not profile.io_error.is_empty():
		_stop(profile.io_error)

func _show_home_tiers() -> void:
	if not visible_game or stopped or modal_kind != "home":
		return
	stage_picker_from_home = true
	preview_stage = String(profile.data.chosen_stage)
	_render_tiers()

func _close_stage_picker() -> void:
	if stage_picker_from_home:
		_show_home()
	else:
		_close_modal()

func _show_tiers() -> void:
	if not _may_open():
		return
	if modal_kind != "tier":
		stage_picker_from_home = false
		preview_stage = String(profile.data.chosen_stage)
	_render_tiers()

func _preview_stage(stage_id: String) -> void:
	if not _may_open() or modal_kind != "tier":
		return
	preview_stage = stage_id
	_render_tiers()

func _render_tiers() -> void:
	var box := _open_modal("tier", Rect2(20,16,320,608))
	_ui_icon(box, "stage", Rect2(16,17,23,23), MINT)
	_label(box, "ẢI / LƯỢT SAU", Rect2(47,13,205,31), 18, TEXT)
	_button(box, "×", Rect2(260,7,44,44), _close_stage_picker)
	for i in ProfileModel.STAGES.size():
		var stage_id: String = ProfileModel.STAGES[i]
		var stage_def: Dictionary = BattleData.resolve_stage(stage_id)
		var viewing := preview_stage == stage_id
		var card := _button(box, "", Rect2(16+i*98,56,92,68), func() -> void: _preview_stage(stage_id), viewing)
		card.name = "Stage%d" % (i+1)
		var preview := TextureRect.new()
		if ResourceLoader.exists(String(stage_def.arena_path)):
			preview.texture = load(String(stage_def.arena_path))
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(preview,Rect2(5,6,26,37))
		card.add_child(preview)
		var fg := INK if viewing else TEXT
		var sub := INK if viewing else SUB
		_label(card, "Ải " + _stage_number(stage_id), Rect2(33,5,55,24), 14, fg)
		var available := profile.max_tier(stage_id) > 0
		var name_short: String = ["Mạch máu","Ngã ba","Bạch huyết"][i]
		_label(card, name_short if available else "Đang khóa", Rect2(5,45,82,20), 10, sub)
		var chosen := String(profile.data.chosen_stage) == stage_id
		if chosen:
			_color(card, Rect2(35,38,42,3), MINT.darkened(.25) if viewing else MINT)
	var definition: Dictionary = BattleData.resolve_stage(preview_stage)
	_label(box, "Ải %s · %s" % [_stage_number(preview_stage), String(definition.name)], Rect2(16,128,288,23), 14, GOLD)
	var current := "—" if battle == null else _stage_number(run_stage) + "/" + _tier(run_tier)
	var future := _stage_number(String(profile.data.chosen_stage)) + "/" + _tier(int(profile.data.chosen_tier))
	_label(box, "Đang chơi: %s  ·  Lượt sau: %s" % [current,future], Rect2(16,154,288,22), 13, MINT)
	for i in 2:
		var tier := i + 1
		var stage_id := preview_stage
		var selected := stage_id == String(profile.data.chosen_stage) and tier == int(profile.data.chosen_tier)
		var unlocked := tier <= profile.max_tier(stage_id)
		var row := _button(box, "", Rect2(16,180 + i*112,288,106), func() -> void: _select_stage_tier(stage_id,tier), selected)
		row.name = "Tier%d" % tier
		row.disabled = not unlocked
		var fg := INK if selected else TEXT
		var secondary := INK if selected else SUB
		var reward_color := INK if selected else GOLD
		_label(row, "ĐỘ KHÓ " + _tier(tier), Rect2(12,7,150,25), 16, fg)
		var mark := "Lượt sau" if selected else ("Đã mở" if unlocked else "Chưa mở")
		_label(row, mark, Rect2(174,7,102,25), 12, fg, HORIZONTAL_ALIGNMENT_RIGHT)
		var clear_reward := profile.tier_clear_reward(tier, stage_id)
		var wave_reward := profile.wave_reward(tier, stage_id)
		_ui_icon(row, "token", Rect2(12,39,18,18), secondary)
		_label(row, "%d/đợt · Boss +%d" % [wave_reward, ProfileModel.BOSS_REWARD], Rect2(36,35,240,24), 13, secondary)
		_ui_icon(row, "check", Rect2(12,61,18,18), reward_color)
		_label(row, "10 đợt: %d mảnh" % clear_reward, Rect2(36,59,240,23), 15, reward_color)
		if profile.first_clear_bonus_available(tier, stage_id):
			_label(row, "+%d mảnh lần đầu từ V0.2" % ProfileModel.TIER2_FIRST_CLEAR_BONUS, Rect2(12,81,264,19), 12, reward_color)
		else:
			var note := "Đã nhận thưởng lần đầu"
			if stage_id == "stage01" and tier == 1:
				note = "Mở II và Ải 02 khi thắng" if profile.max_tier("stage02") == 0 else "Đã mở II và Ải 02"
			_label(row, note, Rect2(12,81,264,19), 12, secondary)
	var previous := "02" if preview_stage == "stage03" else "01"
	var gate := ("Mở bằng chiến thắng Ải %s/I" % previous) if profile.max_tier(preview_stage) == 0 else "Độ khó II mở khi thắng độ khó I"
	_label(box, gate, Rect2(16,404,288,22), 12, SUB)
	_button_icon(_button(box, _preset_caption(), Rect2(16,430,288,44), func() -> void: _cycle_preset("tier")), "auto", TEXT)
	_ui_icon(box, "swap", Rect2(16,484,17,17), SUB)
	_label(box, "Đổi ải từ lượt sau", Rect2(39,482,265,22), 13, SUB)
	_ui_icon(box, "shield", Rect2(16,508,17,17), SUB)
	_label(box, "Thua II về I nếu cùng ải đã chọn", Rect2(39,506,265,22), 12, SUB)
	_ui_icon(box, "clock", Rect2(16,533,15,15), SUB)
	_label(box, "Sau W1: 1 mảnh/10p · tối đa 4h", Rect2(39,532,265,19), 11, SUB)
	var intel := _button(box,"Boss Ải 03",Rect2(16,556,288,44),_show_stage_intel)
	intel.name = "StageIntel"
	_button_icon(intel,"info",MINT)

func _show_stage_intel() -> void:
	if not _may_open() or modal_kind != "tier":
		return
	# Do not mutate either current or future stage, tier, roster or the existing
	# picker preview/from-home flags. Back rebuilds that same picker.
	var box := _open_modal("stage_intel",Rect2(20,84,320,472))
	_ui_icon(box,"info",Rect2(16,14,24,24),MINT)
	_recap_label(box,"BOSS ẢI 03",Rect2(48,12,204,30),18,TEXT)
	_button(box,"×",Rect2(260,7,44,44),_render_tiers)
	_recap_label(box,"Mở Ải 03 khi thắng Ải 02/I",Rect2(16,45,288,23),13,SUB)
	var ids := ["acid_matron","phage_tyrant","spore_colossus"]
	var titles := ["Đợt 4 · Acid Matron","Đợt 7 · Phage Tyrant","Đợt 10 · Spore Colossus"]
	var hints := ["Chốt vòng tại mục tiêu\nđang giao chiến.",
		"Nhắm tế bào sống xa nhất\ntrong tầm %d px. Nếu không có,\nnhắm mục tiêu thường." % BattleModel.BOSS_CAST_REACH,
		"Vòng lệch trái/phải luân phiên\nquanh mục tiêu đang giao chiến."]
	for i in ids.size():
		var y := 72 + 96*i
		_surface(box,Rect2(16,y,288,88),INK,EDGE,11)
		var portrait := Control.new()
		portrait.name = "Intel_" + ids[i]
		_place(portrait, Rect2(23,y+17,52,52))
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(portrait)
		field.icon(ids[i],portrait)
		_recap_label(box,titles[i],Rect2(83,y+3,212,25),14,GOLD)
		_recap_label(box,hints[i],Rect2(83,y+27,212,56),12,TEXT)
	_recap_label(box,"Vòng cảnh báo đứng yên sau khi chốt.",Rect2(16,363,288,21),12,SUB)
	_recap_label(box,"Vị trí đầu đợt không phải vị trí cố định.\nTế bào vẫn tự di chuyển.",Rect2(16,383,288,35),12,SUB)
	var back := _button(box,"Quay lại chọn ải",Rect2(16,423,288,44),_render_tiers)
	back.name = "BackIntel"
	_button_icon(back,"stage",MINT)

# Legacy UI helper remains an explicit choice of the currently previewed stage.
func _select_tier(tier: int) -> void:
	_select_stage_tier(preview_stage, tier)

func _select_stage_tier(stage_id: String, tier: int) -> void:
	if not _may_open() or tier < 1 or tier > profile.max_tier(stage_id):
		return
	var from_home := stage_picker_from_home
	if from_home and not field.set_stage(stage_id):
		_stop("Không tải được hình ảnh của ải đã chọn.")
		return
	if profile.choose_stage(stage_id, tier, _wall()):
		if from_home:
			_refresh_profile()
			_show_home()
		else:
			_close_modal()
			_notice("Lượt sau: Ải %s / %s" % [_stage_number(stage_id), _tier(tier)])
			_refresh_profile()
	elif not profile.io_error.is_empty():
		_stop(profile.io_error)

func _may_open() -> bool:
	return visible_game and not stopped and rendered_phase != "perk" and modal_kind != "home"

func _stop(message: String) -> void:
	stopped = true
	var box := _open_modal("fault", Rect2(28,218,304,200))
	_label(box, "GAME ĐÃ TẠM DỪNG", Rect2(20,14,264,34), 18, ROSE)
	var detail := _label(box, message if not message.is_empty() else "Không mở được phiên chơi.", Rect2(20,61,264,57), 15, TEXT)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size = Vector2(264,57)
	_label(box, "Kiểm tra lưu trữ rồi mở lại game.", Rect2(20,147,264,25), 13, SUB)

func _open_modal(id: String, rect: Rect2) -> Control:
	_close_modal()
	modal_kind = id
	modal = Control.new()
	modal.name = id.capitalize() + "Overlay"
	_place(modal, Rect2(0,0,360,640))
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(modal)
	_color(modal, Rect2(0,0,360,640), Color("#070b16bd"))
	var box := Panel.new()
	_place(box, rect)
	var shell := _style(PANEL, EDGE, 18)
	shell.shadow_color = Color("#050b14b0")
	shell.shadow_size = 8
	shell.shadow_offset = Vector2(0,4)
	box.add_theme_stylebox_override("panel", shell)
	modal.add_child(box)
	_surface(box, Rect2(rect.size.x * 0.5 - 19, 5, 38, 3), MINT if id != "fault" else ROSE, Color.TRANSPARENT, 2)
	return box

func _close_modal() -> void:
	if is_instance_valid(modal):
		remove_child(modal)
		modal.queue_free()
	modal = null
	modal_kind = ""
	selected_formation_slot = -1
	perk_timer = null
	perk_meter = null
	roster_rows.clear()
	roster_actual = null
	roster_queued = null
	roster_focus_active = null
	roster_focus_next = null
	role_id = ""
	role_mastery_xp = null
	role_mastery_status = null
	role_mastery_action = null

func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size

func _color(parent: Control, rect: Rect2, tint: Color) -> ColorRect:
	var view := ColorRect.new()
	_place(view, rect)
	view.color = tint
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(view)
	return view

func _label(parent: Control, value: String, rect: Rect2, font_size: int, tint: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var view := Label.new()
	view.text = value
	view.add_theme_font_size_override("font_size", font_size)
	view.add_theme_color_override("font_color", tint)
	view.horizontal_alignment = align
	view.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(view,rect)
	parent.add_child(view)
	return view

func _ui_texture(id: String) -> Texture2D:
	if not ui_textures.has(id):
		ui_textures[id] = load("res://assets/ui/icons/" + id + ".svg")
	return ui_textures[id] as Texture2D

func _ui_icon(parent: Control, id: String, rect: Rect2, tint: Color) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = _ui_texture(id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.modulate = tint
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(icon, rect)
	parent.add_child(icon)
	return icon

func _button_icon(button: Button, id: String, tint: Color, max_width := 20, font_size := 15) -> void:
	button.icon = _ui_texture(id)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override("icon_max_width", max_width)
	button.add_theme_constant_override("h_separation", 4)
	button.add_theme_font_size_override("font_size", font_size)
	for key in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color","icon_hover_pressed_color"]:
		button.add_theme_color_override(key, tint)
	button.add_theme_color_override("icon_disabled_color", SUB.darkened(.24))

func _style(fill: Color, border: Color, radius := 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0.0 else 0)
	style.set_corner_radius_all(radius)
	style.corner_detail = 8
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.0
	return style

func _surface(parent: Control, rect: Rect2, fill: Color, border: Color, radius: int) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(fill, border, radius))
	_place(panel, rect)
	parent.add_child(panel)
	return panel

func _button(parent: Control, value: String, rect: Rect2, action: Callable, accent := false) -> Button:
	var btn := Button.new()
	btn.text = value
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 15)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(key, INK if accent else TEXT)
	btn.add_theme_color_override("font_disabled_color", SUB.darkened(.24))
	btn.add_theme_stylebox_override("normal", _style(MINT if accent else Color("#243b50"), Color("#c1f6de") if accent else Color("#42647b")))
	btn.add_theme_stylebox_override("hover", _style(MINT.lightened(.13) if accent else Color("#304d61"), MINT))
	btn.add_theme_stylebox_override("pressed", _style(MINT.darkened(.16) if accent else Color("#192c3e"), MINT))
	btn.add_theme_stylebox_override("disabled", _style(Color("#111b2d"), Color("#2a3c54")))
	var focus := _style(Color.TRANSPARENT, GOLD)
	focus.set_border_width_all(2)
	focus.draw_center = false
	btn.add_theme_stylebox_override("focus", focus)
	btn.pressed.connect(action)
	_place(btn, rect)
	parent.add_child(btn)
	return btn
