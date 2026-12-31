extends SceneTree
## godot --headless --path . -s res://game/ui/tests/arena_contact_suite.gd
## This is a presenter behavior test; inspect an actual export for visual acceptance.
const Arena = preload("res://game/ui/arena.gd")
const Model = preload("res://game/combat/battle.gd")
const ROSTER: Array[String] = ["neutrophil", "lymphocyte", "basophil"]
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := Arena.new()
	root.add_child(view)
	_check(view.contact_vfx != null and view.contact_vfx.get_size() == Vector2(96, 64), "exact authored 3×2 atlas loaded, no fallback")
	_check(view.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "contact inherits nearest pixel filtering")
	_test_r01_art(view)
	_test_r02_skin(view)
	_test_dispatch(view)
	_test_lifetime(view, 1)
	_test_lifetime(view, 4)
	_test_per_target(view)
	_test_bounds(view)
	_test_live_signals(view)
	view.queue_free()
	print("WBC arena contacts: %d/%d PASS" % [_checks - _failures, _checks])
	quit(1 if _failures else 0)


func _test_r01_art(view: Control) -> void:
	_check(view.arena != null and view.arena.resource_path == "res://assets/art_r01/stage01.png" and view.arena.get_size() == Vector2(360, 440), "R01 stage01 arena loads at exact field dimensions")
	_check(view.set_stage("stage02") and view.arena.resource_path == "res://assets/art_r01/stage02.png" and view.arena.get_size() == Vector2(360, 440), "R01 stage02 arena switches without changing field dimensions")
	_check(view.set_stage("stage01"), "R01 stage01 restores")
	_check(view.ally_portraits != null and view.ally_portraits.get_size() == Vector2(320, 64), "R01 exact five-cell portrait atlas loads")
	for i in Arena.PORTRAIT_IDS.size():
		var id: String = Arena.PORTRAIT_IDS[i]
		var box := Control.new()
		view.add_child(box)
		view.icon(id, box)
		if box.get_child_count() != 1:
			_check(false, "%s has an actual portrait node" % id)
		else:
			var portrait := box.get_child(0) as TextureRect
			var atlas := portrait.texture as AtlasTexture
			_check(atlas.atlas == view.ally_portraits and atlas.region == Rect2(i * 64, 0, 64, 64) and portrait.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "%s uses its R01 portrait cell" % id)
		box.free()
		_check(view.sprites[id].resource_path == "res://assets/sprites/%s.png" % id, "%s combat retains original animation atlas" % id)


func _test_r02_skin(view: Control) -> void:
	_check(view.acid_amoeba != null and view.acid_amoeba.get_size() == Vector2(128, 64), "R02 authored eight-pose skin loaded at original Spike cell size")
	var actor := {"id": 6, "kind": "spike", "side": "enemy", "hp": 15, "pos": Vector2(10, 10)}
	var before := actor.duplicate(true)
	_check(view._actor_texture(actor) == view.acid_amoeba and view._actor_texture(actor) == view.acid_amoeba and actor == before, "skin selection stable and snapshot read-only")
	_check(view._actor_texture({"id": 7, "kind": "spike", "side": "enemy"}) == view.sprites.spike, "other spikes retain original atlas")
	_check(view._actor_texture({"id": 6, "kind": "rod", "side": "enemy"}) == view.sprites.rod and view._actor_texture({"id": 6, "kind": "spike", "side": "ally"}) == view.sprites.spike, "skin cannot affect any other archetype or ally")


