# Luật chơi, đường đi và chữ hiển thị, so với kết quả của bản C# gốc. scripts/compare_reference.py gọi với "--<loại> <file>".
extends "../parts/suite.gd"

const KINDS := {"points":"compare_points",
	"routes":"compare_routes",
	"journeys":"compare_journeys",
	"graph":"compare_graph",
	"stick":"compare_stick",
	"motion":"compare_motion",
	"gait":"compare_gait",
	"journal":"compare_journal",
	"quests":"compare_quests",
	"equipment":"compare_gear",
	"magic":"compare_magic",
	"spells":"compare_spells",
	"quick":"compare_quick",
	"legacy":"compare_legacy",
	"weighted":"compare_weighted",
	"formatting":"compare_formatting",
	"algorithms":"compare_algorithms",
	"numbers":"compare_numbers",
	"timers":"compare_timers",
	"conversions":"compare_conversions",
	"conditions":"compare_conditions",
	"geometry":"compare_geometry"}

func run():
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not KINDS.has(args[0].trim_prefix("--")):
		push_error("Cách dùng: -- --<loại> <file>")
		quit(1)
		return
	await call(KINDS[args[0].trim_prefix("--")],args[1])

func compare_points(path:String):
	const Coordinates = preload("res://src/game/world/coordinates.gd")
	var samples := FileAccess.open(path,FileAccess.READ)
	var cases := 0
	var mismatches := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var value := Vector2(row.x,row.y)
		var cell := Coordinates.unpack(int(row.word))
		var moved := cell+Vector2i(17,-13)
		var truncated = Coordinates.truncate(value)
		var results := {
			"cell":cell,"moved":moved,"equal":cell==moved,
			"empty":cell==Vector2i.ZERO,"floatEmpty":value==Vector2.ZERO,
			"same":Vector2(cell)==value,"different":Vector2(cell)!=value,
			"hash":Coordinates.point_hash(cell),
			"floatHash":Coordinates.point_hash(truncated) if truncated!=null else null,
			"nearest":Coordinates.nearest(value),"upper":Coordinates.ceiling(value),"truncated":truncated
		}
		for key in results:
			var expected = row[key]
			if expected is Array:
				expected = Vector2i(expected[0],expected[1])
			if expected!=results[key]:
				if mismatches<3:
					print("DIFF ",key," ",value," expected=",expected," actual=",results[key])
				mismatches += 1
		cases += 1
	if mismatches:
		print("FAIL coordinates ",mismatches," differences in ",cases," cases")
		quit(1)
	else:
		print("PASS coordinates ",cases)
		quit()

func compare_routes(path:String):
	const Route = preload("res://tests/route.gd")
	var samples := FileAccess.open(path,FileAccess.READ)
	var cases := 0
	var failed := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var mask:PackedByteArray = row.map.hex_decode() if row.size!=1024 else FileAccess.get_file_as_bytes(path.get_base_dir()+"/land.bin")
		var grid := Route.new(mask,int(row.size))
		assert(Vector3i(grid.formula,grid.limit,grid.maximum)==Vector3i(row.defaults[0],row.defaults[1],row.defaults[2]))
		var covered := Route.touched(Vector2(row.px,row.py))
		var contacts:Array[Vector2i] = []
		for y in range(covered.position.y,covered.end.y):
			for x in range(covered.position.x,covered.end.x):
				contacts.append(Vector2i(x,y))
		assert(contacts==vector_list(row.contacts))
		var mode := int(row.mode)
		var events := []
		if mode>=0:
			grid.diagonal = (mode&1)!=0
			grid.heavy = (mode&2)!=0
			grid.reopen = (mode&4)!=0
			grid.turns = (mode&8)!=0
			grid.formula = (mode>>4)+1
			grid.estimate = 1+mode%4
			grid.maximum = 5
			grid.enabled = mode%3==0
			grid.tie = mode%2==1
			grid.limit = 5 if mode%7==0 else 2000
			grid.debug_steps = mode%11==0
			grid.debug_path = true
			for x in grid.side:
				for y in grid.side:
					grid.penalty.append((x+3*y)%7)
			var handle = weakref(grid)
			grid.visit.connect(func(event):
				events.append(event)
				if mode%22==0 and events.size()==7:
					handle.get_ref().cancel())
		var expected_id := Vector2i(int(row.xy[0]),int(row.xy[1]))
		assert(Route.key(expected_id)==int(row.guid) and Route.from_key(int(row.guid))==expected_id)
		var ends := vector_list([row.start,row.end])
		if row.ordinary!=null:
			assert(grid.find(ends[0],ends[1])==vector_list(row.ordinary))
		if mode<0:
			grid.configure_scene()
		var found := grid.find(ends[0],ends[1])
		var blocked := grid.barrier(ends[0],ends[1])
		cases += 1
		if not grid.stopped or not preload("res://tests/contracts.gd").equal(events,row.events):
			if failed<3:
				print("TRACE FAIL ",cases," ",events.slice(0,5)," ",row.events.slice(0,5))
			failed+=1
		if found!=vector_list(row.path) or grid.smooth(found)!=vector_list(row.smooth) or blocked!=row.blocked:
			if failed<3:
				print("FAIL route ",cases," ",found," expected ",row.path," barrier ",blocked,"/",row.blocked)
			failed += 1
	if failed:
		print("FAIL routes ",failed)
		quit(1)
		return
	print("PASS routes ",cases)
	quit()

func vector_list(values:Array) -> Array[Vector2i]:
	var result:Array[Vector2i] = []
	for value in values:
		result.append(Vector2i(int(value[0]),int(value[1])))
	return result

