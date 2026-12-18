extends SceneTree

const Sprites = preload("res://game/actors/sprites.gd")
const Shade = preload("res://game/actors/opacity.gd")
const Background = preload("res://game/character_background.gd")
const Crowd = preload("res://game/actors/crowd.gd")
const Fx = preload("res://game/actors/effect_state.gd")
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
	crowd.residents.replace(crowd.units,0)
	crowd.portals.reset(true,[[6,"",30,60,1]],null,0)
	var shade := Shade.new(0)
	crowd.moving[4] = {"point":NEAR,"motion":{"facing":2},"conditions":{"opacity":shade}}
	for t in [199,200]:
		crowd.residents.sample(t,zones,0)
		crowd.portals.tick(t,zones,0)
		shade.sample(t,NEAR,zones,0)
		var rows := crowd.visible(Rect2(0,0,400,400),ORIGIN)
		assert(rows.size()==3)
		assert(rows[0].depth==(60 if t==200 else 0))
		assert(rows[1].depth==(50 if t==200 else 0))
		assert(rows[2].depth==(100 if t==200 else 0))
	crowd.fallen[4] = {"row":crowd.units.pop_back(),"point":NEAR,"motion":{"facing":2},"opacity":shade}
	crowd.moving.clear()
	assert(crowd.visible(Rect2(0,0,400,400),ORIGIN).back().depth==100)
	print("PASS depth on portals, stationary NPCs, walking and fallen monsters")

func check_attached():
	var layer := {"effect":true,"owner":7,"ground":false,"point":FAR}
	var lower:Dictionary = layer.merged({"ground":true},true)
	var queue := [[Vector2(0,300),null,100.0],[Vector2(0,250),{"depth":0.0}]]
	Fx.enqueue(queue,[lower,layer],ORIGIN)
	Sprites.order(queue,ORIGIN,{7:0.0})
	assert(queue[0][1]==null and queue[1][1]==lower and queue[3][1]==layer)
	assert(layer.point==FAR and lower.point==FAR)
	print("PASS attached effect sort with unchanged physical coordinates")