func _test_dispatch(view: Control) -> void:
	var target := Vector2(120, 150)
	view.reset_presentation()
	view.observe_event({"type": "attack", "id": 1, "kind": "neutrophil", "pos": target})
	view.observe_event({"type": "spawn", "id": 2, "kind": "prism", "pos": target})
	view.observe_event({"type": "windup", "id": 2, "kind": "prism", "pos": target})
	view.observe_event({"type": "telegraph", "id": 11, "pos": target})
	view.observe_event({"type": "hit", "id": 2, "amount": 0, "pos": target})
	view.observe_event({"type": "hit", "id": 1, "amount": 1, "pos": Vector2(INF, 3)})
	view.observe_event({"type": "shield", "id": 4, "amount": 0, "pos": target})
	_check(view._contacts.is_empty(), "attack, spawn, windup, telegraph, zero damage, invalid coordinates and zero shield do not render contacts")
	view.observe_event({"type": "hit", "id": 1, "amount": 7, "pos": target})
	view.observe_event({"type": "hit", "id": 2, "amount": 12, "pos": target})
	view.observe_event({"type": "hit", "id": 3, "amount": 1, "pos": target})
	view.observe_event({"type": "shield", "id": 4, "amount": 24, "pos": target})
	_check(view._contacts.size() == 4 and view._contacts[0].pos == target and view._contacts[0].row == 0 and view._contacts[0].tint == Arena.CONTACT_ALLY_TINTS.neutrophil, "real melee HP loss anchors and tints close contact")
	_check(view._contacts[1].row == 1 and view._contacts[1].tint == Arena.CONTACT_CORAL, "ranged enemy HP loss chooses energy shape and subdued coral")
	_check(view._contacts[2].tint == Arena.CONTACT_NEUTRAL, "missing source gets a neutral contact, not an invented class")
	_check(view._contacts[3].row == 1 and view._contacts[3].tint == Arena.CONTACT_SHIELD, "an actual shield cast/refresh gets a separate ward tint, not a numeric gain")


func _test_lifetime(view: Control, speed: int) -> void:
	view.reset_presentation()
	var state := {"phase": "battle", "battle_tick": 1, "wave": 1, "speed": speed}
	view.observe_event({"type": "hit", "id": 1, "amount": 1, "pos": Vector2(120, 150)})
	view.present(state, 0.3 * speed)
	_check(view._contacts.size() == 1 and view._contacts[0].frame == 0 and view._contacts[0].age == 0.0, "first presentation does not age a just-observed effect before rendering at ×%d" % speed)
	view.present(state, 0.039 * speed)
	_check(view._contacts[0].frame == 0, "first frame reaches 39 ms at ×%d" % speed)
	view.present(state, 0.002 * speed)
	_check(view._contacts[0].frame == 1, "second frame after 40 ms at ×%d" % speed)
	view.present(state, 0.078 * speed)
	_check(view._contacts[0].frame == 1, "second frame remains at 119 ms at ×%d" % speed)
	view.present(state, 0.002 * speed)
	_check(view._contacts[0].frame == 2, "third frame after 120 ms at ×%d" % speed)
	view.present(state, 0.078 * speed)
	_check(view._contacts[0].frame == 2, "third frame remains at 199 ms at ×%d" % speed)
	view.present(state, 0.002 * speed)
	_check(view._contacts.is_empty(), "effect gone after 200 ms of real visible time at ×%d" % speed)


func _test_per_target(view: Control) -> void:
	view.reset_presentation()
	var state := {"phase": "battle", "wave": 1, "battle_tick": 1, "speed": 4}
	var hit := {"type": "hit", "id": 9, "target_id": 0, "amount": 1, "pos": Vector2(180, 400)}
	view.observe_event(hit)
	view.present(state, 0.0)
	view.present(state, 0.15 * 4)
	var before: Array = view._contacts.duplicate(true)
	var later_hit := hit.duplicate(true)
	later_hit.id = 10
	later_hit.pos = Vector2(181, 400)
	for i: int in range(30):
		view.observe_event(later_hit)
	_check(view._contacts == before and view._contacts.size() == 1, "repeated core ID 0 hit cues leave age, center and frame unchanged")
	view.present(state, 0.051 * 4)
	_check(view._contacts.is_empty(), "repeated hits cannot extend the original cue life")
	view.observe_event(later_hit)
	_check(view._contacts.size() == 1 and view._contacts[0].age == 0.0, "same target may receive a new cue after expiry")
	view.reset_presentation()
	var ally_hit := hit.duplicate(true)
	ally_hit.target_id = 3
	view.observe_event(ally_hit)
	var ward := {"type": "shield", "id": 2, "target_id": 3, "amount": 24, "pos": Vector2(181, 400)}
	view.observe_event(ward)
	view.present(state, 0.0)
	view.present(state, 0.1 * 4)
	before = view._contacts.duplicate(true)
	ward.amount = 36
	view.observe_event(ward)
	view.observe_event(ally_hit)
	_check(view._contacts.size() == 2 and view._contacts == before and not view._contacts[0].shield and view._contacts[1].shield, "one hit and one shield timer per target remain independent without refreshing")
	view.reset_presentation()
	for invalid_target in [-1, "3", 3.5, null]:
		var synthetic := hit.duplicate(true)
		synthetic.target_id = invalid_target
		view.observe_event(synthetic)
		view.observe_event(synthetic)
	_check(view._contacts.size() == 8, "synthetic negative/non-integer targets remain uncoalesced")


