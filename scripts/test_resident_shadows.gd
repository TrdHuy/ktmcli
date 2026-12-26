extends SceneTree

class Probe extends "res://src/game/stage/sprites.gd":
	var shadows := {}

	func resident_shadow(at:Vector2,span:Vector2,tint:Color):
		shadows[at] = [span,tint]

func _initialize():
	verify.call_deferred()

func verify():
	var sprites := Probe.new()
	root.add_child(sprites)
	var image := ImageTexture.create_from_image(Image.create(210,96,false,Image.FORMAT_RGBA8))
	sprites.textures.role_foot_shadow = image
	var crowd = sprites.crowd
	crowd.reset(true,{"portal":[[9,"Gate",10,20,1]]})
	crowd.replace({"units":[
		[1,100,"NPC",39,40,0,false],[2,101,"Monster",30,40,0,true],
		[3,102,"Plant",45,43,0,false,[3,102,false,"gather",1]],
		[4,103,"Area",50,20,0,false,[4,103,false,"zone",2]]
	]})
	var terrain := PackedByteArray()
	terrain.resize(16)
	terrain[6] = 1
	var residents := preload("res://src/game/resident_opacity.gd").new()
	residents.replace(crowd.units,Time.get_ticks_msec())
	residents.changes[1] = true
	residents.sample(Time.get_ticks_msec()+250,terrain,4)
	crowd.looks = residents.looks()
	var tint := Color("149900",0.5)
	crowd.moving[2] = {"point":Vector2(30,40),"facing":0,"depth":0.0,"tint":tint}
	var area := Rect2(0,0,200,200)
	var origin := Vector2(0,100)
	sprites.collect_units(area,origin)
	assert(sprites.onscreen.size()==5)
	var state := {"trial":{"actors":0},"origin":origin,"area":area,"title":"",
		"focus":Vector2(100,100),"action":"idle","elapsed":0.0,"display":[0,0,0,0,0,1,0,1]}
	sprites.render(state)
	await process_frame
	await process_frame
	var calls := sprites.shadows
	assert(calls.size()==4 and not calls.has(Vector2(10,90)))
	assert(calls[Vector2(39,70)]==[Vector2(210,96),Color(1,1,1,0.25)])
	assert(calls[Vector2(30,70)]==[Vector2(210,96),tint])
	assert(calls[Vector2(45,67)]==[Vector2(210,96),Color.WHITE])
	assert(calls[Vector2(50,90)]==[Vector2(2.1,0.96),Color.WHITE])
	sprites.textures.clear()
	calls.clear()
	sprites.render(state)
	await process_frame
	await process_frame
	assert(calls.is_empty())
	sprites.free()
	print("PASS resident shadows, area size, terrain, hidden bodies, portals and absent sheet")
	quit()