func compare_journeys(path:String):
	var world := preload("res://src/game/world/terrain.gd").new()
	world.mask = FileAccess.get_file_as_bytes(path.get_base_dir()+"/land.bin")
	world.zones = FileAccess.get_file_as_bytes(path.get_base_dir()+"/zones.bin")
	var samples := FileAccess.open(path,FileAccess.READ)
	var cases := 0
	var failed := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var ends := vector_list([row.start,row.end,row.origin,row.target])
		if cases>=180:
			var index := (390+cases-179)*1024+170
			world.zones[index] = world.zones[390*1024+170]
			world.mask[index] = 0
			world.mask[index-1024] = 1
		assert(world.has_path(ends[0],ends[1])==row.connected,str(cases))
		assert(world.linear_point(ends[0],ends[1])==Vector2(row.linear[0],row.linear[1]),str(cases))
		cases += 1
		assert(world.can_move(Vector2i(Vector2(ends[0])/20.0))==row.valid,str(cases))
		if not row.valid:
			# Unity đứng im khi ở trong tường, game thì bước ra (KiemTheMobile#401).
			continue
		var found := world.journey(ends[0],ends[1],ends[0])
		var match_path := (found.path==null)==(row.path==null)
		if match_path and row.path!=null:
			# Các điểm ở giữa khác có chủ ý: đường của Unity nối góc ô nên cắt qua tường (KiemTheMobile#401).
			match_path = found.path.is_empty()==row.path.is_empty()
			if match_path and row.path:
				var expected := vector_list([row.path[0],row.path[-1]])
				match_path = Vector2i(found.path[0])==expected[0] and Vector2i(found.path[-1])==expected[1]
		if not match_path or found.origin!=Vector2(ends[2]) or found.target!=Vector2(ends[3]):
			if failed<3:
				print("FAIL journey ",cases," ",found," expected ",row)
			failed += 1
	world.free()
	if failed:
		print("FAIL journeys ",failed)
		quit(1)
		return
	print("PASS journeys ",cases)
	quit()

func compare_graph(path:String):
	const Graph = preload("res://tests/graph.gd")
	const Heap = preload("res://tests/priority.gd")
	const Travel = preload("res://src/game/world/travel.gd")
	const Checks = preload("res://tests/contracts.gd")
	var data = JSON.parse_string(FileAccess.get_file_as_string(path.get_base_dir()+"/travel.json"))
	var travel := Travel.new(data)
	var samples := FileAccess.open(path,FileAccess.READ)
	var cases := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		cases += 1
		match row.kind:
			"world":
				var route = travel.find(row.item,row.start,row.ends)
				assert(travel.selected==row.selected and Checks.equal(route,row.path),str(cases))
				if row.edge!=null:
					var link:Array = travel.edge(row.start,route[1],Vector2(3500,2750))
					var actual := [link[2],link[3],link[6]]
					for offset in [10,11,40,41]:
						actual.append(Travel.action(link,Vector2(link[2]+offset,link[3])))
					actual.append_array([Travel.wait_action(5,6,false),Travel.wait_action(6,6,false),Travel.wait_action(7,6,true)])
					assert(Checks.equal(actual,row.edge),str([cases,actual,row.edge]))
			"shortest":
				var graph := Graph.new()
				for edge in row.edges:
					graph.add(edge[0],edge[1],edge[2])
				assert(Checks.equal(graph.path(row.start,[row.ends[0]]),row.one))
				assert(Checks.equal(graph.path(row.start,row.ends),row.many))
				assert(Checks.equal(graph.path(row.start,[row.ends[0]],true),row.slowOne))
				assert(Checks.equal(graph.path(row.start,row.ends,true),row.slowMany))
			"heap":
				var queue := Heap.new(row.reverse)
				for i in row.weights.size():
					queue.append(i,row.weights[i])
				if row.weights.size()>1:
					queue.update(1,10 if row.reverse else -1)
				for expected in row.result:
					assert(queue.at(0)==expected and queue.pop()==expected)
				assert(queue.pop()==null)
			_:
				quit(1)
				return
	print("PASS graph ",cases)
	quit()

func compare_stick(path:String):
	var pad = preload("res://src/game/pad.gd").new()
	var small_pad = preload("res://src/game/pad.gd").new()
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		for factor in [1.0,0.5]:
			var current = pad if factor==1.0 else small_pad
			current.axis = int(row.axis)
			current.snap_x = bool(int(row.snaps)&1)
			current.snap_y = bool(int(row.snaps)&2)
			current.dead_zone = -row.zone
			current.handle_range = -row.range
			var p := Vector2(row.x,1080-row.y)*float(factor)
			var event:InputEvent
			if row.phase=="drag":
				event = Touch.drag(0,p)
			else:
				event = Touch.contact(0,p,row.phase=="down")
			var view := Vector2(2230,1080)*float(factor)
			current.accept(event,view)
			assert(current.intent.distance_to(Vector2(row.dx,-row.dy))<0.00001, str([count,row,current.intent]))
			var visual:Dictionary = current.presentation(view)
			assert(visual.center.distance_to(Vector2(row.cx,1080-row.cy)*float(factor))<0.001)
			assert(visual.offset.distance_to(Vector2(row.kx,-row.ky)*float(factor))<0.001)
		count += 1
	print("PASS floating stick ",count)
	quit()

func compare_motion(path:String):
	var motion = preload("res://src/game/motion.gd").new()
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		if row.has("angle"):
			assert(motion.DIRECTIONS[motion.sector(row.angle)]==Vector2(row.x,row.y))
		else:
			var hero := Vector2(row.x,row.y)
			var offset := Vector2(row.dx,row.dy)
			assert(motion.heading(offset)==row.dir)
			assert(preload("res://src/game/world/coordinates.gd").approach(hero,hero+offset)==Vector2(row.a,row.b))
		count += 1
	assert(motion.sample(Vector2.RIGHT,0)==0)
	assert(motion.sample(Vector2.UP,199)==-1)
	assert(motion.sample(Vector2.UP,200)==12)
	assert(motion.sample(Vector2.UP,1199)==-1)
	assert(motion.sample(Vector2.UP,1200)==12)
	assert(motion.sample(Vector2.ZERO,1210)==-2)
	assert(motion.sample(Vector2.ZERO,1220)==-1)
	assert(motion.sample(Vector2.UP,1420)==-1)
	print("PASS movement directions ",count)
	quit()

