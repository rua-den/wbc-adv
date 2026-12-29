extends SceneTree
## Actual fixed-tick role effects, boundary probes, and seeded 9-choice matrix.
const Model = preload("res://game/combat/battle.gd")
const Data = preload("res://game/data/battle_data.gd")
const STARTER: Array[String] = ["neutrophil", "monocyte", "lymphocyte"]
const AREA: Array[String] = ["neutrophil", "lymphocyte", "eosinophil"]
const SUPPORT: Array[String] = ["monocyte", "lymphocyte", "basophil"]
const ROSTERS := {"starter":STARTER, "area":AREA, "support":SUPPORT}
const FIRST := ["surge","bulwark","tempo"]
const SECOND := ["precision","aegis","flow"]
const FAMILY := ["attack","defense","balanced"]
const MODES := [
	{"stage":"stage01","tier":1,"rank":0},
	{"stage":"stage01","tier":2,"rank":5},
	{"stage":"stage02","tier":1,"rank":1},
	{"stage":"stage02","tier":2,"rank":5},
]
const SEEDS := [104,271,313]
var checks := 0
var fails := 0


func _initialize() -> void:
	_cards()
	_attack()
	_defense()
	_tempo()
	if "--unit-only" in OS.get_cmdline_user_args():
		print("WBC synergy unit: %d/%d PASS" % [checks-fails,checks])
		quit(1 if fails else 0)
		return
	var rows: Array[Dictionary] = []
	for mode: Dictionary in MODES:
		for roster_id: String in ROSTERS:
			for seed: int in SEEDS:
				for i in range(3):
					for j in range(3):
						var row := _run(mode, ROSTERS[roster_id], seed, i, j)
						row["roster"] = roster_id
						rows.append(row)
						_check(row.valid, "matrix: %s %s %d %s/%s" % [mode,roster_id,seed,FIRST[i],SECOND[j]])
						if (roster_id=="starter" and mode.tier==1 and i==2 and j==2) or (mode.tier==2 and roster_id=="starter" and i==1 and j==1) or (mode.stage=="stage02" and mode.tier==2 and roster_id=="support" and i==2 and j==2):
							_check(row.won, "preserve old unattended/qualified clear gate")
	print("SYNERGY_MATRIX_JSON ", JSON.stringify(rows))
	for i in range(3):
		for j in range(3):
			var mode: Dictionary = MODES[3]
			var normal := _run(mode,SUPPORT,104,i,j,1,0.051)
			var medium := _run(mode,SUPPORT,104,i,j,2,0.217)
			var fast := _run(mode,SUPPORT,104,i,j,4,1.0)
			_check(normal.valid and medium.valid and fast.valid and normal.events == medium.events and normal.events == fast.events
				and normal.ticks == medium.ticks and normal.ticks == fast.ticks and normal.summary == medium.summary and normal.summary == fast.summary,
				"fixed-tick events and proc summaries equal at ×1/2/4 %s/%s" % [FIRST[i],SECOND[j]])
	print("WBC synergies: %d/%d PASS" % [checks-fails,checks])
	quit(1 if fails else 0)


func _cards() -> void:
	for i in range(3):
		for j in range(3):
			var sim := Model.new()
			assert(sim.start_run(1,STARTER,0,104))
			_check(not sim.snapshot().has("synergy_summary"), "summary absent until first real selection")
			sim._wave = 3
			sim._complete_wave()
			var initial := sim.snapshot()
			_check(initial.perk_choices.size()==3 and initial.perk_remaining==10.0 and not initial.has("synergy_summary"), "W3 exactly three previews; no premature summary")
			_check(not sim.choose_perk(SECOND[j]), "W6 id rejected at W3")
			_check(sim.choose_perk(FIRST[i]) and not sim.choose_perk(FIRST[i]), "selection succeeds once")
			sim._wave = 6
			sim._complete_wave()
			var s := sim.snapshot()
			for k in range(3):
				var option: Dictionary = s.perk_choices[k]
				_check(option.id==SECOND[k] and option.family==FAMILY[k] and option.preset==FAMILY[k] and option.rank==(2 if k==i else 1) and option.description==option.base_description+"\n"+Data.SYNERGY_DESCRIPTIONS[option.family][option.rank], "actual projected rank and copy")
			_check(sim.choose_perk(SECOND[j]), "valid W6 choice")
			var rank_sum := 0
			var summary: Dictionary = sim.snapshot().synergy_summary
			for k in range(3):
				var expect := int(k==i)+int(k==j)
				_check(summary[FAMILY[k]].rank==expect and summary[FAMILY[k]].procs==0 and summary[FAMILY[k]].amount==0, "ranks and confirmed counters disjoint")
				rank_sum+=int(summary[FAMILY[k]].rank)
			_check(rank_sum==2 and sim._bonus_damage==24*int(i==0)+27*int(j==0) and sim._bonus_guard==20*int(i==1)+24*int(j==1) and sim._bonus_tempo==15*int(i==2)+17*int(j==2), "exact locked base floors")
			summary.attack.rank=99
			_check(sim.snapshot().synergy_summary.attack.rank != 99, "snapshot cannot mutate synergy authority")
			assert(sim.start_run(1,STARTER,0,104))
			_check(not sim.snapshot().has("synergy_summary") and sim._synergies.attack.rank==0 and sim._defense_ready_tick==0 and sim._balanced_ready_tick==0, "new run resets rank, effects and deadlines")


