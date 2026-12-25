extends SceneTree

# Effect sampling, terrain dimming and attached visibility from ktmcore
# gameplay/feedback against the GDScript effect state: jobs with missing
# fields, uneven frame times, loops, hidden owners and terrain zones.
const Fx = preload("res://src/game/actors/effect_state.gd")
const FxOld = preload("../out/baseline/game/actors/effect_state.gd")
const RUNS := 400
const STEPS := 120

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("effect %s: %s != %s"%[label,actual,expected])

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	for run in RUNS:
		var job := {"age":0.0} if rng.randi_range(0,1) else {"age":0.0,"next_frame":0.0,"slot":-1}
		if rng.randi_range(0,2)==0:
			job.sample_age = rng.randf_range(0,0.3)
		var side := rng.randi_range(0,6)
		var zones := PackedByteArray()
		for i in side*side+(1 if rng.randi_range(0,9)==0 else 0):
			zones.append(rng.randi_range(0,3))
		var count := rng.randi_range(0,8)
		var looping := rng.randi_range(0,1)==1
		var duration:float = [1.0,0.5,rng.randf_range(0.1,2.0)][rng.randi_range(0,2)]
		var plain := job.duplicate()
		for step in STEPS:
			var dt:float = [1.0/60.0,0.2,0.05,rng.randf_range(0,0.4)][rng.randi_range(0,3)]
			match rng.randi_range(0,3):
				0:
					expect(Fx.due(job,dt),FxOld.script_due(plain,dt),"due")
				1:
					var point := Vector2(rng.randf_range(-20,side*20+20),rng.randf_range(-20,side*20+20))
					job.point = point
					plain.point = point
					Fx.terrain(job,dt,zones,side)
					FxOld.script_terrain(plain,dt,zones,side)
				2:
					var hide := rng.randi_range(0,2)==0
					var alpha:float = [1.0,0.5,rng.randf()][rng.randi_range(0,2)]
					expect(Fx.attached(job,dt,hide,alpha),FxOld.script_attached(plain,dt,hide,alpha),"attached")
				_:
					expect(Fx.sample(job,count,looping,dt,duration),FxOld.script_sample(plain,count,looping,dt,duration),"sample")
			expect(job,plain,"job")
	if failures:
		print("FAIL effect_state %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS effect_state %s %d checks"%[mode,checks])
	quit()
