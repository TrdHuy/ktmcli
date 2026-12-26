extends SceneTree

const World = preload("res://src/game/field.gd")
const Travel = preload("res://src/game/world/travel.gd")
const Driver = preload("res://src/infra/network/driver.gd")
const Codec = preload("res://src/infra/network/proto.gd")
const Entry = preload("res://src/game/entry_gate.gd")

func _initialize():
	verify.call_deferred()

func verify():
	var game := World.new()
	root.add_child(game)
	var driver := Driver.new()
	driver.role_id = 37
	var data := {"common":[[1,2,100,100,80,80,100],[2,3,220,180,100,100,100]],"items":{}}
	var maps := [1,2,3]
	var args := OS.get_cmdline_user_args()
	if args.size()==4:
		data = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
		maps = [int(args[1]),int(args[2]),int(args[3])]
	game.trip.links = Travel.new(data)
	game.tables = {"maps":{}}
	for id in maps:
		game.tables.maps[str(id)] = {"Name":"Region"}
	game.terrain.grid.extent = Vector2i(512,512)
	game.terrain.grid.side = 512
	game.terrain.grid.mask.resize(512*512)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(512*512)
	var start:Array = game.trip.links.edge(maps[0],maps[1],Vector2.ZERO)
	enter(game,maps,0,Vector2(start[2],start[3]))
	game.skill_buttons.mode = 1
	game.combat.mode = 1
	game.tasks.start({"100":{"TargetType":7,"TargetNum":2,"TargetNPC":33}},[{1:8,2:100,3:0}],[])
	game.tracked = [{"id":100,"db":8,"goal":{"type":"gather","id":33,"map":maps[2]}}]
	var first:Dictionary = game.follow_mini(100,8)
	assert(first.quest_mount and not game.combat.mode and not game.skill_buttons.mode)
	assert(game.trip.itinerary.path==maps)
	var route_id:int = game.trip.itinerary.route_id
	var previous := 0
	for index in 2:
		var next:int = maps[index+1]
		var gate:Dictionary = game.portal(2.1,20)
		assert(gate.map==next and gate.attempt>previous and game.trip.itinerary.route_id==route_id)
		if previous:
			var before:float = game.trip.itinerary.deadline
			driver.map_change(Codec.encode("scmap_change",{1:37,3:next,7:5,8:previous}))
			game.progress(driver.rejection,before-5)
			assert(game.trip.itinerary.deadline==before)
		previous = gate.attempt
		driver.transfer = false
		driver.map_change(Codec.encode("scmap_change",{1:37,2:gate.key,3:next,4:gate.x,5:gate.y,7:-1}))
		assert(driver.transfer and driver.map_id==next)
		game.session({"phase":"loading_region","local_id":37})
		assert(game.trip.itinerary.loading and not game.trip.itinerary.portal)
		game.trip.entered(game.map_id,99,2)
		assert(game.trip.itinerary.loading)
		enter(game,maps,index+1,driver.spawn)
		assert(not game.trip.itinerary.loading and not game.progress({},game.trip.itinerary.poll-0.01))
		var cover := Entry.new()
		cover.begin(0)
		game.stage.sprites.state = {"display":game.display,"outfit":[],"viewport":Rect2(0,0,100,100)}
		game.display[5] = 0
		assert(not game.entry_ready(cover,349,{}) and not game.motion.path)
		game.stage.sprites.state.outfit = [[0,ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8)),[0,0,8,8,0,0],5]]
		assert(game.entry_ready(cover,400,{}) and not game.motion.path)
		var step:Dictionary = game.progress({},game.trip.itinerary.poll)
		if index==0:
			assert(step.has("path") and game.trip.itinerary.path==maps)
			game.hero = Vector2(step.target)
			game.motion.cancel()
			game.progress({},game.trip.itinerary.poll)
		else:
			assert(not game.trip.itinerary.path and game.seeking==33)
			game.arrival(5000)
			assert(game.reached==100 and game.objective.db==8)
	assert(game.trip.itinerary.route_id==route_id and game.trip.itinerary.sequence==0)
	test_rejection(game,driver,maps)
	test_waits(game)
	driver.drop()
	driver.free()
	game.free()
	print("PASS single selection, two gates, entry confirmation, delayed visuals, stale response, retry and arrival ",maps)
	quit()

