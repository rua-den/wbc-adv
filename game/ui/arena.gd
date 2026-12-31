extends Control
## Pixel arena presenter. The combat snapshot is read-only.
const BattleData = preload("res://game/data/battle_data.gd")
const FIELD := Vector2(360, 440)
const VISUAL_TICK_SECONDS := 0.05
const KIND_COLORS := {
	"neutrophil": Color("#93edcf"), "monocyte": Color("#75a6ff"),
	"lymphocyte": Color("#e3b8ff"), "eosinophil": Color("#f7a65e"),
	"basophil": Color("#dad1ff"), "spike": Color("#ff7d86"),
	"rod": Color("#faa765"), "prism": Color("#df7af9"), "boss": Color("#ff6464"),
	"acid_amoeba": Color("#92da47"), "spirillum": Color("#65d9d1"), "coccus_cluster": Color("#ffe06d"),
	"violet_phage": Color("#cd85ff"), "fungal_spore": Color("#ff83bf"), "chitin_parasite": Color("#ff9b55"),
	"acid_matron": Color("#b0dd4f"), "phage_tyrant": Color("#78f5dd"), "spore_colossus": Color("#ff9d70"),
}
const ACID_AMOEBA_ATLAS := "res://assets/art_r02/acid_amoeba.png"
const PORTRAIT_ATLAS := "res://assets/art_r01/ally_portraits.png"
const PORTRAIT_CELL := Vector2(64, 64)
const PORTRAIT_IDS := ["neutrophil", "monocyte", "lymphocyte", "eosinophil", "basophil"]
const CONTACT_ATLAS := "res://assets/vfx/reused_contact.png"
const CONTACT_CELL := Vector2(32, 32)
const CONTACT_FRAMES_END := [0.04, 0.12, 0.20]
const CONTACT_CAP := 16
const CONTACT_SOURCE_CAP := 64
const CONTACT_ENERGY := ["lymphocyte", "eosinophil", "basophil", "prism", "violet_phage", "fungal_spore"]
const R03_IDS := ["spirillum","coccus_cluster","violet_phage","fungal_spore","chitin_parasite","acid_matron","phage_tyrant","spore_colossus"]
const BOSS_IDS := ["boss","acid_matron","phage_tyrant","spore_colossus"]
const CONTACT_CORAL := Color("#efaaa2bd")
const CONTACT_NEUTRAL := Color("#dedbe3b3")
const CONTACT_SHIELD := Color("#d5d2fff0")
const CONTACT_ALLY_TINTS := {
	"neutrophil": Color("#b8f8e2"), "monocyte": Color("#fff0d7"),
	"lymphocyte": Color("#bceeff"), "eosinophil": Color("#ffdbab"),
	"basophil": Color("#d9f4ea"),
}

var snap: Dictionary = {}
var sprites: Dictionary = {}
var arena: Texture2D
var backdrop: TextureRect
var current_stage := ""
var acid_amoeba: Texture2D
var ally_portraits: Texture2D
var shared_vfx: Texture2D
var contact_vfx: Texture2D
var _contacts: Array[Dictionary] = []
# Insertion order doubles as recency order. Sources only come from observed
# spawn/attack events and authoritative snapshots, never target guesses.
var _contact_sources: Dictionary = {}
var projectile_positions: Dictionary = {}
var projectile_angles: Dictionary = {}
var animation_time := 0.0
# Presentation-only tracks: observed authoritative endpoints, never predicted targets.
var actor_motion: Dictionary = {}
var shot_motion: Dictionary = {}
var last_tick := -1
var last_wave := -1
var last_phase := ""
var last_pose_key := Vector3i(-1,-1,-1)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	# Retained static backdrop changes texture only on a stage boundary.
	backdrop = TextureRect.new()
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.size = FIELD
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.show_behind_parent = true
	add_child(backdrop)
	var variant := _texture(ACID_AMOEBA_ATLAS)
	if variant != null and variant.get_size() == Vector2(128, 64):
		acid_amoeba = variant
	ally_portraits = _texture(PORTRAIT_ATLAS)
	shared_vfx = _texture("res://assets/vfx/shared.png")
	var contact_atlas := _texture(CONTACT_ATLAS)
	if contact_atlas != null and contact_atlas.get_size() == CONTACT_CELL * Vector2(3, 2):
		contact_vfx = contact_atlas
	for kind in KIND_COLORS:
		if kind == "acid_amoeba":
			sprites[kind] = acid_amoeba
		elif kind in R03_IDS:
			sprites[kind] = _texture("res://assets/art_r03/%s.png" % kind)
		elif kind != "boss":
			sprites[kind] = _texture("res://assets/sprites/%s.png" % kind)
	set_stage("stage01")

