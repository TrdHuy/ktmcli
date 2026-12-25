extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var panel := preload("res://src/ui/local_map.gd").new()
	root.add_child(panel)
	panel.layout(Vector2(1280,720))
	var points := {"monster":[[5,"Field",200,300]],"zone":[[0,"Hill",150,260]],
		"portal":[[6,"Gate",100,700]],"npc":[[7,"Guard",40,50]]}
	var token := panel.present({"id":1,"name":"A","hero":Vector2(201,390),"world":Vector2(800,800),"points":points})
	assert(panel.title.text=="A (10,19)")
	assert(panel.labels.map(func(item): return item.tag)==["TrainArea","Zone","Teleport","NPC"])
	assert(panel.quick.section.keys()==["npc","monster","portal"])
	var quick = panel.quick
	quick.expand(true,"npc")
	quick.expand(true,"monster")
	var first = quick.section.npc.get_child(0)
	first.button_pressed = true
	first.button_pressed = false
	assert(first.button_pressed and quick.destinations==[Vector2(40,50)])
	quick.section.monster.get_child(0).button_pressed = true
	assert(not first.button_pressed and quick.destinations.back()==Vector2(200,300))
	quick.expand(false,"monster")
	assert(quick.selected==null)
	panel.follow(1,Vector2(280,404),true)
	assert(panel.title.text=="A (14,20)")
	var sample := ImageTexture.create_from_image(Image.create(400,480,false,Image.FORMAT_RGBA8))
	panel.receive(token,sample)
	assert(panel.bounds.size.is_equal_approx(sample.get_size()*panel.scroll.factor))
	var atlas_image := ImageTexture.create_from_image(Image.create(1024,512,false,Image.FORMAT_RGBA8))
	var crop := AtlasTexture.new()
	crop.atlas = atlas_image
	crop.region = Rect2(20,30,320,180)
	panel.receive(token,crop)
	assert(panel.bounds.size.is_equal_approx(crop.region.size*panel.scroll.factor))
	panel.receive(token-1,sample)
	assert(panel.art==crop)
	panel.receive(token,sample)
	var members := {8:{"map":1,"name":"Self","x":280,"y":404},9:{"map":1,"name":"Peer","x":300,"y":100},10:{"map":2}}
	panel.sync_motion([Vector2(350,200),Vector2(450,600)],members,8)
	assert(panel.teammates.keys()==[9] and panel.teammates[9].point==Vector2(300,100))
	assert(panel.goal==Vector2(450,600))
	# 400x480 texture. Leader and goal in its upward-facing coordinates
	# are (140,242.4) and (225,360). Direction uses an offset origin.
	for size in [Vector2(1280,720),Vector2(1920,1200),Vector2(2230,1080)]:
		panel.layout(size)
		var line := panel.guide_offset()/panel.scroll.factor
		assert(line.distance_to(Vector2(84.33916,-118.07483))<0.001)
		assert(panel.unproject(panel.project(panel.goal)).is_equal_approx(panel.goal))
	panel.layout(Vector2(1280,720))
	var guide = preload("res://src/ui/local_map.gd").new()
	root.add_child(guide)
	guide.world = sample.get_size()
	guide.art = sample
	guide.hero = Vector2(100,100)
	for pair in [[Vector2(0,-40),Vector2(-0.999687,39.987507)],
			[Vector2(0,40),Vector2(-0.999687,-39.987507)],
			[Vector2(-80,-80),Vector2(-80.49534,79.50157)],
			[Vector2(0.5,0),Vector2(-0.5,0)],[Vector2.RIGHT,Vector2.RIGHT],[Vector2.ZERO,Vector2.ZERO]]:
		guide.goal = guide.hero+pair[0]
		assert(guide.guide_offset().distance_to(pair[1])<0.001)
	guide.free()
	await process_frame
	panel.sync_motion([],{},8)
	assert(panel.teammates.is_empty() and panel.goal==Vector2(-1,-1))
	var area := {"ID":3,"ImageFileName":"valley","Places":[{"MapCode":1,"IconPosX":100,"IconPosY":100,"IconName":"i","Type":0}],
		"WayPorts":[{"MapCode":2,"IconPosX":50,"IconPosY":150}]}
	var atlas := {"WorldMap":{"ImageFileName":"all","Areas":[{"ID":3,"Name":"Valley","PosX":200,"PosY":300}],"Places":[]},"Areas":[area]}
	var cross := {"Maps":[{"MapName":"Gate","NPCMapCode":-1,"NPCID":22,"IconName":"i","IconPosX":300,"IconPosY":400,"Type":3}]}
	var maps := {"1":{"Name":"Village"},"2":{"Name":"Town"},"3":{"Name":"Ring"}}
	var colonies := {"1":{"Type":"village","MapFightID":-1,"Star":2,"PosX":300,"PosY":300},
		"2":{"Type":"fight","MapFightID":3,"Star":3,"PosX":800,"PosY":800}}
	var data := {"current":1,"maps":maps,"colonies":colonies,"atlas":atlas,"cross":cross}
	panel.show_world(token,data,{"all":sample,"colony-Background":sample,"colony-Main Icon":sample})
	var world = panel.world_map
	world.effects = sample
	world.select_at(world.project(Vector2(200,300)))
	assert(world.selected==3 and world.spots[1].name=="Đến Town")
	world.select_at(world.project(Vector2(100,100)))
	assert(world.events.pop_front()=={"op":"world_travel","destination":1})
	world.cross.pressed.emit()
	world.select_at(world.project(Vector2(300,400)))
	assert(world.events.pop_front()=={"op":"world_travel","destination":-1,"npc":22})
	world.land.pressed.emit()
	assert(world.spots.size()==2 and world.events.pop_front()=={"op":"territories"})
	world.select_at(world.project(Vector2(300,300)))
	assert(world.popup.visible and "Chưa mở" in world.detail.text and "Tân thủ thôn" in world.detail.text)
	world.travel.pressed.emit()
	assert(world.popup.visible and world.events.pop_front().warning=="Bản đồ này chưa mở tranh đoạt!")
	world.close_detail.pressed.emit()
	assert(not world.popup.visible and world.visible)
	world.populate([{1:7,2:"Red",3:1,4:"#ff0000",5:3,6:8},{1:7,2:"Red",3:2,4:"#ff0000",5:1,6:20}])
	assert(world.guilds.get_child_count()==1 and world.legend.visible)
	assert(world.guilds.get_child(0).get_child(1).get_theme_color("font_color")==Color.RED)
	assert(world.dispute.playing and world.territory.spots[1].kind==3)
	world._process(0.5)
	assert(is_equal_approx(world.dispute.alpha,0.5))
	await process_frame
	world.select_at(world.project(Vector2(800,800)))
	assert("Thành chính" in world.detail.text and "★★★" in world.detail.text and "Ring" in world.detail.text)
	assert("20%" in world.detail.text and "2 lãnh thổ" in world.detail.text)
	world.travel.pressed.emit()
	assert(world.events.pop_front()=={"op":"world_travel","destination":3,"battle":true})
	assert(not world.popup.visible)
	world.populate([])
	assert(not world.legend.visible and not world.dispute.playing)
	world.back.pressed.emit()
	assert(world.selected==-1 and world.spots.size()==1)
	panel.dismiss()
	assert(panel.labels.is_empty() and world.events.is_empty())
	panel.free()
	check_movement()
	print("PASS map tabs and territory battle destination")
	quit()

func check_movement():
	var game := preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.map_id = 1
	game.hero = Vector2(100,100)
	game.terrain.grid.extent = Vector2i(32,32)
	game.terrain.grid.side = 32
	game.terrain.grid.mask.resize(1024)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(1024)
	var point := Vector2(300,100)
	game.posture.flying = true
	assert(game.navigate_here(1,point).is_empty())
	game.posture.flying = false
	assert(game.navigate_here(1,point,true).warning.contains("bán hàng"))
	game.conditions.active[6] = 1.0
	assert(game.navigate_here(1,point).warning.contains("khống chế"))
	game.conditions.active.clear()
	assert(game.navigate_here(1,point).target==Vector2i(point))
	game.free()
