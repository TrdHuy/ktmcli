extends SceneTree

const Field = preload("res://src/game/field.gd")
const Book = preload("res://src/ui/quest_book.gd")
const Team = preload("res://src/ui/team.gd")

func _initialize():
	verify.call_deferred()

func definition(id:int,kind:int,category:int,delivery:int) -> Dictionary:
	return {"ID":id,"Title":"Test","TaskClass":category,"PrevTask":-1,"NextTask":-1,"MinLevel":0,
		"MaxLevel":20,"TargetType":kind,"TargetNum":2,"TargetNPC":33,"DestNPC":40,
		"TargetMapCode":7,"DestMapCode":delivery,"PropsName":"12","Taskaward":"",
		"DoingTalk":"Test","Experienceaward":0,"DongKhoa":0,"Bac":0,"BacKhoa":0}

# Replace the active tasks through cancel (156) and accept (125) packets, in order.
func replace_active(game,previous:Array,rows:Array):
	for row in previous:
		game.tasks.receive({"command":156,"data":{1:row[1],2:row[2]}})
	for row in rows:
		game.tasks.receive({"command":125,"data":row.duplicate()})

func verify():
	var game := Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.map_id = 7
	game.hero = Vector2(100,100)
	game.terrain.grid.extent = Vector2i(32,32)
	game.terrain.grid.side = 32
	game.terrain.grid.mask.resize(1024)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(1024)
	game.markers = {"npc":[[40,"Guide",100,100]],"gather":[[33,"Leaf",100,100]]}
	game.tables = {"maps":{"7":{"Name":"Field"},"8":{"Name":"Village"}}}
	game.items = {"12":{"Name":"Leaf"}}
	var definitions := {"100":definition(100,7,0,7),"101":definition(101,6,5,8),"102":definition(102,1,2,8)}
	game.journal = {"tasks":definitions,"names":{"33":"Leaf","40":"Guide"}}
	game.quest_updates([{"command":104,"tasks":[{1:8,2:100,3:0},{1:9,2:101,3:0}],"history":[]}])
	assert(game.tasks.by_db(8)==game.tasks.by_id(100) and not game.tasks.by_id(100,7))
	assert(game.tasks.task_color(100)==Color("ffff42") and game.tasks.task_color(101)==Color("61ddff"))
	assert(game.tasks.task_color(102)==Color("7bff42") and not game.tasks.task_color(103).a)
	# Receive-item links do not travel to the map printed in the description.
	assert(game.follow_book(101).is_empty() and game.seeking==40)
	assert(game.arrival(0).warning=="Không tìm thấy NPC tương ứng!")
	game.stage.sprites.crowd.units = [[11,40,"Far",130,100,0,false],[12,40,"Near",110,100,0,false]]
	assert(game.follow_mini(101,9).is_empty() and game.arrival(1)=={"npc":12})
	var state := {"gather_points":{1:{1:1,2:33,4:116,5:100},2:{1:2,2:33,4:108,5:100}},"monsters":{}}
	assert(game.follow_mini(100,8).is_empty())
	game.casting.chasing = 44
	assert(game.arrival(100).is_empty())
	assert(game.reached==100 and game.casting.chasing<0 and game.objective.db==8)
	assert(game.quest_action(state,599).is_empty())
	assert(game.quest_action(state,600)=={"collect":2})
	game.gathering.update({1:1,2:1.0,3:0.0,4:"Collect"},0)
	assert(game.quest_action(state,800).is_empty())
	game.gathering.update({1:2},0)
	assert(game.quest_action(state,1100).is_empty())
	assert(game.quest_action(state,1600).is_empty())
	assert(game.quest_action(state,2099).is_empty())
	assert(game.quest_action(state,2100)=={"collect":2})
	game.tasks.receive({"command":139,"data":[8,0,2,0,0]})
	assert(game.quest_action(state,2500).is_empty() and game.hunt.report_at<0)
	assert(game.quest_action(state,3100).is_empty() and game.hunt.report_at==4100)
	assert(game.quest_action(state,4099).is_empty() and game.reached==100)
	assert(game.quest_action(state,4100).is_empty() and game.reached==0 and game.seeking==40)
	assert(game.arrival(4101)=={"npc":12})
	assert(not game.gathering.quest and game.hunt.report_at<0)
	game.tasks.receive({"command":139,"data":[8,0,0,0,0]})
	game.follow_mini(100,8)
	game.arrival(5000)
	replace_active(game,[{1:8,2:100},{1:9,2:101}],[{1:10,2:100,3:0},{1:9,2:101,3:0}])
	assert(game.quest_action(state,5500).is_empty())
	assert(not game.gathering.quest and game.reached==0)
	game.gathering.begin_quest(5600)
	game.gathering.update({1:1,2:2.0,3:0.0,4:"Collect"},0)
	game.interrupt_activity()
	assert(game.gathering.duration==2.0 and not game.gathering.quest)
	var current := [{1:10,2:100},{1:9,2:101}]
	for obj in [{}, {1:10,2:100,3:0}]:
		replace_active(game,current,[obj] if obj else [])
		current = [obj] if obj else []
		game.seeking = 33
		game.objective = {"type":"monster","id":33,"quest":100}
		game.arrival(6000)
		assert(game.reached==0)
	var book := Book.new()
	var team := Team.new()
	root.add_child(book)
	root.add_child(team)
	team.mini.manage.pressed.emit()
	assert(team.events==[{"op":"team","action":"info","other":-1}])
	book.show_list(game.tasks.chain(0))
	book.show_list(game.tasks.chain(5))
	assert(book.events.size()==1 and book.events.pop_front().id==100)
	book.show_detail(game.book_detail(100))
	book.abandon.pressed.emit()
	assert(book.events.pop_front()=={"op":"abandon","db":10,"id":100})
	book.panel.hide()
	book.cancel()
	assert(not book.events and not book.selected and not book.categories and not book.list.item_count)
	book.show_list(game.tasks.chain(5))
	assert(book.events.size()==1 and book.events.pop_front().id==101)
	book.free()
	team.free()
	game.free()
	print("PASS quest cycle, collect intervals, active-instance guard, local NPC, book lifecycle and team request")
	quit()
