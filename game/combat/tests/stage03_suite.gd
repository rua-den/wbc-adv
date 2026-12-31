extends SceneTree
const Model = preload("../battle.gd")
const Data = preload("../../data/battle_data.gd")
const Profile = preload("../../profile/profile.gd")
const ROSTER: Array[String] = ["neutrophil", "monocyte", "lymphocyte"]
var checks := 0
var fails := 0

func ok(value: bool, note: String) -> void:
	checks += 1
	if not value:
		fails += 1
		printerr("FAIL: ", note)

func _initialize() -> void:
	var expected := ["acid_amoeba","spirillum","coccus_cluster","violet_phage","fungal_spore","chitin_parasite","acid_matron","phage_tyrant","spore_colossus"]
	for tier in [1,2]:
		for seed_value in [104,271,313]:
			var sim := Model.new()
			var actors := {}
			var boss_waves := {}
			var waves := []
			var result := []
			var max_alive := 0
			var max_shots := 0
			var max_hazards := 0
			var warnings := {}
			var events := {"valid":true,"bursts":0}
			sim.battle_event.connect(func(e: Dictionary) -> void:
				match e.type:
					"spawn":
						actors[e.kind] = true
						if Data.ENEMIES[e.kind].role == "boss":
							boss_waves[e.kind] = waves.size() + 1
					"telegraph":
						warnings[e.id] = e
					"burst":
						if not warnings.has(e.id) or int(e.tick) != int(warnings[e.id].tick) + int(warnings[e.id].ticks):
							events.valid = false
						warnings.erase(e.id)
						events.bursts += 1
			)
			sim.wave_cleared.connect(func(w: int) -> void: waves.append(w))
			sim.run_finished.connect(func(won: bool) -> void: result.append(won))
			sim.set_perk_preset("defense")
			ok(sim.start_run(tier,ROSTER,5,seed_value,"stage03"),"stage03 starts")
			for i in 18000:
				sim.advance(0.05)
				var snap := sim.snapshot()
				var alive := 0
				for a: Dictionary in snap.actors:
					if a.side == "enemy" and a.hp > 0:
						alive += 1
				max_alive = maxi(max_alive,alive)
				max_shots = maxi(max_shots,snap.projectiles.size())
				max_hazards = maxi(max_hazards,snap.hazards.size())
				if not result.is_empty():
					break
			print("STAGE03 tier=",tier," seed=",seed_value," result=",result," waves=",waves," bosses=",boss_waves," core=",sim.snapshot().core_hp," bursts=",events.bursts)
			ok(result == [true] and waves == [1,2,3,4,5,6,7,8,9,10],"full clear")
			ok(actors.size() == 9 and expected.all(func(id): return actors.has(id)),"all nine enemy species")
			ok(boss_waves == {"acid_matron":4,"phage_tyrant":7,"spore_colossus":10},"boss wave route")
			ok(events.valid and events.bursts > 0 and max_alive <= Model.MAX_ENEMIES and max_shots <= Model.MAX_PROJECTILES and max_hazards <= 1,"telegraph and bounded simulation")
	var p := Profile.new()
	ok(p.open(100,"user://r03-qa-%d.json" % Time.get_ticks_usec()),"fresh profile")
	ok(p.max_tier("stage03") == 0 and not p.choose_stage("stage03",1,100),"locked initially")
	for stage in ["stage01","stage02","stage03"]:
		var run := p.begin_run(1,100,stage)
		ok(run > 0,"progression opens "+stage)
		for wave in range(1,11):
			ok(p.credit_wave(run,wave,100) > 0,"wave receipt")
		ok(p.credit_wave(run,10,100) == 0,"no duplicate payout")
	ok(p.max_tier("stage03") == 2 and p.data.stage3_bonus_mask == 1,"stage03 II unlocked")
	print("WBC Stage03: %d/%d PASS" % [checks-fails,checks])
	quit(0 if fails == 0 else 1)