## Stage definitions own both canonical art paths; no substitute boss/arena.
func set_stage(stage_id: String) -> bool:
	if stage_id == current_stage and arena != null and sprites.get("boss") != null:
		return true
	var definition: Dictionary = BattleData.resolve_stage(stage_id)
	if definition.is_empty():
		return false
	var next_arena := _texture(String(definition.arena_path))
	var next_boss := _texture(String(definition.boss_sprite))
	if next_arena == null or next_boss == null:
		return false
	if stage_id == "stage03":
		for kind in R03_IDS + ["acid_amoeba"]:
			var atlas: Texture2D = sprites.get(kind)
			if atlas == null or atlas.get_width() != atlas.get_height() * 2:
				return false
	current_stage = stage_id
	arena = next_arena
	sprites["boss"] = next_boss
	backdrop.texture = arena
	queue_redraw()
	return true

func reset_presentation() -> void:
	actor_motion.clear()
	shot_motion.clear()
	projectile_positions.clear()
	projectile_angles.clear()
	_contacts.clear()
	_contact_sources.clear()
	queue_redraw()
	last_tick = -1
	last_wave = -1
	last_phase = ""
	last_pose_key = Vector3i(-1,-1,-1)

## An attack/spawn may identify the source but only actual HP loss or a
## actual shield cast/refresh creates a contact (even at the cap); no numeric
## shield gain is inferred from the event's post-cap total. No windup guesses.
func observe_event(event: Dictionary) -> void:
	var event_type := String(event.get("type", ""))
	var source_id := int(event.get("id", -1))
	if event_type == "attack" or event_type == "spawn":
		_remember_contact_source(source_id, String(event.get("kind", "")), true)
		return
	if event_type != "hit" and event_type != "shield":
		return
	if int(event.get("amount", 0)) <= 0 or not event.get("pos") is Vector2:
		return
	var center: Vector2 = event["pos"]
	if not center.is_finite():
		return
	var kind := String(_contact_sources.get(source_id, ""))
	var shield := event_type == "shield"
	# Only one visible cue per target and category. A repeated hit never
	# extends the existing cue's life; core ID 0 is a real target as well.
	var raw_target: Variant = event.get("target_id", -1)
	var target_id := int(raw_target) if raw_target is int and int(raw_target) >= 0 else -1
	if target_id >= 0:
		for effect: Dictionary in _contacts:
			if effect.target_id == target_id and effect.shield == shield:
				return
	var row := 1 if shield or kind in CONTACT_ENERGY else 0
	var tint := CONTACT_SHIELD if shield else CONTACT_NEUTRAL
	if not shield and not kind.is_empty():
		tint = CONTACT_ALLY_TINTS.get(kind, CONTACT_CORAL)
	if _contacts.size() >= CONTACT_CAP:
		_contacts.pop_front()
	_contacts.append({"pos": center, "row": row, "tint": tint, "age": 0.0, "frame": 0, "fresh": true,
		"target_id": target_id, "shield": shield})
	queue_redraw()


func _remember_contact_source(id: int, kind: String, refresh := false) -> void:
	if id <= 0 or not KIND_COLORS.has(kind):
		return
	# Repeated observations of the same actor in snapshots need no cache churn.
	if not refresh and _contact_sources.get(id, "") == kind:
		return
	if not _contact_sources.erase(id) and _contact_sources.size() >= CONTACT_SOURCE_CAP:
		_contact_sources.erase(_contact_sources.keys()[0])
	_contact_sources[id] = kind


func _advance_contacts(delta: float) -> bool:
	var changed := false
	for i in range(_contacts.size() - 1, -1, -1):
		var effect := _contacts[i]
		if effect.fresh:
			# present() follows battle.advance(); that elapsed frame happened
			# before this just-observed contact and must not pre-age it.
			effect.fresh = false
			continue
		var age := float(effect.age) + delta
		if age >= float(CONTACT_FRAMES_END[2]):
			_contacts.remove_at(i)
			changed = true
			continue
		var frame := 0 if age < float(CONTACT_FRAMES_END[0]) else (1 if age < float(CONTACT_FRAMES_END[1]) else 2)
		changed = changed or frame != int(effect.frame)
		effect.age = age
		effect.frame = frame
	return changed


