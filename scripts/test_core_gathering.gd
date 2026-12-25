extends SceneTree

# Gathering from ktmcore gameplay/interactions against the GDScript gathering:
# quest and camp clicks, progress windows, cancellations, walk goals through
# blocked terrain, and the field writes made by camp and the scene.
const Gathering = preload("res://src/game/gathering.gd")
const GatheringOld = preload("../out/baseline/game/gathering.gd")
const RUNS := 120
const STEPS := 200

var mode := "native"
var checks := 0
var failures := 0

class Terrain:
	const SIDE := 64
	var mask := PackedByteArray()
	var blocked := {}:
		set(cells):
			blocked = cells
			mask.resize(SIDE*SIDE)
			mask.fill(1)
			# A blocked cell covers two by two map cells.
			for cell in cells:
				for i in 4:
					mask[(cell.x*2+i%2)*SIDE+cell.y*2+i/2] = 0
	func ground() -> Array: return [mask,SIDE,Vector2i(SIDE,SIDE)]
	func walkable(point:Vector2) -> bool:
		return KtmNavigation.new().walkable(ground(),point)

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("gather %s: %s != %s"%[label,actual,expected])

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 20016
	for run in RUNS:
		var tested := Gathering.new()
		var plain := GatheringOld.new()
		var terrain := Terrain.new()
		var blocked := {}
		for i in 30:
			blocked[Vector2i(rng.randi_range(0,15),rng.randi_range(0,15))] = true
		terrain.blocked = blocked
		var points := {}
		# Some runs crowd many points at near-equal distances, past the
		# 16-row insertion sort, where tie order matters.
		var crowded := run%3==0
		if crowded:
			for id in range(1,41):
				var angle := rng.randf_range(0,TAU)
				var gap := rng.randf_range(60,63)
				points[id] = {1:id,2:20016,3:"Gỗ",4:300+int(cos(angle)*gap),5:300+int(sin(angle)*gap)}
		var now := 0
		for step in STEPS:
			now += rng.randi_range(0,900)
			if not crowded and rng.randi_range(0,3)==0:
				var id := rng.randi_range(1,8)
				if rng.randi_range(0,3)==0:
					points.erase(id)
				else:
					points[id] = {1:id,2:[20016,20016,7][rng.randi_range(0,2)],3:"Gỗ",4:rng.randi_range(0,600),5:rng.randi_range(0,600)}
			var hero := Vector2(300,300) if crowded else Vector2(rng.randi_range(0,600),rng.randi_range(0,600))
			match rng.randi_range(0,9):
				0:
					tested.begin_quest(now)
					plain.script_begin_quest(now)
				1:
					tested.stop_quest()
					plain.script_stop_quest()
				2:
					var event := {}
					match rng.randi_range(0,3):
						0:
							event = {1:2}
						1:
							event = {1:1,2:rng.randf_range(-1,5),3:rng.randf_range(0,6),4:["Đang thu thập",null][rng.randi_range(0,1)]}
						_:
							event = {}
					var dt := rng.randf_range(0,0.1)
					expect(tested.update(event,dt),plain.script_update(event,dt),"update")
				3:
					if rng.randi_range(0,5)==0:
						tested.clear()
						plain.script_clear()
					else:
						tested.reset_progress()
						plain.script_reset_progress()
				4:
					# Camp and the scene write these fields directly.
					var id := rng.randi_range(-1,8)
					tested.approach = id
					plain.approach = id
					tested.next_click = now
					plain.next_click = now
				_:
					var code:int = [20016,7][rng.randi_range(0,1)]
					var busy := rng.randi_range(0,5)==0
					expect(tested.tick(now,code,hero,points,busy,terrain),plain.script_tick(now,code,hero,points,busy,terrain),"tick")
			expect(tested.pending_click(),plain.script_pending_click(),"pending")
			expect(tested.state(),plain.state(),"state")
	if failures:
		print("FAIL gathering %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS gathering %s %d checks"%[mode,checks])
	quit()
