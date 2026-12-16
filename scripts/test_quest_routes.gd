extends SceneTree

const Field = preload("res://game/field.gd")
const Travel = preload("res://game/world/travel.gd")
const Trace = preload("res://game/quest_trace.gd")
const Population = preload("res://infra/network/driver/population.gd")
const Codec = preload("res://infra/network/driver/proto.gd")

func _initialize():
	verify.call_deferred()

func verify():
	test_trace()
	test_routes()
	print("PASS quest routes, group maps, travel item, mount threshold, gather and scoped monster trace")
	quit()

func test_trace():
	var debug := Trace.new()
	debug.player = 5
	assert(debug.follow(258,59,Vector2.ZERO,100)=="")
	debug.configure("?ktmMonsterTraceRole=0&ktmMonsterTraceRole=2147483648&ktmMonsterTraceRole=6")
	assert(debug.follow(258,59,Vector2.ZERO,100)=="")
	debug.player = 6
	assert(debug.follow(268,59,Vector2.ZERO,100)=="")
	assert(debug.follow(258,59,Vector2.ZERO,100).begins_with("[KTM107]"))
	assert(debug.watching(59,120099)==2057 and not debug.watching(59,120100))
	debug = Trace.new()
	debug.configure("?ktmMonsterTraceCase=115&ktmMonsterTraceRole=6")
	debug.player = 6
	assert(debug.follow(268,59,Vector2.ZERO,500)=="")
	assert(debug.watching(74,180499)==367 and not debug.watching(74,180500))
	assert(debug.destination(367,74,Vector2(10,20),800).ends_with("destination x=10 y=20"))
	assert(debug.destination(368,74,Vector2.ZERO,800)=="")
	var population := Population.new()
	var row := {1:3,6:10,7:20,9:18,11:367}
	var packet := Codec.encode("monster_data",row)
	population.receive(122,packet,74)
	assert(not population.drain().has("observed"))
	population.watch = debug.watching(74,800)
	population.receive(122,packet,74)
	population.receive(127,"3:74".to_utf8_buffer(),74)
	var updates := population.drain()
	assert(not updates.units and updates.observed.size()==1 and not population.observed)
	assert(debug.spawn("sprite_dropped",updates.observed[0],74,800).ends_with("sprite_dropped object=3 hp=18 x=10 y=20"))
	assert(debug.target(268,74,3,{3:row},900).ends_with("target object=3 resource=367"))
	assert(not debug.target(268,74,3,{3:row},1000))
	assert(debug.target(268,74,-1,{},1100).ends_with("target none"))
	debug.player = 5
	assert(not debug.watching(74,1200))

func test_routes():
	var game := Field.new()
	root.add_child(game)
	game.map_id = 1
	game.tables = {"maps":{"1":{"Name":"First"},"2":{"Name":"Next"},"3":{"Name":"Last"}}}
	game.online = true
	game.alive = true
	game.terrain.extent = Vector2i(80,80)
	game.terrain.side = 80
	game.terrain.mask.resize(6400)
	game.terrain.mask.fill(1)
	game.terrain.zones.resize(6400)
	game.hero = Vector2(100,100)
	game.markers = {"gather":[[33,"Leaf",100,100]],"npc":[[40,"Guide",1100,100]]}
	game.travel = Travel.new({"groups":{"-4":{"maps":[2.0,3.0]}},"items":{"22":[0]},"sets":[[[1,3,-1,-1,0,0,1]]],
		"common":[[1,2,100,100,0,0,100],[2,3,100,100,0,0,10]]})
	game.tasks.definitions = {"100":{"TargetType":7,"TargetNum":2,"TargetNPC":33}}
	game.tasks.active = [{1:8,2:100,3:0}]
	var point := {1:{1:1,2:33,4:200,5:100}}
	game.gathering.begin_quest(0)
	assert(game.gathering.tick(500,33,game.hero,point,false,game.terrain).walk==Vector2(155,100))
	assert(game.gathering.tick(900,33,Vector2(155,100),point,false,game.terrain).collect==1)
	assert(game.gathering.resume_at==1500)
	var goal := {"type":"gather","map":-4,"id":33}
	var begin:Dictionary = game.begin_objective(goal,100)
	assert(game.trip.path==[1,2] and begin.quest_route==PackedStringArray(["[First]","[Next]"]))
	var preview = preload("res://ui/mini_chat.gd").new()
	root.add_child(preview)
	preview.quest_path(begin.quest_route)
	assert(preview.text=="Tự tìm đường: [First] -> [Next]" and preview.rows[0].get_parsed_text()==preview.text)
	preview.free()
	game.trip.entering(-2)
	game.map_id = 2
	game.trip.entered(-1)
	assert(game.progress({}).is_empty() and game.seeking==33 and not game.trip.path)
	assert(game.arrival(200).is_empty() and game.reached==100)
	# Once the half-second wait has started Unity interacts before testing completion again.
	game.tasks.active[0][3] = 2
	var state := {"gather_points":{1:{1:1,2:33,4:110,5:100}},"monsters":{}}
	assert(not game.quest_action(state,699) and game.hunt.report_at<0)
	assert(game.quest_action(state,700)=={"collect":1})
	assert(not game.quest_action(state,1699) and game.hunt.report_at<0)
	assert(not game.quest_action(state,1700) and game.hunt.report_at==2700)
	assert(not game.begin_objective(goal,100) and game.seeking==33)
	game.map_id = 1
	game.inventory.entries = [{2:22,3:-1,9:1},{2:45,3:10,9:1}]
	begin = game.begin_objective(goal,100)
	assert(game.trip.path==[1,3] and begin.goal==3 and begin.item==22)
	game.trip.entering(-2)
	game.map_id = 3
	game.trip.entered(-1)
	assert(game.progress({}).quest_mount and game.seeking==33)
	var npc := {"type":"npc","map":3,"id":40,"pickup":false}
	assert(game.begin_objective(npc,100).quest_mount and game.motion.navigating)
	game.riding = true
	assert(not game.begin_objective(npc,100).has("quest_mount"))
	game.riding = false
	game.markers.npc[0][2] = 1099
	assert(not game.begin_objective(npc,100).has("quest_mount"))
	npc.map = 9
	assert(game.begin_objective(npc,100).warning=="Không tìm thấy đường đi tương ứng!")
	game.map_id = 1
	game.journal = {"tasks":{"100":{"TargetPos":"20|5"}}}
	game.markers.npc = []
	var use := {"type":"use","id":0,"map":3}
	assert(game.begin_objective(use,100).item==22)
	game.trip.entering(-2)
	game.map_id = 3
	game.trip.entered(-1)
	assert(game.progress({}).target==Vector2i(400,100) and not game.seeking)
	game.free()