func _retarget_tracks(items: Array, tracks: Dictionary, snap_now: bool, duration: float) -> Dictionary:
	var next := {}
	for item: Dictionary in items:
		var id: int = item.get("id", -1)
		var target: Vector2 = item.get("pos", Vector2.ZERO)
		var prior: Dictionary = tracks.get(id, {})
		var origin: Vector2 = target if snap_now else prior.get("shown", target)
		next[id] = {"from":origin, "to":target, "shown":origin, "elapsed":0.0, "duration":duration}
	return next

func _advance_tracks(tracks: Dictionary, delta: float) -> bool:
	var moving := false
	for id in tracks:
		var track: Dictionary = tracks[id]
		var shown: Vector2 = track.shown
		var duration: float = track.duration
		track.elapsed = minf(duration, float(track.elapsed) + delta)
		var weight := 1.0 if duration <= 0.0 else float(track.elapsed) / duration
		var from_pos: Vector2 = track.from
		var to_pos: Vector2 = track.to
		track.shown = from_pos.lerp(to_pos, weight)
		if shown.distance_squared_to(track.shown) > 0.000001:
			moving = true
	return moving

func _visual_position(item: Dictionary, tracks: Dictionary) -> Vector2:
	return tracks.get(int(item.get("id", -1)), {}).get("shown", item.get("pos", Vector2.ZERO))

func present(state: Dictionary, delta: float) -> void:
	var tick := int(state.get("battle_tick", -1))
	var wave := int(state.get("wave", -1))
	var phase := String(state.get("phase", ""))
	var boundary := last_tick < 0 or tick < last_tick or wave != last_wave or phase != last_phase
	var tick_changed := tick != last_tick
	var should_snap := boundary or phase != "battle"
	if boundary or tick_changed:
		# Interpolate between observed snapshots over at most one fixed tick. High speed
		# or a missed frame reaches the latest endpoint immediately; no extrapolation.
		var duration := 0.0 if should_snap or tick - last_tick > 1 else VISUAL_TICK_SECONDS
		var actors: Array = state.get("actors", [])
		actor_motion = _retarget_tracks(actors, actor_motion, should_snap, duration)
		for actor: Dictionary in actors:
			_remember_contact_source(int(actor.get("id", -1)), String(actor.get("kind", "")))
		shot_motion = _retarget_tracks(state.get("projectiles", []), shot_motion, should_snap, duration)
		var positions := {}
		var angles := {}
		for shot: Dictionary in state.get("projectiles", []):
			var id: int = shot.get("id", -1)
			var point: Vector2 = shot.get("pos", Vector2.ZERO)
			var angle := float(projectile_angles.get(id, 0.0)) if not boundary else 0.0
			if not boundary and projectile_positions.has(id):
				var displacement: Vector2 = point - projectile_positions[id]
				if displacement.length_squared() > 0.001:
					angle = displacement.angle()
			positions[id] = point
			angles[id] = angle
		projectile_positions = positions
		projectile_angles = angles
	# Actor animation/interpolation use scaled delta, but artwork has a
	# 200 ms visible lifetime even at ×4. Main stops present() when hidden.
	var contact_changed := _advance_contacts(delta / maxf(1.0, float(state.get("speed", 1)))) if not _contacts.is_empty() else false
	var motion_changed := _advance_tracks(actor_motion, delta)
	motion_changed = _advance_tracks(shot_motion, delta) or motion_changed
	if phase == "battle" or phase == "intermission":
		animation_time += delta
	var pose_key := Vector3i(floori(animation_time * 7.0), floori(animation_time * 11.0), floori(animation_time * 12.0))
	# Keep the latest snapshot even when a retained draw list is sufficient.
	snap = state
	if boundary or tick_changed or motion_changed or contact_changed or pose_key != last_pose_key:
		queue_redraw()
	last_tick = tick
	last_wave = wave
	last_phase = phase
	last_pose_key = pose_key

func icon(id: String, box: Control) -> void:
	var tex: Texture2D = sprites.get(id)
	if tex == null:
		return
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(Vector2.ZERO, tex.get_size() / Vector2(4, 2))
	var index := PORTRAIT_IDS.find(id)
	if index >= 0 and ally_portraits != null and ally_portraits.get_size() == Vector2(320, 64):
		atlas.atlas = ally_portraits
		atlas.region = Rect2(Vector2(index * PORTRAIT_CELL.x, 0), PORTRAIT_CELL)
	var portrait := TextureRect.new()
	portrait.texture = atlas
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(portrait)

