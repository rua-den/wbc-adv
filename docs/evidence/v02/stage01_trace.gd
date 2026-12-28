extends SceneTree
## Golden Stage01 parity. Run from repo root with an isolated XDG_DATA_HOME.
const Model = preload("res://game/combat/battle.gd")
const STARTER: Array[String] = ["neutrophil", "monocyte", "lymphocyte"]
const SUPPORT: Array[String] = ["basophil", "monocyte", "eosinophil"]

func _initialize() -> void:
	var results := []
	for seed: int in [104,271,313]:
		results.append(_run(1,0,seed,"balanced",STARTER))
		results.append(_run(2,0,seed,"balanced",STARTER))
		results.append(_run(2,5,seed,"defense",STARTER))
	results.append(_run(1,0,104,"defense",SUPPORT))
	print("STAGE01_TRACE_JSON ",JSON.stringify(results))
	quit(0)

func _run(tier: int, rank: int, seed: int, preset: String, roster: Array[String]) -> Dictionary:
	var sim := Model.new()
	var events := HashingContext.new()
	events.start(HashingContext.HASH_SHA256)
	var snapshots := HashingContext.new()
	snapshots.start(HashingContext.HASH_SHA256)
	var waves: Array[int] = []
	var results: Array[bool] = []
	sim.battle_event.connect(func(event:Dictionary)->void:
		var normalized := event.duplicate(true)
		normalized.erase("stage_id")
		events.update(var_to_bytes(normalized)))
	sim.wave_cleared.connect(func(w:int)->void: waves.append(w))
	sim.run_finished.connect(func(w:bool)->void: results.append(w))
	sim.set_speed(1)
	sim.set_perk_preset(preset)
	assert(sim.start_run(tier,roster,rank,seed))
	for i in range(18000):
		sim.advance(0.05)
		var snap := sim.snapshot()
		snap.erase("stage_id")
		snapshots.update(var_to_bytes(snap))
		if not results.is_empty():
			break
	assert(results.size()==1)
	var final := sim.snapshot()
	return {"tier":tier,"rank":rank,"seed":seed,"preset":preset,"roster":roster,"waves":waves,"win":results[0],"ticks":final.battle_tick,"core":final.core_hp,"events_sha256":events.finish().hex_encode(),"snapshots_sha256":snapshots.finish().hex_encode()}
