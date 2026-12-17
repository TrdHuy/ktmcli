extends SceneTree

# Resident facing and clip requests from ktmcore state/crowd against the
# GDScript crowd: seeded viewports with hidden actors, loads that succeed or
# fail, stale requests after a reset, and a cache changed by its host.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Crowd = preload("res://game/actors/crowd.gd")
const RUNS := 60
const STEPS := 200

var mode := Core.mode("scene")
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("crowd %s: %s != %s"%[label,actual,expected])

func state(crowd) -> Array:
	return [crowd.previous,crowd.clips.keys(),crowd.unavailable.keys(),crowd.pending,crowd.generation]

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 2250
	for run in RUNS:
		var tested := Crowd.new()
		var plain := Crowd.new()
		for crowd in [tested,plain]:
			crowd.reset(true,{})
		var waiting := []
		for step in STEPS:
			var items := []
			for i in rng.randi_range(0,6):
				var id := rng.randi_range(1,5)
				var actor := [id,rng.randi_range(1,2),rng.randi_range(0,1)==1]
				items.append({"actor":actor,"key":"%d/%d/%s"%[actor[1],rng.randi_range(0,1),["stand","walk","attack1"][rng.randi_range(0,2)]],
					"portal":rng.randi_range(0,5)==0,"prefs":[0,1,0,0,0,0,0,int(rng.randi_range(0,4)==0)]})
			var display := [0,1,0,0,0,0,0,0] if rng.randi_range(0,1) else []
			match rng.randi_range(0,5):
				0,1,2:
					var request := tested.next(items,display)
					expect(request,plain.script_next(items,display),"request")
					if request:
						waiting.append(request)
				3,4:
					if waiting:
						var request:Dictionary = waiting.pop_at(rng.randi_range(0,waiting.size()-1))
						var clip := {"frames":[1]} if rng.randi_range(0,3) else {}
						tested.complete(request,clip)
						plain.script_complete(request,clip)
				_:
					match rng.randi_range(0,3):
						0:
							for crowd in [tested,plain]:
								crowd.reset(true,{})
						1:
							var key:String = plain.unavailable.keys().pick_random() if plain.unavailable else ""
							tested.unavailable.erase(key)
							plain.unavailable.erase(key)
						_:
							var origin := Vector2(rng.randf_range(-500,500),rng.randf_range(-500,500))
							var hero := Vector2(rng.randf_range(-500,500),rng.randf_range(-500,500))
							var row := [1,2,"",origin.x,origin.y,0,false]
							var turned:int = Core.route("scene",&"KtmCrowd","crowd facing",func(core): return core.facing(hero,origin),
								Crowd.script_facing.bind(hero,row))
							expect(turned,Crowd.script_facing(hero,row),"facing")
			expect(state(tested),state(plain),"cache")
	if failures:
		print("FAIL crowd %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS crowd %s %d checks"%[mode,checks])
	quit()