func _texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func _draw() -> void:
	var area := Rect2(Vector2.ZERO, FIELD)
	if arena == null:
		draw_rect(area, Color("#182438"))
		for i in range(0, 361, 20):
			draw_line(Vector2(i, 0), Vector2(i, 440), Color("#222f48"))
		for i in range(0, 441, 20):
			draw_line(Vector2(0, i), Vector2(360, i), Color("#222f48"))
	_draw_contacts()
	for hazard: Dictionary in snap.get("hazards", []):
		var center: Vector2 = hazard.get("pos", Vector2.ZERO)
		var radius := float(hazard.get("radius", 20.0))
		var time := clampf(float(hazard.get("remaining", 0)) / maxf(1.0, float(hazard.get("duration", 1))), 0.0, 1.0)
		var warning := Color("#ff9a78")
		draw_circle(center, radius, Color(warning, 0.18), true, -1.0, true)
		draw_arc(center, radius, 0, TAU, 32, warning, 2.0, true)
		draw_arc(center, maxf(3.0, radius * time), 0, TAU, 24, Color(warning, 0.6), 1.0, true)
	if float(snap.get("rally_remaining", 0.0)) > 0.0:
		var rally: Vector2 = snap.get("rally_point", Vector2.ZERO)
		draw_arc(rally, 20.0, -PI * .38, PI * .38, 12, Color("#9ff1d7"), 2.0)
		draw_arc(rally, 20.0, PI * .62, PI * 1.38, 12, Color("#9ff1d7"), 2.0)
		draw_line(rally + Vector2(-4, 0), rally + Vector2(4, 0), Color("#9ff1d7"), 2)
		draw_line(rally + Vector2(0, -4), rally + Vector2(0, 4), Color("#9ff1d7"), 2)
	var core_at := Vector2(180, 400)
	if snap.get("core_pos") is Vector2:
		core_at = snap.core_pos
	if not snap.is_empty():
		var state_tint := Color("#59c9ba") if float(snap.get("core_hp", 0)) * 3.0 > float(snap.get("core_max", 1)) else Color("#ff827c")
		draw_arc(core_at, 26, 0, TAU, 16, Color(state_tint, .65), 1)
		if arena == null:
			draw_arc(core_at, 19, 0, TAU, 16, Color("#37657a"), 1)
			draw_colored_polygon(PackedVector2Array([core_at + Vector2(0,-17), core_at + Vector2(13,-4), core_at + Vector2(10,8), core_at + Vector2(0,16), core_at + Vector2(-10,8), core_at + Vector2(-13,-4)]), Color("#70e0ce"))
			draw_rect(Rect2(core_at + Vector2(-3,-7), Vector2(6,14)), Color("#192b41"))
			draw_rect(Rect2(core_at + Vector2(-7,-3), Vector2(14,6)), Color("#192b41"))
	var actors: Array = snap.get("actors", []).duplicate()
	actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_pos := _visual_position(a, actor_motion)
		var b_pos := _visual_position(b, actor_motion)
		return a_pos.y < b_pos.y
	)
	for actor in actors:
		_draw_actor(actor)
	for shot: Dictionary in snap.get("projectiles", []):
		var point := _visual_position(shot, shot_motion)
		var side := String(shot.get("side", "ally"))
		var tint := Color("#c8fff1") if side == "ally" else Color("#ffbd80")
		var id: int = shot.get("id", 0)
		if shared_vfx != null:
			var frame := posmod(floori(animation_time * 12.0) + id, 4)
			var row := 0 if side == "ally" else 1
			draw_set_transform(point, float(projectile_angles.get(id, 0.0)))
			_draw_vfx(Vector2.ZERO, row, frame, 18.0, Color.WHITE)
			draw_set_transform(Vector2.ZERO)
		else:
			# Development placeholder only when the optional authored texture is missing.
			draw_rect(Rect2(point.round() - Vector2(2,2), Vector2(4,4)), tint)
			draw_arc(point, 4, 0, TAU, 8, Color(tint, 0.3), 1)

func _draw_contacts() -> void:
	if contact_vfx == null:
		return
	# Contacts sit below actors, HP and boss warning marks. Existing shared
	# effects continue owning flight, persistent ward and hazard rendering.
	for effect: Dictionary in _contacts:
		var center: Vector2 = effect.pos
		var source := Rect2(Vector2(effect.frame, effect.row) * CONTACT_CELL, CONTACT_CELL)
		var extent := Vector2(40, 40)
		draw_texture_rect_region(contact_vfx, Rect2(center.round() - extent * 0.5, extent), source, effect.tint)


func _draw_vfx(center: Vector2, row: int, frame: int, extent: float, tint: Color) -> void:
	var size := Vector2(extent, extent)
	var source := Rect2(Vector2(frame, row) * 24.0, Vector2(24,24))
	draw_texture_rect_region(shared_vfx, Rect2(center - size * 0.5, size), source, tint)

