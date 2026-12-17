extends SceneTree

# Floating combat text from ktmcore gameplay/feedback against the GDScript
# hits: bursts per target, the 100 ms interval, full pools, leaders, monsters
# that die or leave, actors forgotten by the scene and turn order.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Hits = preload("res://game/hits.gd")
const RUNS := 80
const STEPS := 300

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("hits %s: %s != %s"%[label,actual,expected])

func spot(rng:RandomNumberGenerator) -> Vector2:
	return Vector2(rng.randi_range(-400,400),rng.randi_range(-400,400))

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 783
	for run in RUNS:
		var tested := Hits.new()
		var plain := Hits.new()
		plain.mirror = null
		var now := 0
		var players := {}
		var monsters := {}
		var fallen := {}
		for step in STEPS:
			now += rng.randi_range(0,120)
			for i in rng.randi_range(0,6 if run%4 else 600):
				var target := rng.randi_range(1,12)
				var event := {"target":target,"kind":rng.randi_range(0,6),"amount":rng.randi_range(0,99999),
					"show":rng.randi_range(0,9)>0,"taken":rng.randi_range(0,3)==0,"leader":rng.randi_range(0,5)==0,
					"monster":target>6}
				var point := spot(rng)
				tested.queue(event,point)
				plain.queue(event,point)
			match rng.randi_range(0,5):
				0:
					var id := rng.randi_range(1,12)
					tested.forget(id)
					plain.forget(id)
				1:
					var id := rng.randi_range(7,12)
					if monsters.has(id):
						fallen[id] = monsters[id]
						monsters.erase(id)
					else:
						monsters[id] = {"point":spot(rng)}
						fallen.erase(id)
				2:
					players[rng.randi_range(1,6)] = {"point":spot(rng)}
				3:
					if rng.randi_range(0,40)==0:
						tested.clear()
						plain.clear()
			var hero = spot(rng) if rng.randi_range(0,3) else null
			var turns = null
			if rng.randi_range(0,1):
				turns = []
				for i in rng.randi_range(0,12):
					turns.append(rng.randi_range(1,12))
				if rng.randi_range(0,1):
					# The scene passes its turn set as a Dictionary.
					var keyed := {}
					for id in turns:
						keyed[id] = true
					turns = keyed
			var origin := spot(rng)
			expect(tested.advance(now,origin,hero,players,monsters,fallen,turns),
				plain.script_advance(now,origin,hero,players,monsters,fallen,turns),"advance")
	if failures:
		print("FAIL hits %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS hits %s %d checks"%[mode,checks])
	quit()
