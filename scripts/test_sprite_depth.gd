extends SceneTree

const Sprites = preload("res://src/game/stage/sprites.gd")
const Shade = preload("res://src/game/opacity.gd")
const Background = preload("res://src/game/character_background.gd")
const Crowd = preload("res://src/game/stage/crowd.gd")
const Action = preload("res://src/game/monster_action.gd")
const Overlays = preload("res://src/game/stage/overlays.gd")
const ORIGIN := Vector2(0,400)
const NEAR := Vector2(50,100)
const FAR := Vector2(50,150)

func _init():
	var zones := PackedByteArray()
	var a := Shade.new(100)
	var b := Shade.new(100)
	var bg := Background.new()
	bg.samples[7] = {"terrain_due":false}
	bg.apply_opacity(7,a,299,NEAR,zones,0)
	assert(a.depth==0.0)
	bg.samples[7].terrain_due = true
	bg.apply_opacity(7,a,300,NEAR,zones,0)
	b.sample(300,FAR,zones,0)
	assert(a.depth==100 and b.depth==150)
	check_crossing(a,b,false)
	# The far actor moves sideways. Its position assignment clears its Z,
	# even though the projected Y has not changed.
	b.sample(301,FAR+Vector2.RIGHT,zones,0)
	assert(b.depth==0.0)
	check_crossing(a,b,true)
	b.sample(499,FAR,zones,0)
	check_crossing(a,b,true)
	b.sample(500,FAR,zones,0)
	check_crossing(a,b,false)
	b.sample(501,FAR,zones,0,true)
	assert(b.depth==0)
	bg.apply_opacity(7,a,501,NEAR,zones,0,true)
	assert(a.depth==0)
	check_crossing(a,b,false)
	print("PASS role depth spawn, crossing, repeated coordinate writes and 199/200 ms")
	check_crowd(zones)
	check_attached()
	check_actor_layers()
	check_front_parts()
	quit()

func check_crossing(a,b,front:bool):
	var near := Vector2(50,300)
	var far := Vector2(51,250)
	var queue := [[near,null,a.depth],[far,{"id":7,"depth":b.depth}]]
	Sprites.order(queue,ORIGIN,{})
	assert(queue[1][0]==(far if front else near))
	assert(queue[0][0]==(near if front else far))

func check_crowd(zones:PackedByteArray):
	var crowd := Crowd.new()
	crowd.live = true
	crowd.units = [[3,35,"",10,50,0,false],[4,36,"",0,0,0,true]]
	var residents := preload("res://src/game/resident_opacity.gd").new()
	residents.replace(crowd.units,0)
	crowd.portals.reset(true,[[6,"",30,60,1]],null,0)
	var shade := Shade.new(0)
	crowd.moving[4] = {"point":NEAR,"motion":{"facing":2},"conditions":{"opacity":shade}}
	for t in [199,200]:
		residents.sample(t,zones,0)
		crowd.looks = residents.looks()
		crowd.portals.tick(t,zones,0)
		shade.sample(t,NEAR,zones,0)
		Action.show(crowd.moving[4])
		var rows := crowd.visible(Rect2(0,0,400,400),ORIGIN)
		assert(rows.size()==3)
		assert(rows[0].depth==(60 if t==200 else 0))
		assert(rows[1].depth==(50 if t==200 else 0))
		assert(rows[2].depth==(100 if t==200 else 0))
	crowd.fallen[4] = {"row":crowd.units.pop_back(),"point":NEAR,"motion":{"facing":2},"opacity":shade}
	Action.show(crowd.fallen[4])
	crowd.moving.clear()
	assert(crowd.visible(Rect2(0,0,400,400),ORIGIN).back().depth==100)
	print("PASS depth on portals, stationary NPCs, walking and fallen monsters")

func check_attached():
	var layer := {"effect":true,"owner":7,"ground":false,"point":FAR}
	var lower:Dictionary = layer.merged({"ground":true},true)
	var queue := [[Vector2(0,300),null,100.0],[Vector2(0,250),{"depth":0.0}]]
	Overlays.effects(queue,[lower,layer],ORIGIN)
	Sprites.order(queue,ORIGIN,{7:0.0})
	assert(queue[0][1]==null and queue[1][1]==lower and queue[3][1]==layer)
	assert(layer.point==FAR and lower.point==FAR)
	print("PASS attached effect sort with unchanged physical coordinates")

# Unity puts a body cast effect at part rank 9 (EffectAnimation2D.cs:211) and
# each part at its rank (CharacterAnimation2D.cs:766). Rank 10, for example the
# right weapon of RangeWPuncture facing 2, is drawn over the effect.
func check_front_parts():
	var box := [0,0,4,4,0,-120]
	var parts := []
	for rank in 11:
		parts.append([rank,null,box.duplicate(),rank])
	parts[10][2][5] = -140
	var effect := {"effect":true,"owner":7,"ground":false,"point":NEAR}
	var ground:Dictionary = effect.merged({"ground":true},true)
	var queue := [[Vector2(0,300),{"parts":parts,"title":"Bot"},100.0]]
	Overlays.effects(queue,[effect,ground],ORIGIN)
	Sprites.order(queue,ORIGIN,{7:100.0})
	var drawn := queue.map(drawn_as)
	assert(drawn==["ground",range(10),"fx",[10]],str(drawn))
	# One name, above the highest part of the whole role.
	assert(queue[1][1].has("unlabeled") and not queue[3][1].has("unlabeled") and queue[3][1].top==-140)
	assert(parts.size()==11)
	# No part above rank 9: the role stays one unit under the effect.
	var plain := [[Vector2(0,300),{"parts":parts.slice(0,10),"title":"Bot"},100.0]]
	Overlays.effects(plain,[effect],ORIGIN)
	Sprites.order(plain,ORIGIN,{7:100.0})
	assert(plain.size()==2 and plain[0][1].parts.size()==10 and plain[1][1]==effect)
	print("PASS cast effect at Unity part rank 9: ranks 0-9 under it, rank 10 over it")

static func drawn_as(row:Array):
	if row[1].has("effect"):
		return "ground" if row[1].ground else "fx"
	return row[1].parts.map(func(part): return part[0])

# At the same Y an effect goes above the actor, and a ground effect goes below.
func check_actor_layers():
	const State = preload("res://src/game/effect_state.gd")
	var clip := {"frames":[1,2],"image":null}
	var point := Vector2(1,100)
	var units := [[Vector2(1,100),"actor"]]
	Overlays.effects(units,[State.frame({},point,clip,0),State.frame({},point,clip,1,true),
		State.frame({},Vector2(1,110),clip,1)],Vector2(0,200))
	units.sort_custom(func(a,b): return a[0].y<b[0].y)
	assert(units[0][1].point.y==110 and units[1][1].ground and units[2][1] is String)
	assert(units[3][1].point==point and not units[3][1].ground)
	print("PASS effect and ground effect around an actor at the same Y")
