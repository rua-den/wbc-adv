extends SceneTree
## Presentation-only authority/endpoint regression; no combat state writes.
const Arena = preload("res://game/ui/arena.gd")
var passed := 0
var total := 0
func _initialize() -> void:
	call_deferred("_run")
func ck(ok: bool, label: String) -> void:
	total += 1
	if ok:
		passed += 1
	print(("PASS " if ok else "FAIL ") + label)
func snapshot(tick: int, wave: int, phase: String, actors: Array, shots: Array) -> Dictionary:
	return {"battle_tick":tick,"wave":wave,"phase":phase,"actors":actors,"projectiles":shots,"core_hp":320,"core_max":320}
func actor(id: int, pos: Vector2) -> Dictionary:
	return {"id":id,"pos":pos,"kind":"neutrophil","hp":140,"max_hp":140,"side":"ally","anim":"move","facing":1}
func shot(id: int, pos: Vector2) -> Dictionary:
	return {"id":id,"pos":pos,"side":"ally","kind":"lymphocyte"}
func _run() -> void:
	var field = Arena.new()
	root.add_child(field)
	await process_frame
	ck(field.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and field.arena != null and field.get_child_count() == 1 and field.get_child(0).show_behind_parent, "pixel background retained behind dynamic overlay")
	var a := actor(1,Vector2(10,20))
	var s := shot(10,Vector2(20,30))
	field.present(snapshot(1,1,"battle",[a],[s]),0)
	ck(field.actor_motion[1].shown == a.pos and field.shot_motion[10].shown == s.pos,"first observation uses exact authoritative endpoints")
	var b := actor(1,Vector2(16,20))
	var t := shot(10,Vector2(26,30))
	var current := snapshot(2,1,"battle",[b],[t])
	field.present(current,1.0/60.0)
	var first: Vector2 = field.actor_motion[1].shown
	ck(first.x > 10 and first.x < 16 and first.y == 20,"60Hz first render interpolates inside 20Hz actor segment")
	ck(field.shot_motion[10].shown.x > 20 and field.shot_motion[10].shown.x < 26 and absf(field.projectile_angles[10]) < .001,"projectile visual interpolation and orientation use observed displacement")
	field.present(current,1.0/60.0)
	var second: Vector2 = field.actor_motion[1].shown
	ck(second.x > first.x and second.x < 16,"second unchanged tick has distinct intermediate visual position")
	field.present(current,1.0/60.0)
	ck(field.actor_motion[1].shown.is_equal_approx(b.pos),"third 60Hz render reaches actual 20Hz endpoint")
	field.present(current,.3)
	ck(field.actor_motion[1].shown.is_equal_approx(b.pos) and current.actors[0].pos == b.pos,"no extrapolation or mutation of authority")
	var spawned := actor(2,Vector2(80,100))
	field.present(snapshot(3,1,"battle",[spawned],[]),.016)
	ck(not field.actor_motion.has(1) and not field.shot_motion.has(10) and field.actor_motion[2].shown == spawned.pos,"despawn drops tracks immediately; spawned actor starts exact")
	var next_wave := actor(2,Vector2(180,300))
	field.present(snapshot(4,2,"intermission",[next_wave],[]),.016)
	ck(field.actor_motion[2].shown == next_wave.pos,"wave relocation snaps; no invented travel")
	field.present(snapshot(5,2,"perk",[next_wave],[]),.016)
	var pose: float = field.animation_time
	field.present(snapshot(5,2,"perk",[next_wave],[]),.8)
	ck(field.animation_time == pose and field.actor_motion[2].shown == next_wave.pos,"perk modal freezes visual clock and has exact position")
	field.present(snapshot(6,2,"battle",[next_wave],[]),.016)
	var skipped := actor(2,Vector2(210,300))
	field.present(snapshot(10,2,"battle",[skipped],[]),.08)
	ck(field.actor_motion[2].shown == skipped.pos,"multi-tick catchup/high-speed jumps to latest endpoint")
	field.reset_presentation()
	var reused := actor(2,Vector2(40,70))
	field.present(snapshot(0,1,"battle",[reused],[]),0)
	ck(field.actor_motion[2].shown == reused.pos and field.last_tick == 0,"new run reusing IDs has no previous ghost")
	field.queue_free()
	print("WBC presentation: %d/%d PASS" % [passed,total])
	quit(0 if passed == total else 1)
