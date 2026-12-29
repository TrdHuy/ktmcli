extends SceneTree

const Team = preload("res://src/ui/team.gd")
const Field = preload("res://src/game/field.gd")
const Travel = preload("res://src/game/world/travel.gd")

func _initialize():
	verify.call_deferred()

func definition(id:int,kind:int,category:int) -> Dictionary:
	return {"ID":id,"Title":"Task %d"%id,"TaskClass":category,"PrevTask":-1,"NextTask":-1,
		"MinLevel":5,"MaxLevel":10,"TargetType":kind,"TargetNum":7,"TargetNPC":33,
		"DestNPC":40,"TargetMapCode":7,"DestMapCode":-1,"SourceNPC":40,"SourceMapCode":7}

func tap(control:Control):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event,true)

func verify():
	var game := Field.new()
	var team := Team.new()
	root.add_child(game)
	root.add_child(team)
	team.show()
	team.layout(Vector2(1280,720))
	var mini = team.mini
	var art := OS.get_environment("MINI_FRAME")
	if art:
		mini.decorate(ImageTexture.create_from_image(Image.load_from_file(art)))
	team.mini_active(0,false)
	game.trip.links = Travel.new({"groups":{"-1":{"name":"Village","maps":[7]}}})
	game.destinations = game.trip.links.definitions.groups
	game.online = true
	game.alive = true
	game.map_id = 7
	game.role_level = 4
	game.hero = Vector2(100,100)
	game.terrain.grid.extent = Vector2i(32,32)
	game.terrain.grid.side = 32
	game.terrain.grid.mask.resize(1024)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(1024)
	game.markers = {"npc":[[40,"Guide",320,120]],"monster":[[33,"Wolf",400,120]]}
	game.tables = {"maps":{"7":{"Name":"Field"}}}
	var main := definition(100,1,0)
	main.NextTask = 101
	game.journal = {"names":{"33":"Wolf","40":"Guide"},"tasks":{"100":main,
		"101":definition(101,0,0),"200":definition(200,1,5)}}
	game.quest_updates([{"command":104,"history":[{1:0,2:100}],"tasks":[{1:1,2:200,3:4},{1:2,2:999,3:1}]}])
	assert(game.tracked.size()==3 and game.tracked[0].db==-1 and game.tracked[0].goal.pickup)
	assert(game.tracked[0].detail.contains("Yêu cầu cấp độ") and game.tracked[0].detail.contains("[Guide]"))
	assert(game.tracked[1].detail.ends_with("999") and not game.tracked[1].goal)
	assert(game.tracked[2].detail.contains("[Wolf]") and game.tracked[2].progress=="4/7")
	game.role_level = 11
	game.quest_updates([])
	assert(not game.tracked[0].goal and not game.tracked[0].detail)
	game.role_level = 5
	game.quest_updates([])
	assert(not game.tracked[0].detail.contains("Yêu cầu cấp độ"))
	var accepted := {"command":125,"data":{1:3,2:101,3:0}}
	game.quest_updates([accepted,accepted])
	assert(game.tracked.size()==3 and game.tracked[0].db==3 and game.tracked[0].progress=="1/1")
	assert(game.tracked[0].done and game.tracked[0].detail.contains("[Guide]"))
	mini.update_tasks(game.tracked)
	await process_frame
	await process_frame
	assert(mini.entries.size.y>mini.tasks.size.y)
	var first = mini.entries.get_child(0)
	var side = mini.entries.get_child(2)
	for card in mini.entries.get_children():
		for label in card.get_children():
			if label is RichTextLabel:
				assert(label.position.y+label.get_content_height()<=card.size.y)
	mini.update_tasks(game.tracked)
	assert(first==mini.entries.get_child(0))
	mini.entries.get_child(1).pressed.emit()
	assert(not mini.events)
	tap(mini.entries.get_child(0))
	assert(mini.events.size()==1)
	var intent:Dictionary = mini.events.pop_front()
	assert(intent=={"op":"quest_detail","mini":true,"id":101,"db":3})
	assert(game.follow_mini(intent.id,intent.db).has("path"))
	tap(mini.tab)
	assert(team.mini_active(0,false) and mini.allies.visible)
	tap(mini.collapse)
	assert(mini.folded)
	mini._process(0.2)
	team.mini_active(0,false)
	tap(mini.expand)
	assert(not mini.folded)
	mini._process(0.2)
	team.mini_active(0,false)
	tap(mini.quests)
	assert(not team.mini_active(0,false) and mini.tasks.visible)
	game.quest_updates([{"command":139,"data":[3,101,-1,0,0]}])
	assert(game.tracked[0].db==-1 and not game.follow_mini(101,3))
	mini.update_tasks(game.tracked)
	assert(mini.entries.get_child(2)==side and mini.entries.get_child(0)!=first)
	game.quest_updates([{"command":139,"data":[1,200,7,0,0]}])
	assert(game.tracked[2].done and game.tracked[2].goal.id==40)
	team.free()
	game.free()
	print("PASS mini task tracker, next quest, level gates, scroll, hit coordinates, updates and stale clicks")
	quit()
