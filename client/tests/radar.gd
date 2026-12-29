extends RefCounted

static func run(root,model,panel):
	root.add_child(panel)
	var state := {"hero":Vector2(1000,1000),"focus":Vector2(420,340),"trial":{"actors":0},
		"players":[{"id":44,"pos":Vector2(450,390)}]}
	var session := {"phase":"playing","residents":{1:{1:1,2:42,3:"Guide",5:1100,6:1200,9:true},
		2:{1:2,2:90,3:"Hidden",5:1020,6:1010,9:false}},"npc_states":[{1:42,2:3}],
		"gather_points":{5:{1:5,4:800,5:950}},"monsters":{12:{1:12,2:"A",6:910,7:900,9:150,17:1},
		13:{1:13,2:"B",6:915,7:907,9:135,17:10},14:{1:14,6:916,7:908,9:0,17:2}},
		"members":{44:{}},"nearby":{44:{13:90,14:90},45:{13:1000,14:1000},46:{13:1710,14:1000}},
		"bot_headers":{55:{13:1000,14:1100}},"relation":{},"hostile":{},"duel_id":45}
	var gates := [[10,"Gate",900,995]]
	var data:Dictionary = model.project(state,session,gates,true,true)
	var found := {}
	for row in data.rows:
		found[row.key] = row
	# Map coordinates point up, while peers already use the interpolated scene position.
	var markers := {
		"self":["Leader Icon",50,Vector2.ZERO],
		"p10":["Teleport Icon",250,Vector2(-100,5)],
		"n1":["NPC Minimap",100,Vector2(100,-200)],
		"g5":["GrowPoint Icon",30,Vector2(-200,50)],
		"m12":["Monster Icon",30,Vector2(-90,100)],
		"m13":["NPC Minimap",100,Vector2(-85,93)],
		"r44":["Teammate Icon",50,Vector2(30,50)],
		"r45":["Enemy Icon",50,Vector2.ZERO],
		"r55":["Other Icon",50,Vector2(0,-100)],
	}
	assert(found.size()==markers.size())
	for key in markers:
		var row:Dictionary = found[key]
		assert([row.sprite,row.width,row.offset]==markers[key],key)
	assert(found.n1.name=="Guide" and found.n1.task==3 and found.m13.name=="B")
	assert(not found.has("n2") and not found.has("m14") and not found.has("r46"))
	panel.layout(Vector2(1280,720))
	panel.refresh(data,{},{},{},8,0)
	assert(panel.rows.is_empty() and panel.contains(Vector2(1160,30)))
	panel.refresh(data,{},{},{},8,99)
	assert(panel.rows.is_empty())
	panel.refresh(data,{},{},{},8,100)
	assert(panel.rows.size()==9)
	assert(panel.active.n1.animation.sprite(3)=="1002-2")
	for group in 6:
		var code:int = [1001,1022,1002,1023,1003,1024][group]
		var icon = panel.Marker.new()
		assert(icon.sprite(group+1)=="%d-1"%code)
		for i in 19:
			icon.advance(0.1)
		assert(icon.sprite(group+1)=="%d-20"%code)
		icon.advance(0.1)
		assert(icon.sprite(group+1)=="%d-1"%code)
		icon.advance(1.25)
		assert(icon.sprite(group+1)=="%d-2"%code)
		assert(icon.sprite(0)=="")
	session.npc_states[0][2] = 2
	session.monsters.erase(13)
	panel.refresh(model.project(state,session,gates,true,false),{},{},{},8,205)
	assert(panel.active.n1.animation.sprite(2)=="1022-1")
	assert(panel.active.n1.change==205 and not panel.active.has("m13"))
	panel.refresh(data,{},{},{},9,210)
	assert(panel.rows.is_empty())
	panel.refresh(model.project(state,session,gates,false,true),{},{},{},9,320)
	assert(panel.visible and not panel.allowed and panel.active.is_empty())
	check_fold(panel,model,state,session,gates)
	session.phase = "roster"
	panel.refresh(model.project(state,session,gates,true,true),{},{},{},9,810)
	assert(not panel.visible and not panel.contains(Vector2(1160,30)))
	check_follow(model,panel)
	check_reference(model,panel)
	panel.free()
	print("PASS minimap, visibility, NPC tasks, animation, team, enemies, monster types and reset")

