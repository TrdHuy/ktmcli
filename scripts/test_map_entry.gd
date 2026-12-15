extends SceneTree

func _initialize():
	var gate := preload("res://game/actors/map_entry.gd").new()
	var sprites := preload("res://game/actors/sprites.gd").new()
	var prefs := [0,0,0,0,0,0,0,0]
	sprites.state = {"display":prefs,"outfit":[],"action":"idle","fraction":0.0,"facing":0,
		"viewport":Rect2(0,0,100,100),"elapsed":0.0}
	var mob := {"actor":[5,2,true],"key":"2/0/normalstand1","hostile":true,"portal":false,"pos":Vector2(30,30),"phase":0.0}
	var monsters := {5:{9:1}}
	gate.begin(0)
	assert(not gate.ready(350,sprites,monsters))
	sprites.clips.idle = {"count":1,"poses":[[[1]]]}
	sprites.textures.idle = ImageTexture.new()
	assert(not gate.ready(349,sprites,monsters))
	sprites.onscreen = [mob]
	assert(not gate.ready(350,sprites,monsters))
	sprites.crowd.unavailable[mob.key] = true
	assert(not gate.ready(351,sprites,monsters) and not sprites.crowd.unavailable.has(mob.key))
	sprites.crowd.clips[mob.key] = {"frames":[[1]],"image":ImageTexture.new()}
	assert(gate.ready(352,sprites,monsters))
	assert(not gate.ready(353,sprites,monsters))
	sprites.crowd.clips.clear()
	for reason in ["dead","outside","hidden","npc","portal"]:
		monsters[5][9] = 0 if reason=="dead" else 1
		mob.pos.x = 110 if reason=="outside" else 30
		prefs[7] = int(reason=="hidden")
		mob.hostile = reason!="npc"
		mob.portal = reason=="portal"
		gate.begin(0)
		assert(gate.ready(350,sprites,monsters))
	sprites.textures.clear()
	prefs[5] = 1
	gate.begin(0)
	gate.cancel()
	assert(not gate.ready(400,sprites,monsters))
	gate.begin(400)
	assert(not gate.ready(749,sprites,monsters) and gate.ready(750,sprites,monsters))
	sprites.free()
	print("PASS map entry, first visible frame, hidden actors, retry and cancelled transition")
	quit()