# Cosmetic-only skin selection; no combat RNG, data mutation or new nodes.
func _actor_texture(actor: Dictionary) -> Texture2D:
	var kind := String(actor.get("kind", "rod"))
	var id := int(actor.get("id", 0))
	if kind == "spike" and actor.get("side", "") == "enemy" and id > 0 and posmod(id, 3) == 0 and acid_amoeba != null:
		return acid_amoeba
	return sprites.get(kind)

func _draw_actor(actor: Dictionary) -> void:
	var p := _visual_position(actor, actor_motion)
	var kind := String(actor.get("kind", "rod"))
	var side := String(actor.get("side", "enemy"))
	var tint: Color = KIND_COLORS.get(kind, Color("#ebc6f3"))
	var tex: Texture2D = _actor_texture(actor)
	var cell := Vector2(32,32) if tex == null else tex.get_size() / Vector2(4,2)
	var anim := String(actor.get("anim", "idle"))
	var phase := int(animation_time * (11.0 if anim == "action" else 7.0)) + absi(str(actor.get("id", "0")).hash() % 4)
	var row := 1 if anim == "action" else 0
	var body := Rect2(p - Vector2(cell.x * 0.5, cell.y * 0.5), cell)
	# Art contact pivot is the bottom-center pixel offset [w/2,h-2].
	# Keep the body on the simulation's center while grounding the visible shadow at that contact.
	var foot := p + Vector2(0.0, 6.0 if tex == null else cell.y * .5 - 2.0)
	var half_shadow := maxf(8.0, floorf(cell.x * .26))
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-half_shadow,0), foot + Vector2(0,4), foot + Vector2(half_shadow,0), foot + Vector2(0,-3)]), Color("#0d111b94"))
	if tex != null:
		if float(actor.get("facing", 1)) < 0:
			draw_set_transform(p, 0, Vector2(-1,1))
			body.position -= p
		var source := Rect2(Vector2((phase % 4) * cell.x, row * cell.y), cell)
		draw_texture_rect_region(tex, body, source)
		draw_set_transform(Vector2.ZERO)
	else:
		var rx := 15 if kind in BOSS_IDS else 9
		draw_circle(p, rx + 2, Color("#111a2d"))
		draw_circle(p, rx, tint)
		draw_circle(p + Vector2(1,-1), rx * .45, tint.darkened(.57))
		if side == "enemy":
			draw_line(p + Vector2(-4,-4), p + Vector2(4,4), tint.lightened(.49), 2)
		else:
			draw_rect(Rect2(p + Vector2(-4,-1), Vector2(8,2)), tint.lightened(.58))
			draw_rect(Rect2(p + Vector2(-1,-4), Vector2(2,8)), tint.lightened(.58))
	if int(actor.get("shield", 0)) > 0:
		if shared_vfx != null:
			var ward_frame := posmod(floori(animation_time * 7.0) + int(actor.get("id", 0)), 4)
			_draw_vfx(p + Vector2(0,4), 2, ward_frame, 24.0, Color(1,1,1,.55))
		draw_arc(p, maxf(10.0, cell.x * .31), -PI * .83, PI * .35, 12, Color("#a3dfff"), 1.0)
	if float(actor.get("windup_remaining", 0.0)) > 0.0:
		var echo := Color("#fbd78a")
		draw_arc(p, maxf(11.0, cell.x * .36), 0, TAU, 12, Color(echo, .7), 1.0)
		draw_rect(Rect2(p + Vector2(-1,-cell.y * .5 - 8), Vector2(2,4)), echo)
		draw_rect(Rect2(p + Vector2(-1,-cell.y * .5 - 2), Vector2(2,2)), echo)
	if kind in BOSS_IDS and int(actor.get("boss_stage", 1)) >= 2:
		draw_arc(p, maxf(19.0, cell.x * .39), 0, TAU, 16, Color("#ed8378aa"), 1.0)
	var width := 23 if kind in BOSS_IDS else 16
	var hp := clampf(float(actor.get("hp", 1.0)) / maxf(1.0, float(actor.get("max_hp", 1.0))), 0.0, 1.0)
	var hp_pos := p + Vector2(-width * 0.5, -maxf(11.0, cell.y * .39))
	draw_rect(Rect2(hp_pos - Vector2(1,1), Vector2(width + 2,4)), Color("#101629"))
	draw_rect(Rect2(hp_pos, Vector2(width,2)), Color("#513947") if side == "enemy" else Color("#235362"))
	draw_rect(Rect2(hp_pos, Vector2(roundf(width * hp),2)), Color("#ff7a87") if side == "enemy" else Color("#9af0b2"))