func compare_gait(path:String):
	var factions := preload("res://tests/faction_rules.gd").new()
	var role = preload("res://src/game/field.gd").new()
	root.add_child(role)
	const Attributes = preload("res://tests/office_marks.gd")
	const Card = preload("res://src/game/inspection.gd")
	const Target = preload("res://src/game/auto_target.gd")
	const PALETTES = [preload("res://src/ui/contact_row.gd").COLORS,preload("res://src/ui/ranking_row.gd").COLORS,
		preload("res://src/ui/mini_team.gd").SCHOOL_COLORS,preload("res://src/ui/account/role_choices.gd").COLORS]
	var timing := preload("res://src/game/skill_timing.gd").new()
	timing.confirm({},1000)
	const Motion = preload("res://src/game/motion.gd")
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		if row.has("id"):
			factions.compare(row,Card,Target,PALETTES)
		elif row.has("readyMs"):
			timing.update({"attack_speed":int(row.speed)},{})
			var threshold := 1000+int(row.readyMs)
			assert(not timing.ready(threshold-1) and timing.ready(threshold))
			Attributes.windows(role,row)
			if row.has("marks") and row.marks!=null:
				Attributes.events(role,row.marks,preload("res://src/infra/network/driver.gd").new())
		else:
			assert(Motion.should_walk(row.value,row.limit)==row.walk)
			role.motion.walking = false
			assert(role.motion.velocity(row.speed)==row.pixels)
			assert(absf(Motion.cycle_ms(row.speed)-row.duration*1000)<0.001)
		count += 1
	role.free()
	print("PASS gait ",count)
	quit()

func compare_journal(path:String):
	const Loader = preload("res://src/infra/content/asset_loader.gd")
	const Checks = preload("res://tests/contracts.gd")
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.journal = Loader.journal(FileAccess.get_file_as_bytes(path.get_base_dir()+"/journal.json"))
	var samples := FileAccess.open(path,FileAccess.READ)
	for key in ["tasks","schedule"]:
		if not Checks.equal(game.journal[key],JSON.parse_string(samples.get_line())):
			print("FAIL journal ",key)
			quit(1)
			return
	var count := 2
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var actual:Dictionary = game.schedule(row.id,row.now)
		if actual.state!=row.state or actual.all!=row.all or actual.next!=row.next:
			print("FAIL time ",row.id," ",row.now," ",actual)
			quit(1)
			return
		count += 1
	for day in range(2,9):
		var agenda:Dictionary = game.agenda(day,0)
		var expected := 0
		for row in game.journal.schedule.values():
			for value in row.DayOfWeek:
				if int(value)==day:
					expected += 1
		assert(expected>0 and agenda.entries.size()==expected)
	game.free()
	print("PASS journal ",count)
	quit()

func compare_quests(path:String):
	const Loader = preload("res://src/infra/content/asset_loader.gd")
	const Proto = preload("res://src/infra/network/proto.gd")
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	var driver = preload("res://src/infra/network/driver.gd").new()
	game.journal = Loader.journal(FileAccess.get_file_as_bytes(path.get_base_dir()+"/journal.json"))
	game.tasks.start(game.journal.tasks,[{1:40,2:101,3:0}],[])
	var samples := FileAccess.open(path,FileAccess.READ)
	game.online = true
	game.alive = true
	game.map_id = 1
	game.trip.links = preload("res://src/game/world/travel.gd").new({"groups":{"-1":{"maps":[1.0,6.0]}},"items":{},"common":[]})
	game.destinations = game.trip.links.definitions.groups
	game.terrain.grid.side = 32
	game.terrain.grid.mask.resize(1024)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(1024)
	game.hero = Vector2(40,40)
	game.markers = {"npc":[[3571,"Test",100,100]]}
	game.stage.sprites.crowd.units = [[501,3571,"B",130,100,0,false],[502,3571,"A",100,100,0,false]]
	assert(game.follow(101).target==Vector2i(100,100))
	assert(game.arrival().is_empty())
	game.hero = game.motion.advance(game.terrain,game.hero,Vector2.ZERO,10,0,2)
	assert(game.arrival()=={"npc":502} and game.arrival().is_empty())
	game.map_id = 20
	assert(game.follow(101).warning=="Không tìm thấy đường đi tương ứng!")
	game.map_id = 1
	game.tasks.start(game.journal.tasks,[],[{1:0,2:100}])
	assert(game.tasks.goal(101,151).is_empty())
	assert(game.tasks.goal(101,1).id==6786)
	game.markers = {"npc":[[6786,"A",80,80],[6786,"B",100,100]]}
	game.hero = Vector2(100,100)
	game.stage.sprites.crowd.units = []
	assert(game.follow(101).is_empty() and game.seeking==6786)
	assert(game.arrival(0).is_empty())
	game.stage.sprites.crowd.units = [[503,6786,"B",100,100,0,false]]
	assert(game.arrival(90).is_empty() and game.arrival(100)=={"npc":503})
	game.stage.sprites.crowd.units = []
	game.follow(101)
	assert(game.arrival(200).is_empty() and game.arrival(3200).has("warning"))
	assert(game.arrival(3300).is_empty())
	var count := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var def:Dictionary = game.journal.tasks[str(int(row.id))]
		var goal:Dictionary = game.tasks.destination(def,row.ready)
		if row.ready or int(def.TargetType) in [0,5,6,8]:
			assert(goal.id==def.DestNPC and goal.map==def.DestMapCode)
		elif int(def.TargetType) in [1,2,7]:
			assert(goal.id==def.TargetNPC and goal.map==def.TargetMapCode)
		elif def.TargetType==3:
			assert(goal.id==def.TargetNPC and goal.map==def.DestMapCode)
		elif def.TargetType==4:
			assert(goal.type=="use")
		else:
			assert(goal.is_empty())
		assert(game.tasks.ready({2:int(row.id),3:int(row.progress)})==row.ready)
		count += 1
	game.quest_updates([{"command":104,"tasks":[{1:40,2:101,3:0}],"history":[{1:0,2:100}]}])
	assert(game.tracked[0].done and game.tracked[0].progress=="1/1")
	game.quest_updates([{"command":139,"data":[40,101,-2,0,0]}])
	assert(game.tracked[0].title.begins_with("Tiếp theo: [Chính]"))
	game.journal.tasks = {"1":{"ID":1,"TaskClass":2,"Title":"A","TargetType":1,"TargetNum":3,"NextTask":2,"PrevTask":0},"2":{"ID":2,"TaskClass":2,"Title":"A","TargetType":1,"TargetNum":3,"NextTask":3,"PrevTask":1},"3":{"ID":3,"TaskClass":2,"Title":"A","TargetType":1,"TargetNum":3,"NextTask":0,"PrevTask":2}}
	game.quest_updates([{"command":104,"tasks":[],"history":[{1:2,2:1}]}])
	assert(game.tasks.completed.has(1) and game.tasks.next(2).NextTask==3)
	driver.receive_task(125,Proto.encode("task_data",{1:-1000}))
	assert(game.quest_updates(driver.take_tasks()).size()==1 and game.tasks.active.is_empty())
	var add := Proto.encode("task_data",{1:80,2:2})
	driver.receive_task(125,add)
	driver.receive_task(139,"80:2:3:4:1".to_utf8_buffer())
	driver.receive_task(139,"bad:2:-2:0:0".to_utf8_buffer())
	game.quest_updates(driver.take_tasks(),9,30)
	assert(game.magic.auras.has(Vector2i(9,83)) and not game.magic.auras.has(Vector2i(9,85)))
	assert(game.tasks.active[0][3]==3 and game.tasks.active[0][4]==4 and game.tasks.active[0][5]==1)
	driver.receive_task(139,"80:2:-2:0:0".to_utf8_buffer())
	game.quest_updates(driver.take_tasks(),9,30)
	assert(game.magic.auras.has(Vector2i(9,85)))
	assert(game.tasks.active.is_empty() and game.tasks.completed.has(2) and game.tasks.next(2).PrevTask==2)
	for cmd in [139,156]:
		driver.receive_task(125,add)
		driver.receive_task(cmd,add if cmd==156 else "80:2:-1:0:0".to_utf8_buffer())
		assert(game.quest_updates(driver.take_tasks()).size()==1 and game.tasks.active.is_empty())
	game.free()
	driver.free()
	print("PASS quest rules ",count)
	quit()