func _fixture(family: String, rank: int) -> RefCounted:
	var sim := Model.new()
	assert(sim.start_run(1,STARTER,0,104))
	sim._synergies[family].rank = rank
	return sim


func _enemy(sim: RefCounted, hp: int) -> Dictionary:
	var actor: Dictionary = sim._make_actor("rod","enemy", Vector2(100,100))
	actor.hp=hp
	actor.max_hp=hp
	sim._actors.append(actor)
	return actor


func _attack() -> void:
	for rank in [1,2]:
		var sim := _fixture("attack",rank)
		var target := _enemy(sim,1000)
		var events: Array[Dictionary] = []
		sim.battle_event.connect(func(e:Dictionary)->void: events.append(e))
		sim._game_tick=10
		sim._damage(target.id,100,1)
		sim._game_tick=49
		sim._damage(target.id,100,1)
		_check(target.synergy_mark_tick==10 and target.hp==800, "same-source does not refresh nor amplify")
		sim._game_tick=50
		sim._damage(target.id,100,2)
		var extra := 25 if rank==1 else 42
		_check(target.hp==700-extra and sim._synergies.attack.procs==1 and sim._synergies.attack.amount==extra and target.synergy_attack_ready==90, "inclusive 40-tick distinct hit applies exact rank bonus")
		_check(events[-1].type=="synergy" and events[-1].amount==extra and events[-2].type=="hit" and events[-2].amount==100+extra and events[-1].target_id==target.id, "confirmed bonus produces only one authoritative hit")
		sim._game_tick=89
		sim._damage(target.id,50,1)
		_check(not target.has("synergy_mark_tick"), "per-target lock blocks marks until deadline")
		sim._game_tick=90
		sim._damage(target.id,25,1)
		_check(target.synergy_mark_source==1 and target.synergy_mark_tick==90, "mark ready exactly on deadline")
		sim._game_tick=131
		sim._damage(target.id,25,2)
		_check(target.synergy_mark_source==2 and target.synergy_mark_tick==131 and sim._synergies.attack.procs==1, "expired mark cannot amplify")
		var separate := _enemy(sim,110)
		sim._damage(separate.id,50,1)
		sim._damage(separate.id,60,2)
		_check(separate.hp==0 and sim._synergies.attack.procs==1 and not separate.has("synergy_mark_tick"), "base lethal receives no false proc; dead marks cleared")
		var lethal := _enemy(sim,150)
		sim._damage(lethal.id,50,2)
		sim._get_actor(2).hp=0 # A projectile cast before the allied source died is still real.
		sim._damage(lethal.id,80,1)
		var actual := mini(20,roundi(80*extra/100.0))
		_check(lethal.hp==20-actual and sim._synergies.attack.amount==extra+actual, "separate enemy has own lock and actual extra HP loss clipped")
		var dead_source := _enemy(sim,150)
		sim._damage(dead_source.id,50,1)
		sim._damage(dead_source.id,80,2)
		_check(sim._synergies.attack.procs==3 and not dead_source.has("synergy_mark_tick"), "legitimate in-flight damage from dead ally still counts")


func _defense() -> void:
	for rank in [1,2]:
		var sim := _fixture("defense",rank)
		var target: Dictionary = sim._get_actor(1)
		target.pos = Vector2(100,100)
		sim._get_actor(2).pos = Vector2(196,100)
		sim._get_actor(3).pos = Vector2(100,196)
		var events: Array[Dictionary] = []
		sim.battle_event.connect(func(e:Dictionary)->void: events.append(e))
		sim._game_tick=10
		sim._damage(1,20,4)
		var delta := 8 if rank==1 else 14
		var cd := 60 if rank==1 else 40
		_check(target.shield==delta and sim._defense_ready_tick==10+cd and events[-1].id==2 and events[-2].type=="shield" and events[-2].amount==delta, "closest living equal-distance donor stable ID, shield event total and actual delta")
		sim._game_tick=10+cd-1
		sim._damage(3,10,4)
		_check(sim._synergies.defense.procs==1 and sim._get_actor(3).shield==0, "global shared guard deadline blocks another target")
		sim._game_tick+=1
		sim._get_actor(2).hp=0
		sim._get_actor(3).pos = Vector2(197,100)
		sim._damage(1,50,4)
		_check(sim._synergies.defense.procs==1, "dead and out-of-range donors cannot grant")
		sim._get_actor(3).pos=Vector2(196,100)
		sim._damage(1,1,4)
		_check(sim._synergies.defense.procs==2 and sim._synergies.defense.amount==2*delta and events[-1].id==3, "range inclusive, effect with one eligible donor")

	var sim := _fixture("defense",2)
	var target: Dictionary = sim._get_actor(1)
	target.pos=Vector2(100,100)
	sim._get_actor(2).pos=Vector2(120,100)
	target.shield=36
	sim._damage(1,1,4)
	_check(sim._synergies.defense.procs==0 and sim._defense_ready_tick==0 and target.shield==35, "fully absorbed hit cannot proc or consume cooldown")
	target.hp=1
	sim._damage(1,100,4)
	_check(target.hp==0 and sim._synergies.defense.procs==0, "dead ally receives no shield")
	target.hp=100
	target.shield=32
	sim._try_defense_synergy(target)
	_check(target.shield==36 and sim._synergies.defense.amount==4, "near cap records only actual shield gained")