func _test_bounds(view: Control) -> void:
	view.reset_presentation()
	for i: int in range(1, 81):
		view.observe_event({"type": "spawn", "id": i, "kind": "rod"})
	_check(view._contact_sources.size() == Arena.CONTACT_SOURCE_CAP and not view._contact_sources.has(16) and view._contact_sources.has(17), "observed source cache retains only the last 64 IDs")
	var before: Array = view._contact_sources.keys()
	var observed := {"phase": "battle", "battle_tick": 1, "wave": 1,
		"actors": [{"id": 17, "kind": "rod", "pos": Vector2(130, 200)}]}
	view.present(observed, 0.0)
	observed.battle_tick = 2
	view.present(observed, 0.05)
	_check(view._contact_sources.keys() == before, "unchanged snapshot actor observations do not alter source-cache recency")
	view.observe_event({"type": "attack", "id": 17, "kind": "rod"})
	view.observe_event({"type": "spawn", "id": 81, "kind": "spike"})
	_check(view._contact_sources.size() == Arena.CONTACT_SOURCE_CAP and view._contact_sources.has(17) and not view._contact_sources.has(18), "a recently observed source is not the next eviction")
	for i: int in range(40):
		view.observe_event({"type": "hit", "id": 81, "target_id": i, "amount": 1, "pos": Vector2(i, 200)})
	_check(view._contacts.size() == Arena.CONTACT_CAP and view._contacts[0].pos.x == 24 and view._contacts[-1].pos.x == 39, "40 distinct same-frame target HP losses stay capped at 16 contacts and drop oldest")
	_check(view.get_child_count() == 1, "contacts do not create scene nodes")
	view.reset_presentation()
	_check(view._contacts.is_empty() and view._contact_sources.is_empty(), "new run clears transient effects and old ID sources")
	view.observe_event({"type": "hit", "id": 81, "amount": 1, "pos": Vector2(180, 250)})
	_check(view._contacts[0].tint == Arena.CONTACT_NEUTRAL, "reused IDs cannot inherit an old run's source tint")


func _test_live_signals(view: Control) -> void:
	view.reset_presentation()
	var sim := Model.new()
	var evidence := {"hit": 0, "shield": 0, "attack": 0, "source_tint": false, "valid": true}
	sim.battle_event.connect(func(e: Dictionary) -> void:
		var previous: int = view._contacts.size()
		var coalesced: bool = view._contacts.any(func(contact: Dictionary) -> bool:
			return e.get("target_id", -1) == contact.target_id and (e.type == "shield") == contact.shield)
		var prior: Array = view._contacts.duplicate(true) if coalesced else []
		view.observe_event(e)
		if e.type == "hit" and int(e.amount) > 0 or e.type == "shield" and int(e.amount) > 0:
			evidence[e.type] += 1
			if coalesced:
				evidence.valid = evidence.valid and view._contacts == prior
			else:
				var effect: Dictionary = view._contacts[-1]
				evidence.valid = evidence.valid and effect.pos == e.pos and effect.target_id == e.target_id and view._contacts.size() == mini(previous + 1, Arena.CONTACT_CAP)
				if e.type == "hit" and effect.row == 1 and effect.tint == Arena.CONTACT_ALLY_TINTS.lymphocyte:
					evidence.source_tint = true
		else:
			evidence.valid = evidence.valid and view._contacts.size() == previous
			if e.type == "attack":
				evidence.attack += 1
	)
	sim.wave_limit = 3
	sim.set_speed(4)
	assert(sim.start_run(1, ROSTER, 0, 104))
	view.present(sim.snapshot(), 0.0)
	for i in range(1000):
		sim.advance(0.05)
		var state := sim.snapshot()
		view.present(state, 0.2)
		if state.wave > 1 or state.phase == "result":
			break
	_check(evidence.valid and evidence.hit > 0 and evidence.shield > 0 and evidence.attack > 0 and evidence.source_tint, "actual accelerated battle signals produce HP-loss and shield contacts without windup/attack fakes")
	_check(sim.snapshot().wave > 1, "live signal check completed actual wave 1")


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL ", note)