func compare_gear(path:String):
	var wardrobe := {}
	var missing_requirements := []
	var appearance = preload("res://src/game/presentation.gd")
	var rating = preload("res://src/game/rating.gd").new()
	var goods := {}
	var inventory = preload("res://src/game/inventory.gd").new()
	var gear = preload("res://src/game/equipment.gd")
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		if row.has("slots"):
			for i in row.slots.size():
				assert(gear.slot(i)==row.slots[i])
			assert(gear.slot(-1)==-1 and gear.slot(19)==-1)
			for key in row.pairs:
				var pair:Dictionary = row.pairs[key]
				assert(gear.activation(int(key))==[int(pair.Pos1),int(pair.Pos2)])
			assert(gear.activation(-1).is_empty() and gear.activation(13).is_empty())
			var world := ZIPReader.new()
			assert(world.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
			var upgrades:Dictionary = JSON.parse_string(world.read_file("upgrades.json").get_string_from_utf8())
			goods = JSON.parse_string(world.read_file("items.json").get_string_from_utf8())
			assert(gear.label(goods["100"])==row.label)
			preload("res://tests/forge_reference.gd").shop(preload("res://src/game/item_details.gd"),row.shop,
				JSON.parse_string(world.read_file("tables.json").get_string_from_utf8()))
			preload("res://tests/forge_reference.gd").mantles(preload("res://src/game/crystals.gd"),goods,row.mantles,
				preload("res://src/game/values.gd").milliseconds("2026-01-01T00:00:00"))
			preload("res://tests/forge_reference.gd").signets(preload("res://src/game/signet.gd").new(),upgrades.levels,row.signets)
			preload("res://tests/forge_reference.gd").positions(preload("res://src/game/item_details.gd"),gear,row.positions)
			preload("res://tests/forge_reference.gd").sets(preload("res://src/game/item_details.gd").new(),goods,row.suites,row.cards,upgrades,
				JSON.parse_string(world.read_file("symbols.json").get_string_from_utf8()),preload("res://src/game/calendar.gd"))
			var oracle = preload("res://tests/item_oracle.gd")
			var target = preload("res://src/game/item_details.gd").new()
			target.setup(upgrades)
			oracle.additions(row.panels.added,preload("res://src/infra/network/belongings.gd"))
			oracle.catalogs(row.panels,goods,preload("res://src/game/automation.gd"),
				preload("res://src/game/consumables.gd").new(),preload("res://src/game/camp.gd").new(),
				preload("res://src/game/crystals.gd").new())
			oracle.skills(row.panels.skills,target)
			var tip = preload("res://src/ui/item_details.gd").new()
			root.add_child(tip)
			oracle.panels(row.panels.tips,target,tip,goods,JSON.parse_string(world.read_file("symbols.json").get_string_from_utf8()))
			tip.free()
			var visuals:Dictionary = JSON.parse_string(world.read_file("visuals.json").get_string_from_utf8())
			wardrobe = visuals.parts
			preload("res://tests/forge_reference.gd").descriptions(preload("res://src/game/item_details.gd").new(),upgrades,
				row.descriptions,goods,JSON.parse_string(world.read_file("symbols.json").get_string_from_utf8()))
			preload("res://tests/forge_reference.gd").engravings(preload("res://src/game/item_details.gd").new(),
				preload("res://src/game/signet.gd").new(),upgrades,row.engravings,goods)
			preload("res://tests/forge_reference.gd").captions(preload("res://src/game/item_details.gd").new(),row.captions,goods,visuals.factions)
			preload("res://tests/forge_reference.gd").appearance(appearance,gear,wardrobe,goods,
				{"id":-1,"stars":null,"glow":0,"parts":row.fallback})
			var mix = preload("res://src/game/crystals.gd").new()
			mix.load_items(goods)
			assert(row.crystals.size()==576)
			for test in row.crystals:
				var quote:Dictionary = mix.combine([{2:int(test.a),10:int(test.binding)},{2:int(test.b),10:0}],test.bound)
				assert(quote.fee==test.fee and quote.low==test.low and quote.high==test.high)
				assert(quote.lo==test.lo and quote.hi==test.hi)
			print("PASS crystal composition ",row.crystals.size())
			assert(row.splits.size()==1008)
			for test in row.splits:
				var parts:Array = mix.split_stones({2:int(test.id),4:int(test.level),10:int(test.binding)},goods,upgrades.values,int(test.percent),test.id>200)
				assert(parts==test.ids.map(func(code):return int(code)))
			print("PASS crystal separation ",row.splits.size())
			preload("res://tests/forge_reference.gd").run(preload("res://src/game/enhance.gd").new(),
				preload("res://src/game/equip_level_up.gd").new(),row.forge,goods,upgrades)
			inventory.set_recipes(upgrades.recipes)
			rating.setup(upgrades)
			world.close()
		elif row.has("id"):
			var item:Dictionary = goods[str(int(row.id))]
			assert(inventory.usable(item)==row.usable)
			assert(inventory.coupon(item)==row.coupon)
			assert(item.IsEquip==row.equip)
			assert(inventory.can_sell(item,0)==row.sale[0] and inventory.can_sell(item,1)==row.sale[1])
			if row.allowed[0]==null:
				missing_requirements.append(int(row.id))
			preload("res://tests/forge_reference.gd").requirements(row,item,preload("res://src/game/bag_items.gd"),
				preload("res://src/game/item_details.gd"),preload("res://src/game/calendar.gd"))
			preload("res://tests/forge_reference.gd").appearance(appearance,gear,wardrobe,goods,row)
			assert(inventory.enhanceable(item)==row.enhanceable)
			assert(inventory.refined.has(int(item.ItemID))==row.refined)
			assert(inventory.limit(item)==row.limit)
			var forge := int(row.id)%17
			assert(rating.label(item,forge)==row.label,str(row.id))
			assert(rating.color(item,forge,{0:"7|12",1:"12|0"})==Color(row.color),str(row.id))
			assert(rating.label(item,forge,false)==row.basic,str(row.id))
			if item.IsEquip:
				var score:Dictionary = rating.calculate(item,forge,{0:"7|12",1:"12|0"})
				assert(score==(row.stars if row.stars!=null else {}),str(row.id))
				assert(rating.wealth_text(score.get("Value",0))==row.wealth,str(row.id))
		elif row.has("worn"):
			inventory.load_role(null)
			assert(inventory.first(3).is_empty() and inventory.count(100)==0)
			var present := []
			for quantities in [null,[],[0],[-1],[-1,1],[0,2]]:
				inventory.load_role(null if quantities==null else quantities.map(func(n):return {2:100,3:1,9:n}))
				present.append(inventory.has_item(100))
			assert(present==row.ownership and not inventory.has_item(-1))
			assert(not inventory.can_sell({},0))
			var entries := []
			for i in 40:
				entries.append({1:i+1,2:100,3:i%20-1,7:0,9:i+1,11:i})
			inventory.load_role(entries)
			assert(inventory.count(100)==row.count and inventory.count(0)==0)
			assert(inventory.slots.keys()==[0,20])
			for i in row.first.size():
				assert(inventory.first(i).get(1,-1)==row.first[i])
			assert(inventory.worn.size()==row.worn.size())
			for key in row.worn:
				assert(inventory.worn[int(key)][1]==row.worn[key])
			var w:Dictionary = inventory.weapon({16:100,17:4,26:2},goods)
			assert(w[2]==row.weapon[0] and w[4]==row.weapon[1] and w[13]==row.weapon[2] and w[9]==row.weapon[3])
			assert(inventory.weapon({16:-1},goods).is_empty())
			inventory.load_role([{3:-1,7:1,9:2,11:4},{3:-1,7:0,9:0,11:0}])
			assert(inventory.slots.is_empty())
		else:
			assert(gear.fits(gear.FEEDS,row.a,row.b)==row.feeds)
			assert(gear.fits(gear.DEFEATS,row.a,row.b)==row.defeats)
			assert(gear.fits(gear.FED_BY,row.a,row.b)==row.fedBy)
			assert(gear.fits(gear.DEFEATED_BY,row.a,row.b)==row.defeatedBy)
		count+=1
	missing_requirements.sort()
	var approved := range(3395,3399)+range(3798,3800)+range(11454,11476)+range(12788,12790)
	assert(missing_requirements==approved,str(missing_requirements))
	print("Equipment with missing requirements (reference exceptions): ",missing_requirements)
	print("PASS equipment ",count)
	quit()

func compare_magic(path:String):
	var root := path.get_base_dir()
	var symbols = JSON.parse_string(FileAccess.get_file_as_string(root+"/formats.json"))
	var descriptions = JSON.parse_string(FileAccess.get_file_as_string(root+"/descriptions.json"))
	var detail = preload("res://src/game/effect_text.gd")
	for sample in descriptions:
		var actual:String = detail.describe(symbols,sample.wire,"fallback")
		if sample.text==null:
			assert(actual=="fallback")
			continue
		assert(actual==sample.text,str([sample.wire,actual,sample.text]))
	assert(detail.describe(symbols,"","fallback")=="fallback")
	assert(detail.attributes("1_8_1_2_3|1_1_256_0_0")["1"]==[1,2,3])
	assert(detail.attributes("1_8_1_2_3|1_7_ok_0_0")["1"]==[])
	print("PASS effect descriptions ",descriptions.size())
	var attr = preload("res://src/game/attributes.gd")
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var a:Dictionary = attr.make(row.a.nAttribType,row.a.nValue,row.a.nType)
		var b:Dictionary = attr.make(row.b.nAttribType,row.b.nValue,row.b.nType)
		assert(attr.text(a)==row.label)
		assert(attr.same(a,b)==row.equal and attr.different(a,b)==row.different)
		var combined := {a.id:attr.copy(a)}
		preload("res://src/game/spells.gd").merge_values(combined,{b.id:b})
		assert(combined.size()==row.combined.size())
		for key in row.combined:
			var expected:Dictionary = row.combined[key]
			for axis in 3:
				assert(combined[int(key)].values[axis]==expected.nValue[axis])
				assert(combined[int(key)].types[axis]==expected.nType[axis])
		assert(a.values==row.a.nValue and b.values==row.b.nValue)
		var clone:Dictionary = attr.copy(a)
		assert(clone.types==row.copy.nType and clone.values==row.copy.nValue)
		clone.values[0] = 0
		assert(a.values[0]==row.a.nValue[0])
		for i in 6:
			var result = attr.combine(a,["+","-","*","/","*","/"][i],b if i<4 else int(row.n))
			var expected = row.values[i]
			assert((result==null)==(expected==null))
			if result!=null:
				assert(result.id==expected.nAttribType)
				for j in 3:
					assert(result.values[j]==expected.nValue[j] and result.types[j]==expected.nType[j])
		count+=1
	assert(attr.same(null,null) and not attr.different(null,null))
	assert(attr.combine(null,"+",null)==null)
	print("PASS attributes ",count)
	quit()

func compare_spells(path:String):
	var world := ZIPReader.new()
	assert(world.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var book = preload("res://src/game/spells.gd").new(JSON.parse_string(world.read_file("spells.json").get_string_from_utf8()))
	var symbols:Dictionary = JSON.parse_string(world.read_file("symbols.json").get_string_from_utf8())
	var schools:Dictionary = JSON.parse_string(world.read_file("visuals.json").get_string_from_utf8()).factions
	world.close()
	preload("res://tests/skill_descriptions.gd").check(path.get_base_dir().path_join("labels.jsonl"),
		preload("res://src/game/item_details.gd").new(),book,symbols,preload("res://src/game/skill_tree.gd").new(),schools)
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Array = JSON.parse_string(file.get_line())
		var id := int(row[1])
		var level := int(row[2])
		var expected:Dictionary = row[4]
		if row[0]=="auto":
			var actual:Dictionary = book.automatic(id,level)
			for key in expected:
				assert(actual[key]==expected[key])
		else:
			var actual:Dictionary = book.properties(id,level) if row[0]=="skills" else book.enchant(id,int(row[3]),level)
			assert(actual.size()==expected.size())
			for key in expected:
				var attr:Dictionary = actual[int(key)]
				for j in 3:
					assert(attr.values[j]==expected[key][0][j] and attr.types[j]==expected[key][1][j])
		count+=1
	assert(book.properties(476,66)[1290].values[0]==-2147483648)
	assert(book.properties(476,101).is_empty() and book.properties(-1,1).is_empty())
	print("PASS skill lookup ",count)
	quit()

func compare_quick(path:String):
	var quick = preload("res://src/game/quickbar.gd")
	preload("res://tests/skill_tree.gd").check_basic_weapon(quick,preload("res://src/game/skill_tree.gd"))
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	var skills := {}
	for i in range(1,10):
		skills[str(i)] = {"WeaponLimit":i+10 if i<=6 else i+14}
	var missing := skills.duplicate()
	missing.erase("1")
	var repeated := skills.duplicate(true)
	repeated["2"].WeaponLimit = 13
	var layouts := [skills,missing,repeated]
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var catalog:Dictionary = layouts[int(row.layout)]
		var slots:Array = quick.arrange(catalog,row.keys,row.category)
		for i in 10:
			assert(slots[i]==row.slots[i],str([row.layout,row.category,i,slots[i],row.slots[i]]))
		assert(quick.basic(catalog,row.category)==row.basic)
		var weapon := {}
		if row.category==-2:
			weapon = {"unknown":true}
		elif row.category!=-1:
			weapon = {"Category":row.category}
		assert(quick.usable(row.skill,weapon,row.FactionID,row.SubID)==row.allowed)
		count+=1
	print("PASS quick slots ",count)
	quit()

func compare_legacy(path:String):
	var planner = preload("res://tests/alternate_path.gd").new()
	var checks = preload("res://tests/contracts.gd")
	planner.resize(Vector2i(100,170))
	var samples := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		for x in range(75,97):
			planner.set_cell(Vector2i(x,149),false)
			planner.set_cell(Vector2i(x,168),false)
		for y in range(149,169):
			planner.set_cell(Vector2i(75,y),false)
			planner.set_cell(Vector2i(96,y),false)
		for wall in row.walls:
			planner.set_cell(Vector2i(wall[0],wall[1]),false)
		var result = planner.search(Vector2i(row.target,160))
		assert(checks.equal(planner.last_path,row.previous))
		var traced = planner.search(Vector2i(row.target,160),Vector2i(row.start[0],row.start[1]))
		assert((traced!=null)==row.success and checks.equal(planner.last_path,row.retraced))
		assert(planner.closed.size()==row.closed)
		if count==0 or not row.success:
			assert((planner.resume()!=null)==row.repeated)
			assert(checks.equal(planner.last_path,row.again))
		planner.set_cell(Vector2i.ZERO,false)
		planner.resize(Vector2i(20,10))
		var dims := [planner.capacity.x,planner.capacity.y,planner.size.x,planner.size.y,int(planner.walkable(Vector2i.ZERO))]
		assert(checks.equal(dims,row.resized))
		planner.resize(Vector2i(100,170))
		planner.clear_nodes()
		planner.clear_heap()
		for i in row.weights.size():
			var point := Vector2i(i,0)
			planner.scores[point] = row.weights[i]
			planner.enqueue(point)
		assert(planner.describe()==row.repr,str([planner.describe(),row.repr]))
		var last := Vector2i(row.weights.size()-1,0)
		assert(planner.indexes[last]==row.at)
		planner.scores[last] = 0
		planner.update(planner.indexes[last],last)
		var indices := []
		for expected in row.popped:
			assert(planner.pop().x==expected)
			indices.append(planner.indexes.get(last,-1))
			if planner.frontier.size()==1:
				indices.append(planner.indexes[planner.frontier[0]])
		assert(planner.frontier.is_empty() and checks.equal(indices,row.indices))
		planner.scores[Vector2i.ZERO] = 123
		planner.set_cell(Vector2i.ZERO,false)
		var other = preload("res://tests/alternate_path.gd").new()
		other.resize(Vector2i(5,5))
		assert(checks.equal([other.scores[Vector2i.ZERO],int(other.walkable(Vector2i.ZERO)),int(planner.walkable(Vector2i.ZERO))],row.shared))
		if count==419:
			other.resize(Vector2i(101,2))
		else:
			other.clear_nodes()
		assert(checks.equal([planner.scores.get(Vector2i.ZERO,0),planner.capacity.x,planner.capacity.y],row.reset))
		planner.scores[last] = 0
		planner.enqueue(last)
		planner.enqueue(last)
		var duplicates := [planner.frontier.size(),planner.indexes[last],planner.pop().x,planner.indexes.get(last,-1)]
		assert(checks.equal(duplicates,row.duplicates))
		planner.clear_heap()
		planner.enqueue(last)
		planner.clear_heap()
		assert(planner.indexes.get(last,-1)==row.cleared)
		if row.limits!=null:
			var probe := preload("res://tests/alternate_path.gd").new()
			probe.verify_limits(row.limits,checks)
		if not checks.equal(result,row.path):
			print("FAIL alternate ",count," ",result," ",row.path)
			quit(1)
			return
		count+=1
	print("PASS alternate paths ",count)
	quit()

func compare_weighted(path:String):
	var planner = preload("res://tests/weighted_path.gd").new()
	var checks = preload("res://tests/contracts.gd")
	var samples := FileAccess.open(path,FileAccess.READ)
	var count := 0
	var trace := []
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var i := count
		var p := Vector2(row.start[0],row.start[1])
		var q := Vector2(row.goal[0],row.goal[1])
		var geometry = preload("res://tests/line_sample.gd")
		assert(geometry.bits(geometry.slope(p,q))==row.gradient)
		for axis in 3:
			assert(geometry.bits(geometry.value(p,q,axis,i+0.5))==row.lines[axis])
		var triple := Vector3i(row.start[0],row.start[1],i)
		assert(checks.equal([triple.x,triple.y,triple.z],row.xyz))
		var input:Array = row.grid[0]+row.grid[1]
		planner.heap.clear()
		for j in input.size():
			assert(planner.add([null,0,input[j]])==row.positions[j])
		planner.replace(i%input.size(),i%13)
		planner.remove_equal(i%4)
		assert(planner.peek()[2]==row.peek)
		for expected in row.output:
			assert(planner.remove_best()[2]==expected)
		assert(planner.peek()==null)
		trace.clear()
		var listener := func(event):
			trace.append(event)
			if i%39==0 and trace.size()==6:
				planner.cancel()
		planner.visit.connect(listener)
		planner.diagonal = (i&1)>0
		planner.heavy = (i&2)>0
		planner.penalty = (i&4)>0
		planner.reopen = (i&8)>0
		planner.tie = (i&16)>0
		planner.formula = (i>>5)%6+1
		planner.limit = 3 if i%7==0 else 2000
		planner.trace = i%13==0
		planner.trace_path = i%11==0
		var result = planner.find(row.grid,Vector2i(row.start[0],row.start[1]),Vector2i(row.goal[0],row.goal[1]))
		planner.visit.disconnect(listener)
		if not checks.equal(result,row.path) or not checks.equal(planner.smooth(result),row.smooth) or not checks.equal(trace,row.trace) or planner.stopped!=row.Stopped:
			print("FAIL weighted ",count," ",result," ",row.path)
			quit(1)
			return
		count+=1
	print("PASS weighted paths ",count)
	quit()

func compare_formatting(path:String):
	const Guild = preload("res://src/ui/guild_table.gd")
	const Icons = preload("res://src/ui/money_box.gd").SPRITES
	const Details = preload("res://src/game/item_details.gd")
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		if row.has("settings"):
			preload("res://tests/play_constants.gd").check(root,row.settings,row.fee,
				preload("res://src/ui/guild.gd"),preload("res://src/ui/disconnected.gd"),
				preload("res://src/game/warehouse.gd"),preload("res://src/game/radar.gd"),
				preload("res://src/game/character_travel.gd"),preload("res://src/game/character_action.gd"),
				preload("res://src/game/stage/monster_player.gd"))
		elif row.has("rank"):
			var rank := int(row.rank)
			assert(Guild.rank_name(rank)==row.guild)
			assert(preload("res://src/ui/family_rows.gd").rank_name(rank)==row.family)
			assert((Icons[rank] if rank>=0 and rank<Icons.size() else "")==row.icon)
			assert(Details.currency(rank)==row.currency and Details.sex_name(rank)==row.sex)
		elif row.has("bytes"):
			assert(preload("res://src/ui/startup.gd").amount(int(row.bytes))==row.size_label)
		elif row.has("value"):
			var amount := int(row.value)
			const Display = preload("res://src/game/tasks.gd")
			assert(Display.money(amount)==row.money and Display.number(amount)==row.grouped)
			assert(Guild.prestige(amount)==row.grouped)
			assert(preload("res://src/ui/guild.gd").amount(amount)==row.money)
			assert(preload("res://src/ui/family.gd").money(amount)==row.money)
			assert(preload("res://src/ui/recharge.gd").money(amount)==row.money)
		else:
			var seconds := int(row.second)
			assert(preload("res://src/ui/countdown.gd").display(seconds)==row.compact)
			assert(preload("res://src/ui/welfare_slots.gd").duration(seconds)==row.online)
			if seconds>=0:
				assert(preload("res://src/game/effects.gd").clock(seconds)==row.compact)
				assert(preload("res://src/ui/account/challenge_time.gd").display(seconds+1)==row.compact)
		count += 1
	print("PASS UI formatting ",count)
	quit()

func compare_algorithms(path:String):
	const Deque = preload("res://tests/deque.gd")
	const Formula = preload("res://tests/formula.gd")
	const Breadth = preload("res://tests/breadth_path.gd")
	var input := FileAccess.open(path,FileAccess.READ)
	var q := Deque.new(0)
	var count := 0
	var vec = func(point): return Vector2i(point[0],point[1])
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		match int(row.op):
			0: q.clear()
			1,2,3: q.push(count,true)
			4,5,6: q.push(count)
			_: assert(q.pop(row.op<9)==row.value)
		assert(q.size()==row.Count and q.peek()==row.head and q.peek(false)==row.tail)
		assert(PackedInt32Array(q.values())==PackedInt32Array(row.list) and PackedInt32Array(q.values(true))==PackedInt32Array(row.back))
		var formula := Formula.new(row.expression)
		assert(formula.infix==row.Infix and formula.postfix()==row.Postfix)
		var answer = formula.result()
		if answer is float:
			var bits:int = PackedFloat32Array([answer]).to_byte_array().decode_s32(0)
			assert(str(bits)==row.answer or (is_nan(answer) and is_nan(PackedInt32Array([int(row.answer)]).to_byte_array().decode_float(0))),str(count))
		else:
			assert(answer==row.answer)
		var grid := Breadth.new()
		var steps:Array = row.steps.map(vec)
		grid.configure(Rect2i(0,0,row.w,row.h),steps,row.walls.map(vec))
		var route := grid.path(vec.call(row.start),vec.call(row.goal))
		assert(route.map(vec)==row.route.map(vec),str(count))
		var walls := [Vector2i.ONE,Vector2i.LEFT,Vector2i(row.w,row.h)]
		grid.replace_walls(walls)
		assert(grid.blocked=={Vector2i.ONE:true})
		var edge := grid.path(Vector2i(int(row.w)/2,int(row.h)/2),vec.call(row.outside))
		assert(edge.map(vec)==row.edge.map(vec),str(count))
		var cells := [Vector2(1.75,1.5),Vector2(-0.25,0)]
		grid.replace_walls(cells)
		if count%5==0:
			steps.append(Vector2(1.25,0))
		var point = func(v): return Vector2(v.x,v.y)
		var fractional := grid.path(point.call(row.origin),point.call(row.destination))
		var coordinates = func(v): return Vector2(v[0],v[1])
		assert(fractional.map(coordinates)==row.fractional.map(point),str([count,fractional,row.fractional]))
		grid.dispose()
		assert(Breadth.new().boundary(count)==row.boundary.map(func(v):return int(v)),str([count,row.boundary]))
		Breadth.new().verify_node(row.node)
		if count==0:
			Breadth.new().verify_matrix(row.matrix)
		assert(cells.is_empty() and walls.size()==3 and steps.is_empty() and grid.blocked.is_empty())
		count += 1
	print("PASS algorithm helpers ",count)
	quit()

func compare_numbers(path:String):
	const Reply = preload("res://src/infra/network/result_codes.gd")
	var expected:Array = JSON.parse_string(FileAccess.get_file_as_string(path.get_base_dir().path_join("error_codes.json")))
	var results := Reply.World.values()+Reply.Ticket.values()+Reply.Login.values()+[Reply.MATCH_ENDED]
	assert(results.size()==78 and PackedInt32Array(results)==PackedInt32Array(expected))
	print("PASS command result codes ",results.size())
	const Driver = preload("res://src/infra/network/driver.gd")
	var codes:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path.get_base_dir().path_join("codes.json")))
	assert(Driver.PROTOCOL==codes.TCPCmdProtocolVer.VerSign)
	const Values = preload("res://src/game/values.gd")
	var input := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		assert(Values.whole(row.text)==row.number and Values.whole(row.text,8)==row.tiny,str(count))
		assert(str(Values.whole(row.text,64))==row.wide,str(count))
		assert(is_equal_approx(Values.decimal(row.text),row.real),str(count))
		assert(PackedFloat32Array([Values.decimal(row.text,-3,true)]).to_byte_array().decode_s32(0)==row.single,str(count))
		assert(Values.milliseconds(row.date)==row.ms,str(count))
		assert(str(Values.whole(row.text,64,false))==row.untrimmed,str(count))
		var fields:PackedStringArray = row.csv.split("|")
		assert(JSON.parse_string(JSON.stringify(Values.numbers(fields)))==row.fields,str(count))
		assert(JSON.parse_string(JSON.stringify(Values.numbers(fields,true)))==row.decimals,str(count))
		assert(Values.join(fields)==row.words,str(count))
		var ints = Values.sequence(row.csv,"|")
		assert(Values.join(ints)==row.generic,str(count))
		assert(Values.join(ints)==row.joined)
		assert(JSON.parse_string(JSON.stringify(ints))==row.ints,str(count))
		assert(JSON.parse_string(JSON.stringify(Values.sequence(row.csv,"|",false,true)))==row.compact,str(count))
		assert(JSON.parse_string(JSON.stringify(Values.sequence(row.csv,"|",true)))==row.floats,str(count))
		assert(JSON.parse_string(JSON.stringify(Values.points(row.pair)))==row.a,str(count))
		assert(JSON.parse_string(JSON.stringify(Values.points(row.pair,"_")))==row.b,str(count))
		assert(Values.distance_units(Vector3(count,-count,0.25),count%2==0)==Vector3(row.scaled[0],row.scaled[1],row.scaled[2]))
		count += 1
	print("PASS numeric helpers ",count)
	quit()

func compare_timers(path:String):
	var suite = preload("res://tests/frame_tasks.gd")
	var tasks = preload("res://src/ui/frame_tasks.gd")
	suite.check(tasks.new())
	print("PASS frame timers ",suite.compare(path,tasks))
	quit()

func compare_conversions(path:String):
	var suite = preload("res://tests/conversion_reference.gd")
	print("PASS map and value conversions ",suite.check(path,preload("res://src/game/conversions.gd")))
	quit()

func compare_conditions(path:String):
	var suite = preload("res://tests/condition_reference.gd")
	print("PASS sprite states ",suite.check(path,root,preload("res://src/game/field.gd")))
	quit()

func compare_geometry(path:String):
	var suite = preload("res://tests/geometry_reference.gd")
	print("PASS world geometry ",suite.check(path,preload("res://src/game/geometry.gd"),preload("res://src/game/geometry_samples.gd"),
		preload("res://src/game/stage/crowd.gd").new()))
	quit()
