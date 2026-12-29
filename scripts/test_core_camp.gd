extends SceneTree

# Auto camp and drop walking from ktmcore state/camp against the GDScript
# originals: invites, wine with warnings, wood choice with replaced points,
# camp steps with progress and restarts, and the take/walk/reject decision.
const Camp = preload("res://src/game/camp.gd")
const CampOld = preload("../out/baseline/game/camp.gd")
const Loot = preload("res://src/game/loot.gd")
const LootOld = preload("../out/baseline/game/loot.gd")
const RUNS := 60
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
	func cells() -> Array: return [mask,SIDE,Vector2i(SIDE,SIDE)]
	func walkable(point:Vector2) -> bool:
		return KtmNavigation.new().walkable(cells(),point)

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("camp %s: %s != %s"%[label,actual,expected])

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 20016
	var items := {"1":{"DetailType":1,"ParticularType":49,"Name":"Rượu"},"2":{"DetailType":1,"ParticularType":60,"Name":"Bánh"},
		"3":{"DetailType":2,"ParticularType":50,"Name":"Khác"}}
	for run in RUNS:
		var tested := Camp.new()
		var plain := CampOld.new()
		plain.mirror = null
		expect(tested.mirror!=null,mode!="script","mirror")
		var terrain := Terrain.new()
		var blocked := {}
		for i in 20:
			blocked[Vector2i(rng.randi_range(0,12),rng.randi_range(0,12))] = true
		terrain.blocked = blocked
		var points := {}
		var now := 0
		var progress := false
		var dry := false
		for step in STEPS:
			now += rng.randi_range(0,900)
			var id := rng.randi_range(1,6)
			match rng.randi_range(0,4):
				0:
					points[id] = {1:id,2:[20016,20016,7][rng.randi_range(0,2)],3:"Gỗ",4:rng.randi_range(0,600),5:rng.randi_range(0,600)}
				1:
					points.erase(id)
				2:
					progress = rng.randi_range(0,1)==1
				3:
					if rng.randi_range(0,15)==0:
						var fight := rng.randi_range(0,2)
						tested.reset(fight)
						plain.reset(fight)
			var goods = null
			if rng.randi_range(0,3):
				goods = []
				for i in rng.randi_range(0,3):
					goods.append({1:rng.randi_range(1,9),2:rng.randi_range(1,4),9:rng.randi_range(0,2)})
			var nearby := {}
			for i in rng.randi_range(0,4):
				nearby[rng.randi_range(10,20)] = {34:[-1,1][rng.randi_range(0,1)]}
			var session := {"auto_config":{1:{14:rng.randi_range(0,1)},3:{8:rng.randi_range(0,1)}},"group_id":[-1,3][rng.randi_range(0,1)],
				"group_size":rng.randi_range(1,6),"nearby":nearby,"effects":[[0,378]] if rng.randi_range(0,5)==0 else [],
				"goods":goods,"zones":{1:{4:20022}} if rng.randi_range(0,3) else {}}
			# Khác bản gốc: hết rượu chỉ báo một lần, tới khi uống được rượu (KiemTheMobile#402).
			var wanted:Dictionary = plain.script_support(now,session,items)
			if wanted.has("wine"):
				dry = false
			elif wanted.has("notice"):
				if dry:
					wanted.erase("notice")
				dry = true
			expect(tested.support(now,session,items),wanted,"support")
			var hero := Vector2(rng.randi_range(0,600),rng.randi_range(0,600))
			var enabled := rng.randi_range(0,4)>0
			var idle := rng.randi_range(0,3)>0
			expect(tested.tick(now,enabled,idle,progress,hero,points,terrain),
				plain.script_tick(now,enabled,idle,progress,hero,points,terrain),"tick")
			expect([tested.busy(),tested.gather.approach],[plain.busy(),plain.gather.approach],"state")
			var drop := {} if rng.randi_range(0,5)==0 else {2:rng.randi_range(1,9),5:rng.randi_range(1,9),
				3:rng.randi_range(0,600),4:rng.randi_range(0,600)}
			var walker := Loot.new()
			var reference := LootOld.new()
			expect(walker.order(drop,hero,terrain),reference.script_order(drop,hero,terrain),"loot order")
			expect([walker.approach,walker.target_row],[reference.approach,reference.target_row],"loot target")
	if failures:
		print("FAIL camp %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS camp %s %d checks"%[mode,checks])
	quit()