static func check_follow(model,panel):
	# The world camera can lag behind the player. Both the terrain and
	# marker layer follow the player, while the HUD stays at its anchor.
	var state := {"focus":Vector2(420,340),"hero":Vector2(1000,1000),
		"trial":{"actors":0},"players":[]}
	var world := {"phase":"playing","residents":{},"npc_states":[],"gather_points":{},
		"monsters":{},"nearby":{},"bot_headers":{}}
	var gate := [[10,"Gate",900,995]]
	panel.layout(Vector2(1280,720),20)
	for step in 3:
		var data:Dictionary = model.project(state,world,gate,true,false)
		panel.refresh(data,{},{},{},10,400+step*100)
		assert(panel.position.is_equal_approx(Vector2(1260-297*panel.scale.x,28*panel.scale.y)) and panel.center==state.focus)
		var origin:Vector2 = state.focus-state.hero*Vector2(1,-1)
		if step:
			assert(panel.rows[0].offset==origin+Vector2(900,-995)-panel.center)
			assert(panel.rows[1].offset==Vector2.ZERO)
		state.hero += Vector2(30,25)
		state.focus += Vector2(10,-5)
	world.phase = "roster"
	panel.refresh(model.project(state,world,gate,true,false),{},{},{},10,800)
	assert(not panel.visible and panel.center==Vector2(440,330))


static func check_fold(panel,model,state,session,gates):
	var locked:Dictionary = model.project(state,session,gates,false,true)
	assert(locked.world_position=="")
	session.gm_auth = 2
	assert(model.project(state,session,gates,true,true).world_position=="")
	session.gm_auth = 1
	assert(model.project(state,session,gates,false,true).world_position=="1000,1000")
	var header := Vector2(1182,166)
	var view := Vector2(1280,720)
	var start:Vector2 = panel.position
	assert(start.is_equal_approx(Vector2(1280-297*panel.scale.x,28*panel.scale.y)) and not panel.hits_map(Vector2(711,48),view))
	assert(panel.fold.visible and not panel.reveal.visible and panel.hits_map(header,view))
	panel.fold.pressed.emit()
	panel.toggle()
	panel.refresh(locked,{},{},{},9,420)
	assert(panel.position.is_equal_approx(start-Vector2(0,panel.TRAVEL/2*panel.scale.y)) and not panel.fold.visible and not panel.reveal.visible)
	assert(not panel.hits_map(header,view))
	panel.refresh(locked,{},{},{},9,520)
	assert(panel.reveal.visible and not panel.fold.visible and panel.reveal.global_position.is_equal_approx(start+Vector2(48,0)*panel.scale))
	assert(not panel.contains(start+Vector2(16,26)))
	var open:Dictionary = model.project(state,session,gates,true,true)
	panel.refresh(open,{},{},{},10,600)
	assert(panel.reveal.visible and panel.allowed)
	panel.reveal.pressed.emit()
	panel.refresh(open,{},{},{},10,799)
	assert(not panel.fold.visible and not panel.reveal.visible)
	panel.refresh(open,{},{},{},10,800)
	assert(panel.fold.visible and panel.position==start and panel.hits_map(header,view))
	panel.fold.pressed.emit()
	print("PASS radar slide, toggle guard, locked map, header hitbox and GM position")

static func check_reference(model,panel):
	var state := {"hero":Vector2(1000,1000),"focus":Vector2(400,300),"trial":{"actors":0},"players":[]}
	var npc := {1:8,2:11,3:"Guide",5:900,6:900,9:true}
	var world := {"phase":"playing","residents":{8:npc},"npc_states":[{1:11,2:1}],
		"gather_points":{},"monsters":{},"nearby":{},"bot_headers":{}}
	for now in [0,100]:
		panel.refresh(model.project(state,world,[],true,false),{},{},{},23,now)
	assert(panel.rows[0].key=="n8")
	var marker = panel.active.n8.animation
	state.hero.x = 2000
	panel.refresh(model.project(state,world,[],true,false),{},{},{},23,200)
	assert(panel.rows.size()==1 and panel.rows[0].key=="self")
	state.hero.x = 1000
	panel.refresh(model.project(state,world,[],true,false),{},{},{},23,300)
	assert(panel.rows[0].key=="n8" and panel.active.n8.animation==marker)
	assert(marker.sprite(1)=="1001-4")
	world.residents[8] = npc.duplicate()
	panel.refresh(model.project(state,world,[],true,false),{},{},{},23,310)
	assert(panel.rows.size()==1 and panel.active.n8.animation!=marker)
	world.residents[8][9] = false
	world.npc_states.clear()
	panel.refresh(model.project(state,world,[],true,false),{},{},{},23,420)
	assert(panel.rows.size()==1)
	world.npc_states.append({1:11,2:4})
	panel.refresh(model.project(state,world,[],true,false),{},{},{},23,430)
	assert(panel.rows[0].task==4 and not panel.rows[0].name and not panel.rows[0].sprite)
	assert(panel.active.n8.animation.sprite(4)=="1023-1")
	world.residents.clear()
	panel.refresh(model.project(state,world,[],true,false),{},{},{},23,440)
	assert(not panel.active.has("n8"))
	print("PASS minimap references, clipping, reuse, task-only markers and despawn")
