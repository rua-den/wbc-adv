extends SceneTree
## Stage03 signature boundary probes. Full earned routes are independently tested.
const Model = preload("../battle.gd")
const STARTER: Array[String] = ["neutrophil", "monocyte", "lymphocyte"]
var checks := 0
var failures := 0

func ok(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ", message)

func fixture(kind: String, phase: int, stage_id := "stage03") -> Dictionary:
	var b := Model.new()
	assert(b.start_run(1, STARTER, 0, 104, stage_id))
	var boss: Dictionary = b._make_actor(kind, "enemy", Vector2(180,100))
	b._actors.append(boss)
	boss.boss_stage = phase
	boss.hp = boss.max_hp if phase == 1 else floori(float(boss.max_hp) / 2.0)
	boss.boss_cd = 1
	b._actors[0].pos = Vector2(100,200)
	b._actors[1].pos = Vector2(180,200)
	b._actors[2].pos = Vector2(260,200)
	var events: Array[Dictionary] = []
	b.battle_event.connect(func(e: Dictionary) -> void: events.append(e))
	return {"b":b, "boss":boss, "events":events}

func cast(f: Dictionary, expected: Vector2, side: int, duration: int, radius: int, name: String) -> Dictionary:
	var b: Battle = f.b
	f.boss.boss_cd = 1
	b._step_boss(f.boss, Vector2(180,200))
	var queued: Array = b.snapshot().hazards
	ok(queued.size() == 1, name + " one warning")
	var warning: Dictionary = f.events.back()
	ok(warning.type == "telegraph" and warning.pos == expected and warning.pattern_side == side, name + " fixed placement")
	ok(warning.ticks == duration and warning.radius == radius, name + " unchanged duration/radius")
	var h: Dictionary = queued.front()
	ok(h.pos == expected and h.radius == radius and h.duration == duration and h.remaining == duration, name + " snapshot geometry")
	return h

func expire(f: Dictionary, h: Dictionary) -> void:
	var b: Battle = f.b
	var count: int = f.events.size()
	f.boss.boss_cd = 1
	b._step_boss(f.boss, Vector2(180,200)) # A live warning cannot be overwritten.
	ok(b.snapshot().hazards.size() == 1 and f.events.size() == count, "one-authority guard")
	for i in range(int(h.duration)-1):
		b._step_hazards()
	ok(b.snapshot().hazards.size() == 1, "warning stays until last tick")
	b._step_hazards()
	var burst: Dictionary = {}
	for e: Dictionary in f.events:
		if e.type == "burst" and e.id == h.id:
			burst = e
	ok(b.snapshot().hazards.is_empty() and not burst.is_empty() and burst.pos == h.pos and burst.radius == h.radius, "same warning/burst geometry")

func _initialize() -> void:
	for phase in [1,2]:
		var duration := 26 if phase == 1 else 22
		var radius := 34 if phase == 1 else 42
		var matron := fixture("acid_matron",phase)
		var h := cast(matron,Vector2(180,200),0,duration,radius,"Matron phase %d"%phase)
		var hp_before: int = matron.b._actors[1].hp
		matron.b._actors[0].pos = Vector2(20,20)
		matron.b._actors[2].pos = Vector2(340,420)
		expire(matron,h)
		ok(matron.b._actors[1].hp < hp_before, "Actual fixed center affected ally")
		var phage := fixture("phage_tyrant",phase)
		h = cast(phage,Vector2(100,200),0,duration,radius,"Phage lower ID tie phase %d"%phase)
		var former: int = phage.b._actors[0].hp
		var enters: int = phage.b._actors[1].hp
		phage.b._actors[0].pos = Vector2(340,420)
		phage.b._actors[1].pos = Vector2(100,200)
		phage.b._actors[2].pos = Vector2(340,20)
		expire(phage,h)
		ok(phage.b._actors[0].hp == former and phage.b._actors[1].hp < enters, "Phage warning does not track departed target")
		var fallback := fixture("phage_tyrant",phase)
		fallback.b._actors[0].hp = 0
		fallback.b._actors[1].pos = Vector2(10,430)
		fallback.b._actors[2].pos = Vector2(345,430)
		h = cast(fallback,Vector2(180,200),0,duration,radius,"Phage dead/out-of-reach fallback")
		expire(fallback,h)
		var colossus := fixture("spore_colossus",phase)
		h = cast(colossus,Vector2(154,200),-1,duration,radius,"Colossus first phase %d"%phase)
		expire(colossus,h)
		h = cast(colossus,Vector2(206,200),1,duration,radius,"Colossus second phase %d"%phase)
		expire(colossus,h)
	# New-run boss side starts left; a phase transition doesn't reset its sequence.
	var sweep := fixture("spore_colossus",1)
	var first := cast(sweep,Vector2(154,200),-1,26,34,"Sweep phase1 before phase transition")
	expire(sweep,first)
	sweep.boss.hp = floori(float(sweep.boss.max_hp) / 2.0)
	var second := cast(sweep,Vector2(206,200),1,22,42,"Sweep phase2 retains alternating side")
	expire(sweep,second)
	# Core fallback when every living ally is outside reach; physical resolution
	# still uses the same disc and damages the actual core once.
	var core := fixture("phage_tyrant",1)
	core.boss.pos = Vector2(180,300)
	core.b._actors[0].pos = Vector2(20,100)
	core.b._actors[1].hp = 0
	core.b._actors[2].pos = Vector2(340,100)
	core.b._step_boss(core.boss, Model.CORE_POS)
	var core_hazard: Dictionary = core.b.snapshot().hazards.front()
	ok(core_hazard.pos == Model.CORE_POS and core_hazard.radius == 34,"Phage explicit core fallback")
	var core_before: int = core.b.snapshot().core_hp
	for i in range(int(core_hazard.duration)):
		core.b._step_hazards()
	ok(core.b.snapshot().core_hp == core_before - core_hazard.damage, "Single authored burst damages core")
	# Legacy stage02 behavior is deliberately unchanged.
	var old := fixture("boss",1,"stage02")
	first = cast(old,Vector2(180,200),0,24,35,"Legacy phase1 centered")
	expire(old,first)
	old.boss.hp = floori(float(old.boss.max_hp) / 2.0)
	second = cast(old,Vector2(154,200),-1,20,40,"Legacy phase2 left")
	expire(old,second)
	print("WBC R04 boss signatures: %d/%d PASS" % [checks-failures,checks])
	quit(0 if failures == 0 else 1)