func enter(game,maps:Array,index:int,point:Vector2):
	var here:int = maps[index]
	game.map_id = here
	game.markers = {"portal":[],"gather":[[33,"Leaf",int(point.x),int(point.y)]]}
	if index<2:
		var link:Array = game.trip.links.edge(here,maps[index+1],point)
		game.markers.portal = [[1,"Next",link[2],link[3],link[1],index+2,link[4],link[5],20]]
	game.session({"phase":"playing","local_id":37,"spawn":point,"name":"Sample","riding":index>0,"goods":[{2:1,3:10}]})
	game.alive = true

func test_rejection(game,driver,maps:Array):
	var edge:Array = game.trip.links.edge(maps[0],maps[1],Vector2.ZERO)
	enter(game,maps,0,Vector2(edge[2],edge[3]))
	game.navigate_map(maps[2])
	var gate:Dictionary = game.portal(2,20)
	var start:float = game.trip.itinerary.deadline-6
	driver.map_change(Codec.encode("scmap_change",{1:37,3:gate.map,7:5,8:gate.attempt}))
	game.progress(driver.rejection,start+0.5)
	assert(is_equal_approx(game.trip.itinerary.deadline,start+2.5))
	assert(game.progress({},start+2.5).has("path") and game.trip.itinerary.retried)
	game.motion.cancel()
	assert(game.progress({},start+8.5).has("warning") and not game.trip.itinerary.path)
	assert(not game.trip.request_id(maps[0],maps[1]))

func test_waits(game):
	var travel := Travel.new({"common":[[1,2,20,20,0,0,10]],"items":{"20":[0],"30":[0]},"sets":[[[1,3,-1,-1,0,0,1]]]})
	var trip = game.trip.itinerary
	var hero := Vector2(20,20)
	var bag = game.inventory
	trip.start(travel,[],1,[2],0)
	assert(trip.tick(travel,bag.entries,1,hero,false,1).use_npc)
	trip.entering(3,37)
	trip.entered(4,10)
	assert(not trip.tick(travel,bag.entries,1,hero,false,14.9))
	assert(trip.tick(travel,bag.entries,1,hero,false,15).has("warning") and not trip.path)
	trip.start(travel,[],1,[2],0)
	assert(trip.tick(travel,bag.entries,1,hero,false,20).use_npc)
	trip.entering(25,37)
	trip.entered(31,37)
	# Confirmation on the original map must not restart the transfer.
	assert(not trip.tick(travel,bag.entries,1,hero,false,31.5))
	assert(trip.tick(travel,bag.entries,1,hero,false,32).has("warning") and not trip.path)
	assert(travel.find(20,1,[3])==[1,3])
	var first = travel.network
	assert(travel.find(30,1,[3])==[1,3] and travel.network==first and travel.selected==30)
	assert(travel.find(99,1,[3])==null and travel.selected==-1)
	var passes := [{2:20,3:-1,7:0,9:-1,11:0},{2:20,3:-1,7:0,9:1,11:1}]
	# Route validation tests individual records. An invalid stack never
	# cancels a genuinely available pass, even if the sum is zero.
	bag.load_role(passes)
	trip.start(travel,passes,1,[3],0)
	assert(trip.tick(travel,bag.entries,1,hero,false,40).get("item",-1)==20)
	passes[1][9] = 0
	trip.start(travel,passes,1,[3],0)
	assert(trip.tick(travel,bag.entries,1,hero,false,50).has("warning"))
