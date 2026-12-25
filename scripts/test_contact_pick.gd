extends SceneTree

const Codec = preload("res://src/infra/network/proto.gd")
var game := preload("res://src/game/field.gd").new()
var pick := preload("res://src/game/contact_pick.gd").new()
var population := preload("res://src/infra/network/population.gd").new()
var session := {"phase":"playing","has_stall":false}

func _initialize():
	call_deferred("verify")

func touch(start:Vector2,end:Vector2) -> bool:
	var event := InputEventScreenTouch.new()
	event.pressed = true
	event.position = game.to_global(start)
	if not pick.press(game,event):
		return false
	event.position = game.to_global(end)
	event.pressed = false
	return pick.release(game,event)

func tap(point:Vector2) -> Dictionary:
	assert(touch(point,point))
	return pick.step(game,session,1000)

func verify():
	root.add_child(game)
	game.online = true
	game.alive = true
	game.display[7] = 0
	game.hero = Vector2(100,100)
	game.position = Vector2(25,27)
	game.scale = Vector2(1.25,1.25)
	game.terrain.grid.side = 32
	game.terrain.grid.extent = Vector2i(32,32)
	game.terrain.grid.mask.resize(1024)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(1024)
	var crowd = game.stage.sprites.crowd
	crowd.reset(true,{})
	game.state = {"origin":Vector2(310,520),"area":Rect2(0,0,900,700)}
	population.receive(408,Codec.encode("npcrole",{1:7,2:102,3:"A",5:150,6:100,8:3}),1)
	population.receive(408,Codec.encode("npcrole",{1:8,2:103,3:"B",5:300,6:100,8:3}),1)
	var plant := Codec.encode("grow_point_object",{1:7,2:203,3:"C",4:50,5:100})
	population.receive(50039,plant,1)
	population.receive(50039,Codec.encode("grow_point_object",{1:9,2:204,3:"D",4:100,5:300}),1)
	population.receive(50050,Codec.encode("dynamic_area",{1:7,2:450,3:100,4:203,5:"E"}),1)
	population.advance_objects(5)
	population.advance_objects(10)
	crowd.replace(population.drain())
	session.residents = population.residents
	session.gather_points = population.points
	session.zones = population.zones
	assert(pick.step(game,session,0).is_empty())
	var npc := Vector2(460,370)
	var node := Vector2(360,370)
	var far := Vector2(610,370)
	var herb := Vector2(410,170)
	var zone := Vector2(760,370)
	assert(not touch(zone,zone))
	assert(not touch(npc,node))
	assert(not pick.BOX.has_point(Vector2(50,0)) and pick.BOX.has_point(Vector2(-50,-125)))
	assert(not touch(npc,npc+Vector2(51,0)))
	assert(game.ground.target_until<0)
	assert(tap(npc)=={"npc":7} and crowd.watching.has(7))
	assert(game.ground.target_until==1100)
	assert(tap(node)=={"collect":7})
	assert(pick.step(game,session,1010).is_empty())
	assert(tap(far).target==Vector2i(255,100))
	assert(pick.step(game,session,1020).is_empty())
	game.hero = game.motion.path.back()
	game.motion.cancel()
	assert(pick.step(game,session,1030)=={"npc":8})
	game.hero = Vector2(100,100)
	assert(tap(herb).target==Vector2i(100,255))
	game.pad.intent = Vector2.RIGHT
	assert(pick.step(game,session,1040).is_empty() and pick.pending.is_empty())
	game.pad.intent = Vector2.ZERO
	game.terrain.grid.mask[5*32+12] = 0
	assert(tap(herb).target==Vector2i(100,300))
	game.hero = game.motion.path.back()
	game.motion.cancel()
	assert(pick.step(game,session,1050)=={"collect":9})
	game.hero = Vector2(100,100)
	game.terrain.grid.mask[5*32+15] = 0
	assert(tap(herb).has("warning"))
	game.terrain.grid.mask[12*32+5] = 0
	game.terrain.grid.mask[15*32+5] = 0
	assert(tap(far).is_empty())
	session.has_stall = true
	assert(tap(node).has("warning"))
	session.has_stall = false
	game.conditions.active[6] = 1
	assert(tap(npc).has("warning"))
	game.conditions.active.clear()
	game.casting.waiting = true
	assert(tap(node).is_empty())
	game.casting.waiting = false
	game.display[7] = 1
	assert(tap(npc)=={"npc":7} and tap(node)=={"collect":7})
	game.display[7] = 0
	assert(touch(node,node))
	population.receive(50040,"7:1".to_utf8_buffer(),1)
	population.receive(50039,plant,1)
	population.advance_objects(15)
	assert(pick.step(game,session,1060).is_empty())
	assert(touch(npc,npc))
	crowd.reset(true,{})
	assert(pick.step(game,session,1070).is_empty())
	game.free()
	preload("res://tests/npc_options.gd").run(root,preload("res://src/game/field.gd").new(),preload("res://src/game/npc_shortcut.gd").new(),
		preload("res://src/ui/npc_talk.gd").new(),preload("res://src/ui/conversation.gd").new(),preload("res://src/infra/network/driver.gd").new(),Codec,preload("res://src/ui/item_details.gd").new())
	print("PASS contact clicks, approach, obstacles, blocked actions, dynamic area, removal, map reset and NPC shortcut")
	quit()