func _tempo() -> void:
	for rank in [1,2]:
		var sim := _fixture("balanced",rank)
		var a: Dictionary = sim._get_actor(2)
		var b: Dictionary = sim._get_actor(3)
		a.cooldown=10
		b.cooldown=10
		sim._game_tick=5
		sim._damage(_enemy(sim,1).id,1,1)
		var delta := 6 if rank==1 else 10
		var cd := 40 if rank==1 else 30
		_check(a.cooldown==10-delta and b.cooldown==10 and sim._synergies.balanced.amount==delta, "equal largest cooldown prefers smallest other ID")
		sim._game_tick=5+cd-1
		sim._damage(_enemy(sim,1).id,1,2)
		_check(sim._synergies.balanced.procs==1 and b.cooldown==10, "shared kill cooldown applies across sources")
		sim._game_tick+=1
		a.hp=0
		b.cooldown=2
		sim._get_actor(1).hp=0
		sim._damage(_enemy(sim,1).id,1,1)
		_check(b.cooldown==0 and sim._synergies.balanced.amount==delta+2 and sim._synergies.balanced.procs==2, "dead projectile source counts, recipient alive, reduction clipped")
		sim._game_tick+=cd
		sim._damage(_enemy(sim,1).id,1,1)
		_check(sim._synergies.balanced.procs==2 and sim._balanced_ready_tick==5+2*cd, "zero remaining cooldown does not consume a new proc")


func _run(mode: Dictionary, roster: Array[String], seed: int, first: int, second: int, speed := 4, delta := 1.0) -> Dictionary:
	var sim := Model.new()
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	var finals: Array[bool] = []
	var waves: Array[int] = []
	var observed := {"attack": {"procs":0,"amount":0},"defense":{"procs":0,"amount":0},"balanced":{"procs":0,"amount":0}}
	var limits := {"valid":true,"enemy":0,"shot":0,"hazard":0}
	# Disconnect the self-capturing observer to avoid RefCounted cycles
	# in this high-volume test; gameplay uses separate view listeners.
	var observe := func(e: Dictionary)->void:
		trace.update(var_to_bytes(e))
		if e.type=="synergy":
			limits.valid=limits.valid and e.amount>0 and e.rank>=1 and e.rank<=2 and e.id>=1 and e.id<=3 and e.target_id>0
			observed[e.family].procs+=1
			observed[e.family].amount+=int(e.amount)
		limits.enemy=maxi(limits.enemy,sim._enemy_count())
		limits.shot=maxi(limits.shot,sim._shots.size())
		limits.hazard=maxi(limits.hazard,sim._hazards.size())
	sim.battle_event.connect(observe)
	sim.wave_cleared.connect(func(w:int)->void: waves.append(w))
	sim.run_finished.connect(func(won:bool)->void: finals.append(won))
	sim.set_speed(speed)
	assert(sim.start_run(mode.tier,roster,mode.rank,seed,mode.stage))
	for i in range(30000):
		sim.advance(delta)
		if sim._phase=="perk":
			assert(sim.choose_perk(FIRST[first] if sim._wave==3 else SECOND[second]))
		if not finals.is_empty():
			break
	var state := sim.snapshot()
	var valid: bool = limits.valid and limits.enemy<=Model.MAX_ENEMIES and limits.shot<=Model.MAX_PROJECTILES and limits.hazard<=1 and finals.size()==1
	if finals==[true]:
		valid=valid and waves==[1,2,3,4,5,6,7,8,9,10] and state.core_hp>0 and state.picked_perks==[FIRST[first],SECOND[second]]
	else:
		valid=valid and state.core_hp==0 and waves.size()<10
	var summary: Dictionary = state.get("synergy_summary",{})
	for family: String in FAMILY:
		var entry: Dictionary = summary.get(family,{"rank":0,"procs":0,"amount":0})
		valid=valid and entry.procs==observed[family].procs and entry.amount==observed[family].amount
		if entry.rank>0:
			valid=valid and entry.procs>0
	sim.battle_event.disconnect(observe)
	return {"mode":mode,"seed":seed,"first":FIRST[first],"second":SECOND[second],"valid":valid,"won":finals==[true],"ticks":state.battle_tick,"core":state.core_hp,"summary":summary,"events":trace.finish().hex_encode(),"caps":[limits.enemy,limits.shot,limits.hazard]}


func _check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		fails+=1
		printerr("FAIL ",message)
