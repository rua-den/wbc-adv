extends SceneTree
## Compare exact pre-selection behavior against the frozen V0.3A source.
## Can run unchanged against that source using this script's absolute path.
const Model = preload("res://game/combat/battle.gd")
const STARTER: Array[String]=["neutrophil","monocyte","lymphocyte"]
const AREA: Array[String]=["neutrophil","lymphocyte","eosinophil"]
const SUPPORT: Array[String]=["monocyte","lymphocyte","basophil"]
const ROSTERS := [STARTER,AREA,SUPPORT]

func _initialize()->void:
	var result: Array[Dictionary]=[]
	for stage in ["stage01","stage02"]:
		for tier in [1,2]:
			for seed in [104,271,313]:
				for roster in ROSTERS:
					result.append(_run(stage,tier,seed,roster))
	print("PREOFFER_JSON ",JSON.stringify(result))
	quit(0)

func _run(stage:String,tier:int,seed:int,roster:Array[String])->Dictionary:
	var model:=Model.new()
	var es:=HashingContext.new()
	var ss:=HashingContext.new()
	es.start(HashingContext.HASH_SHA256)
	ss.start(HashingContext.HASH_SHA256)
	model.battle_event.connect(func(e:Dictionary)->void:es.update(var_to_bytes(e)))
	assert(model.start_run(tier,roster,0,seed,stage))
	var ticks:=0
	for _i in range(20000):
		model.advance(0.05)
		ticks+=1
		var state:=model.snapshot()
		# Card metadata is intentionally new only at this initial offer.
		if state.phase=="perk":
			state.erase("perk_choices")
			ss.update(var_to_bytes(state))
			break
		ss.update(var_to_bytes(state))
		if state.phase=="result":
			break
	return {"stage":stage,"tier":tier,"seed":seed,"roster":roster,"ticks":ticks,"phase":model.snapshot().phase,"events":es.finish().hex_encode(),"snapshots":ss.finish().hex_encode()}
