extends SceneTree
const Touch = preload("res://tests/touch.gd")
const Channel = preload("res://infra/network/channel.gd")
const Catalog = preload("res://infra/content/catalog.gd")

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.has("--sprite-glow"):
		call_deferred("check_sprite_glow")
		return
	if args.has("--mobile-post"):
		call_deferred("check_mobile_post")
		return
	if args.size()==2 and args[0]=="--regions":
		call_deferred("check_regions",args[1])
		return
	if args.size()==2 and args[0]=="--validation":
		call_deferred("compare_validation",args[1])
		return
	if args.size()==2 and args[0]=="--roster":
		call_deferred("compare_roster",args[1])
		return
	if args.size()==2 and args[0]=="--vitals":
		call_deferred("compare_vitals",args[1])
		return
	if args.size()==2 and args[0]=="--tiles":
		var suite = preload("res://tests/map_window.gd")
		print("PASS map windows ",suite.compare(args[1],preload("res://game/world/map_layers.gd").new(),
			preload("res://infra/content/map_tiles.gd").new()))
		quit()
		return
	if args.size()==2 and args[0]=="--speech":
		call_deferred("compare_speech",args[1])
		return
	if args.size()==2 and args[0]=="--pcm":
		call_deferred("compare_pcm",args[1])
		return
	if args.size()==2 and args[0]=="--archive":
		call_deferred("compare_archive",args[1])
		return
	if args.size()==2 and args[0]=="--numbers":
		call_deferred("compare_numbers",args[1])
		return
	if args.size()==2 and args[0]=="--lifetime":
		call_deferred("compare_lifetime",args[1])
		return
	if args.size()==2 and args[0]=="--timers":
		var suite = preload("res://tests/frame_tasks.gd")
		var tasks = preload("res://ui/frame_tasks.gd")
		suite.check(tasks.new())
		print("PASS frame timers ",suite.compare(args[1],tasks))
		quit()
		return
	if args.size()==2 and args[0]=="--algorithms":
		call_deferred("compare_algorithms",args[1])
		return
	if args.size()==2 and args[0]=="--conversions":
		var suite = preload("res://tests/conversion_reference.gd")
		print("PASS map and value conversions ",suite.check(args[1],preload("res://game/conversions.gd")))
		quit()
		return
	if args.size()==2 and args[0]=="--conditions":
		var suite = preload("res://tests/condition_reference.gd")
		var run := func():
			print("PASS sprite states ",suite.check(args[1],root,preload("res://game/field.gd")))
			quit()
		run.call_deferred()
		return
	if args.size()==2 and args[0]=="--formatting":
		call_deferred("compare_formatting",args[1])
		return
	if args.size()==2 and args[0]=="--history":
		var suite = preload("res://tests/session_history.gd")
		var driver = preload("res://infra/network/driver/session.gd").new()
		print("PASS session history ",suite.check(args[1],driver,preload("res://game/tasks.gd").new()))
		quit()
		return
	if args.size()==2 and args[0]=="--windows":
		var suite = preload("res://tests/windows.gd")
		suite.manifest(preload("res://infra/content/release_xml.gd"))
		check_resource_slices()
		print("PASS Windows resources ",suite.check(args[1],preload("res://infra/content/legacy_bundle.gd")))
		quit()
		return
	if args.size()==2 and args[0]=="--versions":
		call_deferred("compare_versions",args[1])
		return
	if args.size()==2 and args[0]=="--update-group":
		call_deferred("check_update_group",args[1])
		return
	if args.size()==2 and args[0]=="--updates":
		call_deferred("compare_updates",args[1])
		return
	if args.size()==2 and args[0]=="--quests":
		call_deferred("compare_quests",args[1])
		return
	if args.size()==2 and args[0]=="--journal":
		call_deferred("compare_journal",args[1])
		return
	if args.size()==2 and args[0]=="--gait":
		call_deferred("compare_gait",args[1])
		return
	if args.size()==2 and args[0]=="--equipment":
		call_deferred("compare_gear",args[1])
		return
	if args.size()==2 and args[0]=="--spells":
		call_deferred("compare_spells",args[1])
		return
	if args.size()==2 and args[0]=="--quick":
		call_deferred("compare_quick",args[1])
		return
	if args.size()==2 and args[0]=="--magic":
		call_deferred("compare_magic",args[1])
		return
	if args.size()==2 and args[0]=="--presentation":
		call_deferred("compare_presentation",args[1])
		return
	if args.size()==2 and args[0]=="--visits":
		call_deferred("compare_visits",args[1])
		return
	if args.size()==2 and args[0]=="--routing":
		call_deferred("compare_routing",args[1])
		return
	if args.size()==2 and args[0]=="--pulse":
		call_deferred("compare_pulse",args[1])
		return
	if args.size()==2 and args[0]=="--dispatch":
		call_deferred("compare_dispatch",args[1])
		return
	if args.size()==2 and args[0]=="--geometry":
		var suite = preload("res://tests/geometry_reference.gd")
		print("PASS world geometry ",suite.check(args[1],preload("res://game/geometry.gd"),preload("res://game/geometry_samples.gd"),
			preload("res://game/actors/crowd.gd").new()))
		quit()
		return
	if args.size()==2 and args[0]=="--motion":
		call_deferred("compare_motion",args[1])
		return
	if args.size()==2 and args[0]=="--stick":
		call_deferred("compare_stick",args[1])
		return
	if args.size()==2 and args[0]=="--points":
		call_deferred("compare_points",args[1])
		return
	if args.size()==2 and args[0]=="--activities":
		call_deferred("compare_activities",args[1])
		return
	if args.size()==2 and args[0] in ["--catalogs","--visuals"]:
		call_deferred("compare_catalogs",args[1],args[0].substr(2))
		return
	if args.size()==2 and args[0]=="--graph":
		call_deferred("compare_graph",args[1])
		return
	if args.size()==2 and args[0]=="--direct":
		call_deferred("compare_direct",args[1])
		return
	if args.size()==2 and args[0]=="--journeys":
		call_deferred("compare_journeys",args[1])
		return
	if args.size()==2 and args[0]=="--weighted":
		call_deferred("compare_weighted",args[1])
		return
	if args.size()==2 and args[0]=="--incoming":
		var suite = preload("res://tests/dispatch.gd")
		var driver = preload("res://infra/network/driver/session.gd").new()
		print("PASS packet dispatch ",suite.check(args[1],driver,preload("res://tests/social_wire.gd")))
		quit()
		return
	if args.size()==2 and args[0]=="--legacy":
		call_deferred("compare_legacy",args[1])
		return
	if args.size()==2 and args[0]=="--routes":
		call_deferred("compare_routes",args[1])
		return
	if args.size()==2 and args[0]=="--contracts":
		call_deferred("compare_contracts",args[1])
		return
	if args.size()==2 and args[0]=="--accounts":
		call_deferred("compare_accounts",args[1])
		return
	call_deferred("exercise")

func exercise():
	var map_probe = preload("res://game/world/terrain.gd").new()
	map_probe.mask.resize(1024*1024)
	map_probe.mask[1*1024+2] = 1
	assert(map_probe.walkable(Vector2(39.99,40)))
	assert(not map_probe.walkable(Vector2(40,40)))
	assert(not map_probe.walkable(Vector2(40,39.99)))
	assert(not map_probe.walkable(Vector2(-0.5,40)))
	map_probe.mask[2*1024+2] = 1
	assert(map_probe.route(Vector2i(1,2),Vector2i(2,2))==[Vector2i(1,2),Vector2i(2,2)])
	assert(map_probe.route(Vector2i(1,2),Vector2i(2,1)).is_empty())
	map_probe.free()
	print("PASS movement grid boundary and axis order")
	const Sprites = preload("res://game/actors/sprites.gd")
	assert(Sprites.valid_region([0,0,8,8,-1,-1],Vector2(8,8)))
	assert(not Sprites.valid_region([1,0,8,8,0,0],Vector2(8,8)))
	assert(not Sprites.valid_region(null,Vector2(8,8)))
	print("PASS invalid sprite regions")
	var inbox := Channel.new()
	var greeting := Channel.wrap({"op":"hello"})
	assert(inbox.consume(greeting.slice(0,3)).is_empty())
	var replies := inbox.consume(greeting.slice(3)+Channel.wrap({"op":"enter"}))
	assert(replies.size()==2 and replies[1].op=="enter")
	inbox.consume("ffffffff".hex_decode())
	assert(inbox.rejected)
	var link = preload("res://infra/network/loopback.gd").new()
	root.add_child(link)
	var connected:bool = await link.exchange()
	if not connected:
		push_error("Loopback exchange failed")
		quit(1)
		return
	assert(not Catalog.valid({"schema":2},1))
	assert(Catalog.required({})==["world","actors"])
	assert(Catalog.required({"intro":{}})==["world","actors","intro"])
	var intro_clip := {"first":4,"repeat":2,"start":0,"stop":1,"scale":2,"frames":[[0,1,15,15,-42,7]]}
	const IntroLoader = preload("res://infra/content/asset_loader.gd")
	assert(IntroLoader.valid_intro(intro_clip,Vector2(16,16)))
	intro_clip.frames[0][2] = 17
	assert(not IntroLoader.valid_intro(intro_clip,Vector2(16,16)))
	var flow = preload("res://app/flow.gd").new()
	assert(flow.decide({"op":"select"})=="")
	assert(flow.decide({"op":"login"})=="login")
	flow.observe({"phase":"roster","role":1})
	assert(flow.decide({"op":"select"})=="select")
	assert(flow.decide({"op":"role_exit"})=="")
	for window in ["roster","creation"]:
		flow.observe({"phase":window})
		assert(flow.decide({"op":"role_back"})=="role_back")
		assert(flow.phase=="guest" and flow.decide({"op":"role_exit"})=="")
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	# HTTP and filesystem work finish on wall time, independent of render speed.
	var deadline := Time.get_ticks_msec()+45000
	while not scene.started and Time.get_ticks_msec()<deadline:
		await process_frame
	if not scene.started:
		push_error("No playable content within 45 seconds")
		quit(1)
		return
	var view := root.get_visible_rect().size
	var hub := Vector2(164,view.y-147)
	var strike := view-Vector2(160,147)
	var equip := Vector2(view.x-118,75)
	# Login shows neither the world nor its controls, and they ignore touches.
	while not scene.ui.form.visible:
		await process_frame
	await process_frame
	assert(not scene.post.world.visible and not scene.ui.hud.visible and not scene.ui.radar.visible)
	root.push_input(Touch.contact(0,hub,true),true)
	root.push_input(Touch.drag(0,hub+Vector2(79,0)),true)
	await process_frame
	assert(scene.snapshot().intent==Vector2.ZERO)
	root.push_input(Touch.contact(0,hub,false),true)
	# The remaining cases exercise the mounted field without a session.
	scene.ui.in_scene = true
	for gear in 2:
		root.push_input(Touch.contact(0,hub,true),true)
		for d in 8:
			root.push_input(Touch.drag(0,hub+Vector2.DOWN.rotated(d*PI/4)*79),true)
			await process_frame
			await process_frame
			var walk:Dictionary = scene.snapshot()
			assert(walk.facing==d and walk.action.ends_with("Run"))
			root.push_input(Touch.contact(1,strike,true),true)
			root.push_input(Touch.contact(1,strike,false),true)
			await process_frame
			var hit:Dictionary = scene.snapshot()
			assert(hit.striking and hit.owner==0)
			assert(hit.action==("MeleeWCut" if gear==0 else "FreeAttack"))
			while scene.snapshot().striking:
				await process_frame
		root.push_input(Touch.contact(0,hub,false),true)
		await process_frame
		assert(scene.snapshot().intent==Vector2.ZERO and scene.snapshot().action.ends_with("Stand"))
		root.push_input(Touch.contact(1,equip,true),true)
		root.push_input(Touch.contact(1,equip,false),true)
		await process_frame
		assert(scene.snapshot().armed==(gear==1))
	var field = scene.game
	for sex in [0,1]:
		field.stamina({"sex":sex,"portrait":sex*1000,"values":[100,100,25],"limits":[100,100,100]})
		assert(field.portrait==("Male_1" if sex==0 else "Female_1"))
		assert(field.sprites.textures.has(field.portrait))
		for flag in [true,false]:
			field.armed = flag
			field.striking = false
			field.step(0.0)
			var prefix:String = ("" if sex==0 else "Female-")+("MeleeW" if flag else "Free")
			assert(field.action==prefix+"NormalStand")
			for suffix in ["Run","Walk","NormalStand",("Cut" if flag else "Attack")]:
				var clip:Dictionary = field.clips[prefix+suffix]
				assert(clip.poses.size()==int(clip.count)*8)
			field.striking = true
			field.step(0.0)
			assert(field.action==prefix+("Cut" if flag else "Attack"))
			field.step(5.0)
			assert(not field.striking)
	print("PASS both character sets, all eight directions, action timing and portraits")
	print("PASS framing, flow, live HTTP assets, eight headings, multitouch, release, two sets")
	quit()

func compare_points(path:String):
	const Coordinates = preload("res://game/world/coordinates.gd")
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

func compare_accounts(path:String):
	const Proto = preload("res://infra/network/driver/proto.gd")
	const Account = preload("res://infra/network/driver/account.gd")
	var samples := FileAccess.open(path,FileAccess.READ)
	var cases := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var expected:Array = row.fields
		var matches := false
		if row.kind=="history":
			var encoded := preload("res://infra/network/driver/server_history.gd").packet(int(expected[0]),int(expected[1]),expected[2])
			matches = encoded.hex_encode()==row.hex
		elif row.kind=="request":
			var request := Proto.verify(expected[0],int(expected[1]),expected[2])
			matches = request.hex_encode()==row.hex
		else:
			var fields := Proto.new().fields(row.hex.hex_decode())
			var decoded := Account.decode(row.kind,fields)
			for index in expected.size():
				if expected[index] is float:
					expected[index] = int(expected[index])
			if row.kind=="reply":
				expected[2] = int(expected[2])
			matches = decoded.values()==expected
		cases += 1
		if not matches:
			print("FAIL account contract ",row.kind," sample ",cases)
			quit(1)
			return
	assert(Account.decode("reply",{}).mode=="1")
	assert(Account.decode("login",{1:PackedByteArray()}).is_empty())
	assert(Proto.new().fields("08ffffffffffffffffff02".hex_decode()).is_empty())
	print("PASS account contracts ",cases)
	quit()

func compare_contracts(path:String):
	const Codec = preload("res://infra/network/driver/proto.gd")
	const Checks = preload("res://tests/contracts.gd")
	var samples := FileAccess.open(path,FileAccess.READ)
	var cases := 0
	var failed := 0
	assert(Codec.decode("line_data","120461".hex_decode())==null)
	assert(Codec.decode("line_data","080180".hex_decode())==null)
	assert(Codec.decode("line_data","0a00".hex_decode())==null)
	assert(Codec.decode("line_data","0802980601".hex_decode())[1]==2)
	assert(Codec.decode("line_data","08010802".hex_decode())[1]==2)
	assert(Codec.decode("activity_icon_state_data","0a020801".hex_decode())==null)
	assert(Codec.decode("role_data","0801".hex_decode(),[1,2,12,13,14])==null)
	assert(Codec.decode("unknown",PackedByteArray())==null)
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var bytes:PackedByteArray = row.hex.hex_decode()
		for tag in row.types:
			if row.types[tag]=="date":
				row.fields[tag] = int(row.fields[tag])
		var decoded = Codec.decode(row.name,bytes)
		cases += 1
		if decoded==null or not Checks.equal(decoded,row.fields) or not entity_matches(row,decoded):
			print("FAIL decode ",row.name," ",cases)
			failed += 1
		elif Codec.encode(row.name,decoded)!=bytes:
			print("FAIL encode ",row.name," ",cases)
			failed += 1
	if failed>0:
		quit(1)
		return
	print("PASS contracts ",cases)
	quit()

func vector_list(values:Array) -> Array[Vector2i]:
	var result:Array[Vector2i] = []
	for value in values:
		result.append(Vector2i(int(value[0]),int(value[1])))
	return result

func compare_routes(path:String):
	const Route = preload("res://game/world/route.gd")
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

func compare_journeys(path:String):
	var world := preload("res://game/world/terrain.gd").new()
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
		var found := world.journey(ends[0],ends[1],ends[0])
		var match_path := (found.path==null)==(row.path==null)
		if match_path and row.path!=null:
			var expected := vector_list(row.path)
			match_path = expected.size()==found.path.size()
			if match_path:
				for i in expected.size():
					if Vector2(expected[i])!=found.path[i]:
						match_path = false
		cases += 1
		if not match_path or found.origin!=Vector2(ends[2]) or found.target!=Vector2(ends[3]) or world.can_move(Vector2i(Vector2(ends[0])/20.0))!=row.valid:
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

func entity_matches(row:Dictionary,record:Dictionary) -> bool:
	const Entity = preload("res://infra/network/driver/entity.gd")
	const Checks = preload("res://tests/contracts.gd")
	var positions := []
	for point in Entity.positions(row.name,record):
		positions.append([point.x,point.y])
	if not Checks.equal(positions,row.points):
		return false
	var extra := []
	match row.name:
		"goods_data": extra = [Entity.creator(record),Entity.describe(row.name,record)]
		"skill_data": extra = [Entity.level(record),Entity.cooling(record,3000)]
		"buffer_data","client_lua_packet": extra = [Entity.describe(row.name,record)]
		"repute_info":
			var pair := Entity.reputation(record)
			extra = [pair.x,pair.y]
		"team_info":
			if Entity.members(record)!=null:
				extra = [Entity.members(record)]
	return Checks.equal(extra,row.extra)

func compare_direct(path:String):
	const Direct = preload("res://infra/network/driver/direct.gd")
	const Proto = preload("res://infra/network/driver/proto.gd")
	var samples := FileAccess.open(path,FileAccess.READ)
	var cases := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var data:PackedByteArray = row.hex.hex_decode()
		cases += 1
		if row.name=="defaults":
			preload("res://tests/member_defaults.gd").check(Proto,row,data)
		elif row.name=="fields":
			var tag := int(row.field)
			var number := int(row.integer)
			var values := [number,float(number)/8.0,row.text]
			var types := ["long","double","text"]
			var bytes := PackedByteArray()
			var size := 0
			var reader := Proto.new()
			assert(Proto.dictionary_header(tag)==row.header)
			for i in types.size():
				Proto.append_value(bytes,tag+i,types[i],values[i])
				var length := Proto.field_size(tag+i,types[i],values[i])
				size += length
				if length>0:
					var code := reader.read_number(data)
					assert(code>>3==tag+i)
					var raw = reader.read_value(data,code&7)
					assert(not reader.invalid and Proto.scalar_value(types[i],code&7,raw)==values[i])
			assert(size==row.size and reader.cursor==size and data==bytes)
		else:
			var values := PackedInt32Array(row.values)
			var padded := PackedByteArray([9,8,7])+data+PackedByteArray([6,5,4])
			var result = Direct.read(row.name,padded,3,data.size())
			assert(result!=null and result.end==row.end and result.values==values)
			assert(Direct.write(row.name,values)==data)
	preload("res://tests/member_defaults.gd").invalid_input(Proto)
	for malformed in ["2001","0a00","08ff","00","08ffffffffffffffffff02"]:
		var bytes:PackedByteArray = malformed.hex_decode()
		assert(Direct.read("use_item",bytes,0,bytes.size())==null)
	assert(Direct.read("allocate",PackedByteArray(),1,0)==null)
	assert(Direct.write("allocate",PackedInt32Array([1]))==null)
	print("PASS direct ",cases)
	quit()

func compare_activities(path:String):
	const Activity = preload("res://infra/network/driver/activity.gd")
	const Sample = preload("res://tests/activity.gd")
	const Checks = preload("res://tests/contracts.gd")
	const REWARDS := "101,1|102,2|invalid|104,x|105,6,7|106,-3"
	var samples := FileAccess.open(path,FileAccess.READ)
	var cases := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var input := Sample.inputs(row,cases)
		var levels := Activity.reward_state(input.rows,row.level,[row.bits,row.next],row.id,true)
		var series := Activity.reward_state(input.rows,row.days,[row.bits],row.id,false)
		var online := Activity.online(input.online,100250,130000)
		var week := Activity.week(input.week)
		var actual := [levels.available,levels.state,series.available,series.state,online.seconds,
			online.available,online.next,online.current,online.info[1] if online.info!=null else null,
			week.available,week.info[2] if week.info!=null else null]
		actual.append_array(Activity.received(REWARDS,row.days))
		actual.append_array(Activity.received(REWARDS,row.days))
		actual.append(Activity.day_state(input.month,row.day))
		Activity.set_day(input.month,row.day,1)
		var shop := Activity.quote_price(input.tab,{2:5,12:71},input.prices)
		actual.append_array([input.month[3],shop.original,shop.price,shop.discount])
		for state in input.hints:
			actual.append(Activity.hint(state))
		actual.append_array([Activity.items(REWARDS),Activity.items(REWARDS)])
		if not Checks.equal(actual,row.values):
			print("FAIL activity ",cases," ",actual," expected ",row.values)
			quit(1)
			return
		cases += 1
	print("PASS activities ",cases)
	quit()

func compare_graph(path:String):
	check_itinerary()
	const Graph = preload("res://game/world/graph.gd")
	const Heap = preload("res://game/world/priority.gd")
	const Travel = preload("res://game/world/travel.gd")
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

func compare_catalogs(path:String,kind:String):
	const Loader = preload("res://infra/content/asset_loader.gd")
	const Checks = preload("res://tests/contracts.gd")
	var names := ["maps","atlas","colonies","cross","titles","offices","mantles","ranks","trades","settings"]
	var records:Dictionary
	if kind=="visuals":
		await check_audio()
		names = ["portraits","factions","effects","elements","prayers","circle","monsters","clips","actions","cues","glow"]
		records = Loader.visuals(FileAccess.get_file_as_bytes(path.get_base_dir()+"/visuals.json"))
		assert(Loader.visuals("{}".to_utf8_buffer()).is_empty())
		assert(records.parts.MaleHead["1"]=="helm11" and records.parts.FemaleHead["1"]=="helm01")
		assert(records.parts.MaleWeapon["1"]=="danshoujian01" and records.parts.Rider["1"]=="horse01")
		var look = preload("res://game/actors/presentation.gd")
		assert(look.elements(records.elements)[3].name==records.elements.Water.Name)
		assert(look.voice(records.cues,true,"Female-FreeRun")==records.cues.female.FreeRun.SoundName)
		assert(look.style(records.glow,999,999,-1)==look.style(records.glow,-1,0,0))
		for key in records.glow:
			for element in 6:
				for level in 17:
					var style:Dictionary = look.style(records.glow,int(key),element,level)
					var row:Dictionary = records.glow[key].EffectsBySeries[str(element)].EffectsByLevel[str(level)]
					assert(style.threshold==row.BodyGlowThreshold and is_equal_approx(style.star.a,row.StarAlpha))
		assert(look.style(records.glow,11,5,18)==look.style(records.glow,11,5,16))
	else:
		records = Loader.tables(FileAccess.get_file_as_bytes(path.get_base_dir()+"/tables.json"))
		assert(Loader.tables("{}".to_utf8_buffer()).is_empty())
		# The reference parses the rules of the sample map.
		records.settings = records.rules["6"]
	var samples := FileAccess.open(path,FileAccess.READ)
	for key in names:
		var expected = JSON.parse_string(samples.get_line())
		if not records.has(key) or not Checks.equal(records[key],expected):
			print("FAIL ",kind," ",key)
			quit(1)
			return
	print("PASS ",kind," ",names.size())
	quit()

func compare_stick(path:String):
	var pad = preload("res://game/input/pad.gd").new()
	var small_pad = preload("res://game/input/pad.gd").new()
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

func server_frame(command:int,body:String) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(6)
	bytes.append_array(body.to_utf8_buffer())
	bytes.encode_u32(0,bytes.size()-4)
	bytes.encode_u16(4,command)
	return bytes

func check_update_group(group:String):
	match group:
		"account": await check_updates_account()
		"world": await check_updates_world()
		"gear": await check_updates_gear()
		"panels": await check_updates_panels()
		_:
			quit(1)
			return
	print("PASS update group ",group)
	quit()

func check_updates_account():
	await check_directory()
	check_server_view()
	check_gathering()
	check_results()
	check_casting()
	check_shortcuts()
	check_status()
	check_meter()
	check_local_map()
	var bonus_panel = preload("res://ui/resource_bonus.gd").new()
	root.add_child(bonus_panel)
	preload("res://tests/resource_bonus.gd").check(bonus_panel)
	bonus_panel.free()
	await preload("res://tests/offline_maps.gd").check(preload("res://infra/content/offline_maps.gd"))
	preload("res://tests/bag_slots.gd").run(root,preload("res://ui/bag.gd").new(),preload("res://game/inventory.gd").new())
	preload("res://tests/bag_items.gd").run(root,preload("res://game/bag_items.gd"),preload("res://ui/bag.gd"),preload("res://infra/network/driver/bag_modify.gd"))
	preload("res://tests/item_details.gd").run(root,preload("res://game/item_details.gd"),preload("res://ui/item_details.gd"),preload("res://ui/item_stars.gd"))
	preload("res://tests/top_functions.gd").run(root,preload("res://ui/top_functions.gd"),preload("res://infra/network/driver/proto.gd"))
	preload("res://tests/pickup.gd").run(preload("res://game/loot.gd").new())
	preload("res://tests/equip_level_up.gd").run(root,preload("res://game/equip_level_up.gd"),preload("res://ui/equip_level_up.gd"),preload("res://infra/network/driver/forge.gd"))
	preload("res://tests/drop_motion.gd").run(preload("res://game/loot.gd").new())
	preload("res://tests/follow.gd").run(preload("res://game/world/follow.gd").new(),preload("res://game/actors/selection.gd"))
	preload("res://tests/portals.gd").run(preload("res://game/actors/portals.gd").new())
	preload("res://tests/radar.gd").run(root,preload("res://game/radar.gd"),preload("res://ui/radar.gd").new())
	check_world_map()
	check_interruption()
	check_challenge()
	check_access()
	check_revival()
	check_messages()
	await check_chat()
	check_board()
	check_team()
	preload("res://tests/role_headers.gd").run(root,preload("res://game/role_headers.gd"),preload("res://ui/role_headers.gd").new())
	preload("res://tests/enhance.gd").run(root,preload("res://game/enhance.gd"),preload("res://ui/enhance.gd"),
		preload("res://infra/network/driver/forge_notice.gd"),preload("res://infra/network/driver/forge.gd"))
	preload("res://tests/monster_headers.gd").run(root,preload("res://ui/monster_headers.gd").new())
	preload("res://tests/signet.gd").run(root,preload("res://game/signet.gd"),preload("res://ui/signet.gd"),
		preload("res://infra/network/driver/goods_notice.gd"),preload("res://infra/network/driver/forge.gd"),preload("res://infra/network/driver/proto.gd"))
	preload("res://tests/monster_face.gd").run(root,preload("res://game/field.gd").new(),preload("res://game/monster_pick.gd").new(),preload("res://ui/monster_face.gd").new())
	preload("res://tests/advertise_item.gd").run(root,preload("res://ui/advertise_item.gd"))
	preload("res://tests/warehouse.gd").run(root,preload("res://infra/network/driver/warehouse.gd"),preload("res://game/warehouse.gd"),preload("res://ui/warehouse.gd"),preload("res://infra/network/driver/proto.gd"))

func check_updates_world():
	# Let the audio mixer retire playback before this isolated group exits.
	check_music()
	check_overlays()
	check_timing()
	check_retarget()
	check_preferences()
	check_supplies()
	preload("res://tests/mobile_post.gd").run(root,preload("res://game/camera/mobile.gd").new())
	check_display()
	check_zones()
	check_camp()
	preload("res://tests/bottom_bar.gd").run(root,preload("res://ui/bottom_bar.gd").new())
	preload("res://tests/control_buttons.gd").run(root,preload("res://ui/view.gd").new(),preload("res://app/flow.gd").new())
	preload("res://tests/control_buttons.gd").mock(root,preload("res://ui/view.gd").new(),
		preload("res://infra/network/session.gd"),AidTransport,preload("res://tests/social_wire.gd"))
	check_loot()
	preload("res://tests/drop_labels.gd").run(preload("res://game/loot.gd").new(),preload("res://game/rating.gd").new())
	preload("res://tests/quick_items.gd").run(root,preload("res://game/quick_items.gd"),preload("res://ui/quick_items.gd"))
	check_auto_panel()
	check_popup_visibility()
	check_pickers()
	check_timers()
	check_attention()
	check_layers()
	check_mount_state()
	preload("res://tests/actor_opacity.gd").run(preload("res://game/actors/opacity.gd"),preload("res://game/actors/resident_opacity.gd").new())
	preload("res://tests/actor_opacity.gd").packets(root,preload("res://infra/network/driver/session.gd").new(),preload("res://infra/network/driver/proto.gd"),preload("res://game/field.gd").new())
	check_conditions()
	check_contacts()
	await check_book()
	await check_clicks()
	await check_press()
	check_duel()
	check_fight()

func check_updates_gear():
	check_profile()
	check_production()
	check_sort()
	check_titles()
	check_standing()
	check_forge()
	check_crystal_flow()
	check_submission()
	check_mail()
	check_family()
	check_roster()
	check_officers()
	preload("res://tests/equipment_glow.gd").run(preload("res://game/actors/equipment_glow.gd"))
	preload("res://tests/effect_state.gd").run(preload("res://game/actors/effect_state.gd"))
	preload("res://tests/effect_state.gd").integration(preload("res://game/actors/magic.gd").new())
	check_bursts()
	check_flights()
	check_ground_fx()
	check_quest_anchors()
	check_auras()
	check_cast_fx()
	check_level_fx()
	check_guild()
	check_membership()
	check_treasury()
	check_guild_vote()
	check_recruit()
	check_lands()
	check_welfare()
	check_daily()
	check_bonuses()
	check_monthly()
	check_school()
	check_tokens()
	check_checkout()
	check_packs()
	var caption = preload("res://ui/decoration_text.gd").new()
	root.add_child(caption)
	preload("res://tests/decoration_text.gd").check(caption)
	caption.free()

func check_updates_panels():
	check_login_view()
	check_hotkeys()
	check_toggle()
	check_skill_tree()
	check_attachments()
	check_stalls()
	check_browse()
	check_trade()
	check_exchange()
	check_spell_sounds()
	check_charts()
	check_prayer()
	check_draw()
	check_rounds()
	check_shells()
	check_wallet()
	check_merchant()
	check_aid()
	check_shop()
	check_people()
	check_nearby()
	check_agenda()
	check_creatures()
	check_quest_target_wire()
	check_frame_limits()
	check_gameplay_baseline()
	check_resource_slices()
	var rewards = preload("res://ui/rewards.gd").new()
	for row in [[1,2],[2,1],[1,3],[3,0]]:
		rewards.push({"id":row[0],"count":row[1]})
	assert(rewards.take(0.25).is_empty())
	assert(rewards.take(0.25).count==5)
	rewards.push({"id":1,"count":7})
	assert(rewards.take(0.5).id==2)
	assert(rewards.take(0.5).count==7)
	assert(rewards.take(0.5).is_empty())
	rewards.push({"id":2,"count":2})
	rewards.clear()
	assert(rewards.take(0.5).is_empty())
	rewards.free()
	preload("res://tests/reward_hint.gd").run(root,preload("res://ui/rewards.gd").new())
	check_bag_frames()
	await check_population()

func compare_updates(path:String):
	check_packet_contract(path.get_base_dir())
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.role_id = 7
	driver.active = true
	driver.character = {1:7,22:8,23:4,24:0,56:{5:{2:0,3:0}}}
	driver.peers = {9:{24:0}}
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var packet := server_frame(int(row.cmd),row.body)
		for byte in packet:
			driver.ingest(PackedByteArray([byte]))
		var player:Dictionary = driver.character
		assert(player[24]==row.pic and driver.peers[9][24]==row.other)
		assert(player[22]==row.gather and player[23]==row.make and driver.drain_notices()==row.messages)
		assert(player[56].size()==1 and player[56][5][2]==row.level and player[56][5][3]==row.exp)
		count += 1
	driver.active = false
	var batch := server_frame(106,"7")+server_frame(50056,"8:9")+server_frame(50055,"7:72")
	assert(driver.ingest(batch,106)=="7".to_utf8_buffer())
	assert(driver.character[22]==8 and driver.character[23]==9 and driver.character[24]==72)
	driver.drop()
	assert(driver.character.is_empty() and driver.peers.is_empty())
	driver.free()
	print("PASS role updates ",count)
	quit()

func compare_vitals(path:String):
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	var meters = preload("res://ui/hud/meters.gd").new()
	driver.active = true
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var n := int(row.n)
		var cap := int(row.cap)
		driver.character = {1:7,5:9,9:325000000}
		var packet := server_frame(166,"")
		packet.append_array(Proto.encode("sprite_life_change_data",{1:7,2:n,3:n+1,4:n+2,5:cap,6:cap,7:cap}))
		packet.encode_u32(0,packet.size()-4)
		driver.ingest(packet+server_frame(141,row.body))
		var notices:Array = driver.drain_notices()
		assert(notices==(["Kinh nghiệm +%d"%int(row.reward)] if row.reward>0 else []))
		meters.refresh(driver.vitals())
		assert(meters.level==int(row.body.get_slice(":",1)) and meters.labels==row.labels)
		for j in 4:
			assert(absf(meters.bars[j]-row.bars[j])<0.00001)
		count += 1
	driver.drop()
	meters.refresh(driver.vitals())
	assert(not meters.connected and meters.level==1 and meters.labels==["","",""])
	driver.free()
	print("PASS role vitals ",count)
	quit()

func compare_roster(path:String):
	var driver = preload("res://infra/network/driver/session.gd").new()
	var form = preload("res://ui/account/login/form.gd").new()
	root.add_child(form)
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		assert(driver.receive_roster("1:"+row.data))
		form.display("roster",driver.choices())
		assert(form.picker.selected==row.selection and driver.role_id==row.rows[0].id)
		assert(driver.roster.size()==row.rows.size())
		for i in row.rows.size():
			var actual:Dictionary = driver.roster[i]
			var expected:Dictionary = row.rows[i]
			for key in ["id","sex","faction","name","level"]:
				assert(actual[key]==expected[key])
			assert(str(actual.deletion)==expected.deletion)
			for j in 5:
				assert(actual.gear[j]==expected.gear[j])
			form.picker.select(i)
			form.submit()
			var intent:Dictionary = form.drain()[0]
			assert(intent.op=="select" and driver.choose(intent.index) and driver.role_id==expected.id)
		assert(not driver.choose(-1) and not driver.choose(row.rows.size()))
		count += 1
	for invalid in ["-2:","0:","1:","1:bad","1:0$1$2$A$1$0$","1:1$1$2$A$bad$0$"]:
		assert(not driver.receive_roster(invalid) and driver.role_id==0)
	form.free()
	driver.free()
	print("PASS role selection ",count)
	quit()

func compare_validation(path:String):
	await check_creation()
	var formatted := preload("res://ui/rich_text.gd").new()
	const Rules = preload("res://app/validation.gd")
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		for bits in 16:
			assert(Rules.accepts(row.text,bits&1!=0,bits&2!=0,bits&4!=0,bits&8!=0)==row.valid[bits],str(count))
		assert(Rules.number(row.text)==row.number,str(count))
		assert(Rules.email(row.text)==row.email,str(count))
		assert(preload("res://ui/text_input.gd").normalize(row.text)==row.normalized,str(count))
		assert(preload("res://infra/network/driver/group_name.gd").has_word(row.text)==row.word,str(count))
		assert(formatted.plain("<i>"+row.text+"</i>")==row.plain,str(count))
		var settings:String = row.text+"|100|300|0|0|0|0|0|0|0|0|0|0|0|1"
		assert(preload("res://game/display.gd").load_values(settings,true)[0]==row.volume,str(count))
		for bits in 4:
			assert(Rules.standardize(row.text,bits&2!=0,bits&1!=0)==row.forms[bits],str(count))
		count += 1
	for value in ["ĐườngMôn","123456","123456789012"]:
		assert(Rules.name_error(value).is_empty())
	for value in ["","12345","1234567890123","Tên Lạ","12345!"]:
		assert(not Rules.name_error(value).is_empty())
	formatted.free()
	print("PASS form rules ",count)
	quit()

class CreationSession:
	extends "res://infra/network/driver/session.gd"

	var requests := []
	var replies := {}

	func request(command:int,body:String) -> PackedByteArray:
		requests.append([command,body])
		return replies.get(command,PackedByteArray())

class SwitchSession:
	extends CreationSession
	var ports := []
	var redirect := false
	var pauses := []
	var cancel_transfer := false

	func wait_redirect(milliseconds:int):
		pauses.append(milliseconds)
		if cancel_transfer:
			drop()

	func connect_local(port:int) -> bool:
		ports.append(port)
		return true

	func request(command:int,body:String) -> PackedByteArray:
		if redirect and command==100:
			redirect = false
			requests.append([command,body])
			return "-11007:::".to_utf8_buffer()
		return super.request(command,body)

func check_creation():
	var driver = CreationSession.new()
	var flow = preload("res://app/flow.gd").new()
	var form = preload("res://ui/account/login/form.gd").new()
	var field = preload("res://game/field.gd").new()
	field.tables = {"maps":{"6":{"Name":"A"},"7":{"Name":"B"}}}
	root.add_child(form)
	root.add_child(field)
	driver.identity = "12:fixture"
	driver.replies[40000] = "999:6:7".to_utf8_buffer()
	assert(await driver.load_villages())
	assert(driver.requests[0]==[40000,"12:fixture"])
	var options:Array = field.village_options(driver.villages)
	assert(options.size()==2 and options[0].id==6)
	form.display("creation",[],options)
	flow.observe({"phase":"creation"})
	form.submit()
	assert(flow.decide(form.drain()[0])=="invalid" and not flow.issue.is_empty())
	form.nickname.text = "ĐườngMôn"
	form.sex.select(1)
	form.submit()
	var intent:Dictionary = form.drain()[0]
	assert(flow.decide(intent)=="create")
	driver.replies[102] = "-7:2345".to_utf8_buffer()
	assert(not await driver.create_role(intent))
	assert(driver.failure.contains("2s"))
	assert(driver.requests[1]==[102,"12:fixture:1:0:ĐườngMôn$:1:6"])
	driver.replies[102] = "1:10$0$0$First$5$0$|20$1$0$ĐườngMôn$1$0$".to_utf8_buffer()
	assert(await driver.create_role(intent) and driver.role_id==20)
	assert(driver.failure.is_empty())
	driver.drop()
	assert(driver.identity.is_empty() and driver.villages.is_empty())
	form.free()
	field.free()
	driver.free()
	print("PASS creation form, villages, local command 102 and newest role")

func check_regions(folder:String):
	const Region = preload("res://infra/content/region.gd")
	var updater = preload("res://infra/content/updater.gd").new()
	root.add_child(updater)
	updater.settings = {"origin":"http://127.0.0.1:41980/"}
	updater.active = {"version":"test"}
	var loader = preload("res://infra/content/asset_loader.gd").new()
	var terrain = preload("res://game/world/terrain.gd").new()
	var zip := ZIPReader.new()
	assert(zip.open(folder+"/http/v2/world.zip")==OK)
	var tables:Dictionary = loader.tables(zip.read_file("tables.json"))
	zip.close()
	var count := 0
	for id in tables.maps:
		var info:Dictionary = tables.maps[id]
		var doc = JSON.parse_string(FileAccess.get_file_as_string(folder+"/regions/"+id+".json"))
		assert(Region.valid(doc,int(id)),str([id,doc.side,Region.item(doc.grid),Region.item(doc.images)]))
		var data:Dictionary = Region.unpack(doc,folder+"/"+doc.grid.url)
		assert(not data.is_empty())
		terrain.configure(data,info)
		var size := Vector2(info.HorizontalCount,info.VerticalCount)*2048
		var ids:Array = terrain.plan(Vector2.ZERO,Rect2(Vector2(0,-size.y),size))
		assert(ids.size()==int(info.HorizontalCount*info.VerticalCount))
		assert(loader.switch_images(folder+"/"+doc.images.url,ids.size()))
		var tile:int = ids.back()
		var textures:Dictionary = loader.tiles([tile])
		assert(textures.has(tile) and textures[tile].get_size()==Vector2(2048,2048))
		assert(terrain.positions[tile].end.x==size.x)
		assert(not terrain.walkable(Vector2(-10,0)))
		assert(not terrain.walkable(Vector2(terrain.extent)*20))
		doc.grid.url = "regions/../outside.zip"
		assert(not Region.valid(doc,int(id)))
		count += 1
	for id in [1,6,1]:
		var progress := {"done":0,"total":0}
		var loaded:Dictionary = await updater.load_region(id,tables.maps[str(id)],progress)
		assert(progress.done>0 and progress.done==progress.total and not progress.has("request"))
		assert(loaded.id==id and updater.loader.tiles([1]).size()==1)
	assert((await updater.load_region(999999,tables.maps["6"],{"done":0})).is_empty())
	assert(updater.loader.tiles([1]).size()==1)
	terrain.free()
	updater.queue_free()
	await process_frame
	print("PASS map loading ",count," maps, last tile, HTTP 1/6/1, invalid descriptor")
	quit()

func check_population():
	preload("res://tests/monster_scene.gd").run(root,AidTransport,preload("res://tests/social_wire.gd"),preload("res://game/field.gd"))
	await check_crowd()
	check_gates()
	check_steering()
	check_players()
	check_conversation()
	const Codec = preload("res://infra/network/driver/proto.gd")
	var state = preload("res://infra/network/driver/population.gd").new()
	var npc := Codec.encode("npcrole",{1:21,2:90,3:"A",5:40,6:50,7:1,8:3})
	state.receive(408,npc,1)
	state.receive(408,Codec.encode("npcrole",{1:21,2:95,3:"B"}),1)
	assert(state.drain().units==[[21,90,"A",40,50,3,false]])
	state.receive(409,"21:2".to_utf8_buffer(),1)
	assert(state.drain().is_empty())
	state.receive(409,"21:1".to_utf8_buffer(),1)
	assert(state.drain().units.is_empty())
	var unit := {1:66,2:"Fox",6:101,7:202,8:4,9:0,11:7}
	state.receive(122,Codec.encode("monster_data",unit),1)
	assert(state.drain().units.is_empty())
	unit[9] = 250
	state.receive(122,Codec.encode("monster_data",unit),1)
	assert(state.stage.advance(5)==66)
	assert(state.drain().units==[[66,7,"Fox",101,202,4,true]])
	state.receive(127,"66:3".to_utf8_buffer(),1)
	assert(state.drain().units.is_empty())
	state.receive(408,npc,1)
	state.clear()
	assert(state.drain().is_empty() and state.residents.is_empty())
	print("PASS NPC duplicate, removal by map, monster HP, departure, reset")

func check_crowd():
	preload("res://tests/monster_player.gd").run(preload("res://game/actors/crowd.gd"),
		preload("res://game/actors/monster_player.gd"))
	preload("res://tests/monster_player.gd").headers(root,preload("res://game/actors/crowd.gd"),
		preload("res://ui/monster_headers.gd"))
	await preload("res://tests/unit_animation.gd").run(root,preload("res://infra/content/unit_animation.gd"),
		preload("res://infra/content/updater.gd"),preload("res://game/actors/crowd.gd"),
		preload("res://infra/content/unit_players.gd"))
	var crowd = preload("res://game/actors/crowd.gd").new()
	var area := Rect2(0,0,100,100)
	var origin := Vector2(0,100)
	crowd.reset(true,{"portal":[[2,"Town",80,40,10]]})
	crowd.replace({"units":[[20,53,"Visible",50,50,3,false],[21,63,"Away",200,50,2,true]]})
	var items:Array = crowd.visible(area,origin)
	assert(items.size()==2)
	var gate:Dictionary = crowd.next(items)
	assert(gate.resource=="portal" and crowd.next(items).is_empty())
	crowd.complete(gate,{"image":1,"frames":[[0],[1],[2],[3]]})
	assert(crowd.frame(items[0],0.75).rect==[3] and crowd.frame(items[0],1.0).rect==[0])
	var npc:Dictionary = crowd.next(items)
	assert(npc.resource=="53" and npc.direction==3)
	crowd.reset(true,{})
	crowd.complete(npc,{"image":1,"frames":[[0]]})
	assert(crowd.clips.is_empty() and crowd.visible(area,origin).is_empty())
	crowd.replace({"units":[[1,50,"A",15,10,7,true],[2,20,"B",25,20,0,false]]})
	items = crowd.visible(area,origin)
	crowd.complete(crowd.next(items),{})
	assert(crowd.next(items).resource=="20")
	print("PASS portal and resident visibility, clip timing, stale response and missing clip")

func compare_dispatch(path:String):
	var timer := preload("res://infra/network/driver/timing.gd").new()
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var now := int(row.now)
		match int(row.step):
			0: timer.enter(now)
			# Stop sets a flag which ExecuteTimer never checks.
			40: timer.restart(112,now)
			60: timer.remove(613)
			90: timer.clear()
		var actual := []
		for command in timer.INTERVAL:
			if timer.due(command,now):
				actual.append(command)
		assert(PackedInt32Array(actual)==PackedInt32Array(row.fired),str([count,actual,row.fired]))
		count+=1
	print("PASS scene timers ",count)
	quit()

func compare_motion(path:String):
	var motion = preload("res://game/motion.gd").new()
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
			assert(preload("res://game/world/coordinates.gd").approach(hero,hero+offset)==Vector2(row.a,row.b))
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

func check_gates():
	var gates = preload("res://game/gates.gd").new()
	var portals := [[99,"Town",200,100,10,7,1330,2530,100]]
	var tables := {"10":{"Level":15}}
	var point := Vector2(101,100)
	assert(gates.poll(2,Vector2(100,100),15,portals,tables).is_empty())
	assert(gates.poll(2,Vector2(99,100),15,portals,tables).is_empty())
	assert(gates.describe(portals[0],{}).is_empty())
	for name in ["city","village","faction","fight"]:
		tables["10"].MapType = name
		var info:Dictionary = gates.describe(portals[0],tables)
		assert(info.type==["city","village","faction","fight"].find(name))
		assert(info.id==7 and info.exit==Vector2i(1330,2530) and info.level==15)
		assert(info.resource=="passerby164" and info.radius==100 and info.name=="Town")
	assert(gates.poll(1.99,point,12,portals,tables).is_empty())
	assert(gates.poll(0.02,point,12,portals,tables).has("warning"))
	assert(gates.poll(2,point,12,portals,tables).is_empty())
	assert(gates.poll(2,point-Vector2.RIGHT,12,portals,tables).is_empty())
	assert(gates.poll(2,point,12,portals,tables).has("warning"))
	assert(gates.poll(2,point,15,portals,tables)=={"map":10,"key":7,"x":1330,"y":2530,"distance":99.0,"radius":100.0})
	var driver = preload("res://infra/network/driver/session.gd").new()
	var proto = preload("res://infra/network/driver/proto.gd")
	driver.role_id = 9
	driver.active = true
	driver.map_id = 1
	for error in [0,1,2,3,4,5,6]:
		driver.portal_error = ""
		driver.map_change(proto.encode("scmap_change",{1:9,3:10,7:error}))
		assert(driver.active and driver.map_id==1 and driver.portal_error.is_empty()==(error==5))
	driver.map_change(proto.encode("scmap_change",{1:9,3:10,7:5,8:71}))
	assert(driver.rejection=={"id":71,"goal":10})
	driver.map_change(proto.encode("scmap_change",{1:10,3:10,7:-1}))
	assert(driver.active and not driver.transfer)
	driver.map_change(proto.encode("scmap_change",{1:9,3:10,4:300,5:500,6:3,7:-1}))
	assert(driver.transfer and not driver.active and driver.spawn==Vector2(300,500) and driver.character[15]==3)
	driver.free()
	print("PASS portal radius, level, warning reset, errors, role and destination")

class CaptureLoad extends "res://infra/network/driver/load_performance.gd":
	var events := []
	func write(id:int,stage:String,detail:String):
		var line := "flow=%d stage=%s"%[id,stage]
		for part in detail.split(" "):
			if part.get_slice("=",0) in ["reason","result","from","teleport","to","attempt","code"]:
				line += " "+part
		events.append(line)

func compare_presentation(path:String):
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	var trace := CaptureLoad.new()
	trace.enabled = true
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		trace.events.clear()
		match row.phase:
			"enter":
				trace.ensure_enter()
				trace.ensure_enter()
			"portal":
				trace.portal(28,9,7,{},6)
				trace.response(28,9,int(row.attempt),int(row.code))
			"other":
				trace.begin("login")
		if row.phase!="portal" or row.code==-1:
			trace.loading(28)
			trace.mark("presentation_begin")
			trace.blocked_by("initial_window")
			trace.blocked_by("initial_window")
			trace.blocked_by("leader_sprite")
			var current := trace.active
			trace.reveal(Vector2.ZERO)
			if row.interrupted:
				trace.begin("enter_game")
			trace.rendered(current)
			trace.movement(Vector2.ONE)
			trace.finish("done")
		assert(trace.events==row.events,str([count,trace.events,row.events]))
		count += 1
	print("PASS load event order ",count)
	quit()

func compare_visits(path:String):
	const Index = preload("res://game/actors/sprite_index.gd")
	const Creation = preload("res://infra/network/driver/creation.gd")
	const Fields = preload("res://infra/network/driver/field_objects.gd")
	var directory:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path.get_base_dir().path_join("directory.json")))
	assert(PackedInt32Array(directory.names)==PackedInt32Array(Creation.NameResult.values()))
	assert(PackedInt32Array(directory.bases)==PackedInt32Array(Index.Base.values()))
	assert(Fields.POINT_BASE==Index.Base.GATHER and Fields.AREA_BASE==Index.Base.AREA)
	var hosts = preload("res://infra/network/driver/directory.gd").new()
	assert(hosts.load_list(directory.wire.hex_decode()))
	assert(hosts.last==directory.lastServer and hosts.by_id[hosts.last][5]=="Node 14")
	assert(hosts.groups.size()==4 and hosts.groups[1].rows[0].id==21)
	assert(hosts.groups[0].rows[0].id==directory.suggested and hosts.groups[0].rows[1].id==1)
	print("PASS name results and scene IDs ",directory.names.size()+directory.bases.size())
	const Visits = preload("res://infra/network/driver/server_history.gd")
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	var temp := "user://visits-%d.cfg"%OS.get_process_id()
	assert(not FileAccess.file_exists(temp))
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var visits := Visits.new()
		visits.path = temp
		if row.step==0:
			visits.preferences.set_value("last","history",int(row.legacy))
			visits.preferences.set_value("last","sent",bool(row.sent))
		var packet := visits.visit(row.user,int(row.id),int(row.stamp))
		assert(packet==row.hex.hex_decode(),str(count))
		assert(visits.preferences.get_value("users",row.key.sha256_text())==row.recent,str(count))
		assert(visits.preferences.get_value("users",Visits.FALLBACK.sha256_text())==row.fallback)
		assert(visits.preferences.get_value("last","id")==row.last)
		if row.step==11:
			assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))==OK)
		count += 1
	print("PASS server visits ",count)
	quit()

func compare_routing(path:String):
	const Route = preload("res://infra/network/driver/server_switch.gd")
	var route = Route.new()
	var config := {"game_port":1111,"cross_forwards":{"127.0.0.1:8000":2222,"127.0.0.1:65535":3333}}
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var role := int(row.role)
		assert(route.receive(row.hex.hex_decode(),role,config),str(count))
		assert(row.direct and route.pending and route.target.get("role",role)==row.selected)
		assert("base:"+route.suffix()==row.suffix)
		assert(row.remote==(not route.target.is_empty()))
		if row.remote:
			var endpoint := "%s:%d"%[row.host,row.port]
			assert(route.target.endpoint==endpoint and route.local_port(config)==config.cross_forwards[endpoint])
		else:
			assert(route.local_port(config)==1111)
		route.pending = false
		assert(row.retained==route.target.has("role"))
		count += 1
	print("PASS server routes ",count)
	quit()

func compare_pulse(path:String):
	var pulse = preload("res://infra/network/driver/pulse.gd").new()
	var proto = preload("res://infra/network/driver/proto.gd")
	assert("đã đầy" in pulse.sign_in("-100"))
	assert("Online" in pulse.sign_in("-2"))
	assert(pulse.sign_in("-2")==pulse.sign_in("-11006"))
	for code in ["-1","-2","-11006","-3","-10","-100","-404",""]:
		assert(not pulse.sign_in(code).is_empty())
		assert(pulse.due(5,60000).is_empty())
	assert(pulse.sign_in("42").is_empty())
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var packet:PackedByteArray = pulse.due(5,int(row.now)) if row.playing else PackedByteArray()
		assert(row.sent==not packet.is_empty())
		if row.sent:
			var fields = proto.decode("scclient_heart",packet,[1,2,4])
			assert(fields[1]==5 and fields[2]==42 and fields[4]==int(row.now)*10000)
		count += 1
	var beat := proto.encode("scclient_heart",{1:5,3:30100})
	pulse.sync(7,beat,30000)
	assert(pulse.delta==0)
	pulse.sync(5,beat,30000)
	assert(pulse.delta==100)
	pulse.reset()
	assert(pulse.delta==0 and pulse.due(5,300000).is_empty())
	print("PASS heartbeat ",count)
	quit()

func check_steering():
	var motion = preload("res://game/motion.gd").new()
	var driver = preload("res://infra/network/driver/session.gd").new()
	var world = preload("res://game/world/terrain.gd").new()
	var proto = preload("res://infra/network/driver/proto.gd")
	world.side = 64
	world.mask.resize(4096)
	world.mask.fill(1)
	world.zones.resize(4096)
	driver.role_id = 5
	driver.character = {1:5,16:300,50:10}
	driver.receive_motion(45019,proto.encode("g2_c_move_speed_changed",{1:6,2:66}))
	assert(driver.character[50]==10)
	driver.receive_motion(45019,proto.encode("g2_c_move_speed_changed",{1:5,2:20}))
	assert(driver.character[50]==20)
	var move := proto.encode("sprite_notify_other_move_data",{1:5,2:600,3:100,4:800,5:100,6:"600_100|700_100|800_100",7:2})
	driver.receive_motion(107,move)
	var event:Dictionary = driver.take_motion()[0]
	assert(driver.take_motion().is_empty())
	var start := Vector2(100,100)
	assert(motion.redirect(world,start+Vector2.RIGHT,event)==start+Vector2.RIGHT)
	var pos:Vector2 = motion.redirect(world,start,event)
	assert(pos==Vector2(600,100) and motion.path.size()==2)
	pos = motion.advance(world,pos,Vector2.ZERO,20,0,0.1)
	assert(pos==Vector2(615,100) and motion.packet.is_empty())
	driver.receive_motion(413,proto.encode("sprite_stop_move",{1:5,2:635,3:100,5:15,6:2}))
	var stop:Dictionary = driver.take_motion()[0]
	assert(driver.character[50]==15)
	pos = motion.redirect(world,pos,stop)
	assert(pos==Vector2(635,100) and motion.facing==2 and motion.path.is_empty())
	stop.stop = Vector2(700,100)
	assert(motion.redirect(world,pos,stop)==pos and not motion.path.is_empty())
	assert(motion.advance(world,pos,Vector2.ZERO,15,10,1)==stop.stop and motion.facing==2)
	event.nodes = "600_100|bad"
	motion.redirect(world,pos,event)
	assert(motion.path.is_empty())
	driver.character[16] = 0
	driver.receive_motion(107,move)
	assert(driver.take_motion().is_empty())
	driver.free()
	world.free()
	print("PASS movement correction, speed change, stop distance and final direction")

func compare_gait(path:String):
	var factions := preload("res://tests/faction_rules.gd").new()
	var role = preload("res://game/field.gd").new()
	root.add_child(role)
	const Attributes = preload("res://tests/office_marks.gd")
	const Card = preload("res://game/inspection.gd")
	const Target = preload("res://game/auto_target.gd")
	const PALETTES = [preload("res://ui/contact_row.gd").COLORS,preload("res://ui/ranking_row.gd").COLORS,
		preload("res://ui/mini_team.gd").SCHOOL_COLORS,preload("res://ui/account/login/role_choices.gd").COLORS]
	var timing := preload("res://game/actors/skill_timing.gd").new()
	timing.confirm({},1000)
	const Motion = preload("res://game/motion.gd")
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
				Attributes.events(role,row.marks,preload("res://infra/network/driver/session.gd").new())
		else:
			assert(Motion.should_walk(row.value,row.limit)==row.walk)
			role.motion.walking = false
			assert(role.motion.velocity(row.speed)==row.pixels)
			assert(absf(Motion.cycle_ms(row.speed)-row.duration*1000)<0.001)
		count += 1
	role.free()
	print("PASS gait ",count)
	quit()

func check_component():
	var loader = preload("res://infra/content/asset_loader.gd").new()
	var image := Image.create(4,4,false,Image.FORMAT_RGBA8)
	var path := "user://check-layer.zip"
	for part in [0,1,5,6,7,8,9,12,13,14,16,4,5.5]:
		var archive := ZIPPacker.new()
		assert(archive.open(path)==OK)
		archive.start_file("clip.png")
		archive.write_file(image.save_png_to_buffer())
		archive.close_file()
		archive.start_file("parts.json")
		archive.write_file(JSON.stringify([[0,part,1,1,2,2,-1,-2]]).to_utf8_buffer())
		archive.close_file()
		archive.close()
		var data:Dictionary = loader.component(path)
		if part==4 or part==5.5:
			assert(data.is_empty())
		else:
			assert(data.has("frames") and data.frames[0].has(part))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func check_players():
	preload("res://tests/role_scene.gd").run(root,AidTransport,preload("res://tests/social_wire.gd"),preload("res://game/field.gd"))
	var actor = preload("res://game/field.gd").new()
	root.add_child(actor)
	actor.visuals = {"portraits":{}}
	actor.motion.tired = true
	var movement := [{"walk":false,"from":Vector2.ZERO,"nodes":"0_0|0_60"}]
	var stats := {"values":[45,60,20],"limits":[100,90,80]}
	actor.steer(stats,movement)
	assert(not actor.motion.walking and not actor.motion.tired)
	stats.values[2] = 4
	actor.steer(stats,movement)
	# Remote movement enforces walking strictly below 5%, local requests at or below.
	assert(not actor.motion.walking and actor.motion.tired)
	stats.values[2] = 3
	actor.steer(stats,movement)
	assert(actor.motion.walking and actor.motion.tired)
	actor.free()
	check_component()
	check_spell_frames()
	var driver = preload("res://infra/network/driver/session.gd").new()
	var codec = preload("res://infra/network/driver/proto.gd")
	var game = preload("res://game/field.gd").new()
	root.add_child(game)
	driver.role_id = 9
	driver.character = {1:9,16:300,50:10}
	var data := codec.encode("role_data_mini",{2:12,3:"Guest",8:210,9:100,10:2,11:120,12:240,14:10,24:1})
	driver.receive_player(110,data)
	driver.receive_player(110,data)
	driver.advance_people(5)
	driver.advance_people(10)
	game.apply_motion(driver.take_motion())
	assert(game.players.size()==1 and game.players[12].plain and game.players[12].point==Vector2(210,100))
	assert(driver.peers[12][16]==120 and driver.peers[12][17]==240)
	driver.receive_motion(107,codec.encode("sprite_notify_other_move_data",{1:12,2:210,3:100,4:330,5:100,6:"210_100|330_100",7:3}))
	driver.receive_motion(45019,codec.encode("g2_c_move_speed_changed",{1:12,2:20}))
	game.apply_motion(driver.take_motion())
	game.base_clips = {"FreeRun":{"count":8,"period":30},"FreeNormalStand":{"count":10,"period":100}}
	var area := Rect2(0,0,600,600)
	var list:Array = game.advance_players(0.1,Vector2(0,200),area)
	assert(list.size()==1 and list[0].pos==Vector2(240,100) and list[0].player=="FreeRun")
	assert(list[0].frame/8==6)
	game.online = true
	for direction in 8:
		game.motion.facing = direction
		game.step(0.0)
		assert(game.pad.octant==direction)
		game.players[12].motion.facing = direction
		var pose:Array = game.advance_players(0.0,Vector2(0,200),area)
		assert(pose[0].frame/10==direction)
	assert(game.hero==Vector2(7800,3400) and driver.character[50]==10)
	driver.receive_motion(413,codec.encode("sprite_stop_move",{1:12,2:250,3:100,5:15,6:4}))
	game.apply_motion(driver.take_motion())
	assert(game.players[12].point==Vector2(250,100))
	driver.receive_player(50134,codec.encode("role_data_mini",{2:12,15:20}))
	game.apply_motion(driver.take_motion())
	assert(not game.players[12].plain)
	var parts := {"MaleArmor":{"0":"armor00"},"FemaleArmor":{"0":"armor00"},
		"MaleWeapon":{"0":"kongshou","1":"danshoujian01"},"FemaleWeapon":{"0":"kongshou"},
		"MaleHead":{"0":"helm00","1":"helm11"},"FemaleHead":{"0":"helm00","1":"helm01"},
		"Rider":{"1":"horse01"}}
	game.visuals = {"parts":parts}
	game.items = {"3737":{"ResMale":1,"ResFemale":1}}
	var gear := [100,0,3737,0,3737]
	var look := preload("res://game/actors/presentation.gd")
	assert(look.wardrobe(parts,game.items,true,gear,false).Head=="helm11")
	var alt:Dictionary = look.wardrobe(parts,game.items,false,gear,true)
	assert(alt.Head=="helm01" and alt.Rider=="horse01" and alt.Armor=="armor00" and alt.Mantle=="")
	driver.receive_player(50134,codec.encode("role_data_mini",{2:12,16:3737,20:3737}))
	game.apply_motion(driver.take_motion())
	game.base_clips.MeleeWNormalStand = {"count":10,"period":100}
	var armed:Array = game.advance_players(0.1,Vector2(0,200),area)
	assert(armed.size()==1 and armed[0].player=="MeleeWNormalStand" and game.players[12].skin.Rider=="")
	driver.receive_player(50134,codec.encode("role_data_mini",{2:12,20:3737}))
	game.apply_motion(driver.take_motion())
	assert(game.players[12].plain and game.players[12].pose_set=="Free")
	driver.receive_player(127,"12:0".to_utf8_buffer())
	game.apply_motion(driver.take_motion())
	assert(game.players.is_empty() and driver.peers.is_empty())
	driver.free()
	game.free()
	print("PASS nearby player join, deduplication, path, stop, gear and leave")

func compare_journal(path:String):
	const Loader = preload("res://infra/content/asset_loader.gd")
	const Checks = preload("res://tests/contracts.gd")
	var game = preload("res://game/field.gd").new()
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
	const Loader = preload("res://infra/content/asset_loader.gd")
	const Proto = preload("res://infra/network/driver/proto.gd")
	var game = preload("res://game/field.gd").new()
	root.add_child(game)
	var driver = preload("res://infra/network/driver/session.gd").new()
	game.journal = Loader.journal(FileAccess.get_file_as_bytes(path.get_base_dir()+"/journal.json"))
	game.tasks.start(game.journal.tasks,[{1:40,2:101,3:0}],[])
	var samples := FileAccess.open(path,FileAccess.READ)
	game.online = true
	game.alive = true
	game.map_id = 1
	game.travel = preload("res://game/world/travel.gd").new({"groups":{"-1":{"maps":[1.0,6.0]}},"items":{},"common":[]})
	game.terrain.side = 32
	game.terrain.mask.resize(1024)
	game.terrain.mask.fill(1)
	game.terrain.zones.resize(1024)
	game.hero = Vector2(40,40)
	game.markers = {"npc":[[3571,"Test",100,100]]}
	game.sprites.crowd.units = [[501,3571,"B",130,100,0,false],[502,3571,"A",100,100,0,false]]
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
	game.sprites.crowd.units = []
	assert(game.follow(101).is_empty() and game.seeking==6786)
	assert(game.arrival(0).is_empty())
	game.sprites.crowd.units = [[503,6786,"B",100,100,0,false]]
	assert(game.arrival(90).is_empty() and game.arrival(100)=={"npc":503})
	game.sprites.crowd.units = []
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

func check_conversation():
	var driver = preload("res://infra/network/driver/session.gd").new()
	var view = preload("res://ui/conversation.gd").new()
	root.add_child(view)
	const Codec = preload("res://infra/network/driver/proto.gd")
	var fields := {1:5,2:40,3:"Text",4:{7:"Choice"},7:{99:"ref"}}
	driver.population.receive(408,Codec.encode("npcrole",{1:40,2:21,3:"Visitor"}),1)
	driver.dialog_frame(50005,Codec.encode("g2_c_lua_npcdialog",fields))
	view.display(driver.take_dialog())
	assert(view.visible and view.header.text=="Visitor" and not view.accept.visible)
	view.answer(7)
	var click:Dictionary = view.drain()[0]
	var answer = Codec.decode("c2_g_lua_npcdialog",driver.reply_bytes(click))
	assert(answer[1]==5 and answer[2]==40 and answer[3]==7 and answer[5][99]=="ref")
	fields[1] = 6
	fields[5] = [{1:31,2:2,3:1}]
	fields[6] = true
	driver.dialog_frame(50005,Codec.encode("g2_c_lua_npcdialog",fields))
	assert(driver.reply_bytes(click).is_empty())
	var game = preload("res://game/field.gd").new()
	root.add_child(game)
	game.items = {"31":{"Name":"Item","IconBundleDir":"D","Icon":"N"}}
	view.display(game.describe_dialog(driver.take_dialog()))
	assert(view.current.items[0].name=="Item" and view.current.items[0].icon.is_empty())
	var mixed:Dictionary = game.describe_dialog({"items":[{"id":999},{"id":31,"quantity":1,"bound":0}]})
	assert(mixed.items.size()==1 and mixed.items[0].index==1)
	game.free()
	assert(view.current.choices.is_empty() and view.accept.visible and view.accept.disabled)
	view.pick(0)
	view.confirm()
	var item = Codec.decode("c2_g_lua_npcdialog",driver.reply_bytes(view.drain()[0]))
	assert(item[3]==0 and item[4][1]==31 and item[4][2]==2 and item[4][3]==1)
	driver.dialog_frame(50033,[])
	view.display(driver.take_dialog())
	assert(not view.visible)
	view.free()
	driver.free()
	preload("res://tests/npc_options.gd").run(root,preload("res://game/field.gd").new(),preload("res://game/npc_shortcut.gd").new(),
		preload("res://ui/npc_talk.gd").new(),preload("res://ui/conversation.gd").new(),preload("res://infra/network/driver/session.gd").new(),Codec,preload("res://ui/item_details.gd").new())
	print("PASS NPC options, item selection, parameters, replacement and close")

func compare_gear(path:String):
	var wardrobe := {}
	var missing_requirements := []
	var appearance = preload("res://game/actors/presentation.gd")
	var rating = preload("res://game/rating.gd").new()
	var goods := {}
	var inventory = preload("res://game/inventory.gd").new()
	var gear = preload("res://game/equipment.gd")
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
			preload("res://tests/forge_reference.gd").shop(preload("res://game/item_details.gd"),row.shop,
				JSON.parse_string(world.read_file("tables.json").get_string_from_utf8()))
			preload("res://tests/forge_reference.gd").mantles(preload("res://game/crystals.gd"),goods,row.mantles,
				preload("res://game/math/values.gd").milliseconds("2026-01-01T00:00:00"))
			preload("res://tests/forge_reference.gd").signets(preload("res://game/signet.gd").new(),upgrades.levels,row.signets)
			preload("res://tests/forge_reference.gd").positions(preload("res://game/item_details.gd"),gear,row.positions)
			preload("res://tests/forge_reference.gd").sets(preload("res://game/item_details.gd").new(),goods,row.suites,row.cards,upgrades,
				JSON.parse_string(world.read_file("symbols.json").get_string_from_utf8()),preload("res://game/calendar.gd"))
			var oracle = preload("res://tests/item_oracle.gd")
			var target = preload("res://game/item_details.gd").new()
			target.setup(upgrades)
			oracle.additions(row.panels.added,preload("res://infra/network/driver/belongings.gd"))
			oracle.catalogs(row.panels,goods,preload("res://game/automation.gd"),
				preload("res://game/consumables.gd").new(),preload("res://game/camp.gd").new(),
				preload("res://game/crystals.gd").new())
			oracle.skills(row.panels.skills,target)
			var tip = preload("res://ui/item_details.gd").new()
			root.add_child(tip)
			oracle.panels(row.panels.tips,target,tip,goods,JSON.parse_string(world.read_file("symbols.json").get_string_from_utf8()))
			tip.free()
			var visuals:Dictionary = JSON.parse_string(world.read_file("visuals.json").get_string_from_utf8())
			wardrobe = visuals.parts
			preload("res://tests/forge_reference.gd").descriptions(preload("res://game/item_details.gd").new(),upgrades,
				row.descriptions,goods,JSON.parse_string(world.read_file("symbols.json").get_string_from_utf8()))
			preload("res://tests/forge_reference.gd").engravings(preload("res://game/item_details.gd").new(),
				preload("res://game/signet.gd").new(),upgrades,row.engravings,goods)
			preload("res://tests/forge_reference.gd").captions(preload("res://game/item_details.gd").new(),row.captions,goods,visuals.factions)
			preload("res://tests/forge_reference.gd").appearance(appearance,gear,wardrobe,goods,
				{"id":-1,"stars":null,"glow":0,"parts":row.fallback})
			var mix = preload("res://game/crystals.gd").new()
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
			preload("res://tests/forge_reference.gd").run(preload("res://game/enhance.gd").new(),
				preload("res://game/equip_level_up.gd").new(),row.forge,goods,upgrades)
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
			preload("res://tests/forge_reference.gd").requirements(row,item,preload("res://game/bag_items.gd"),
				preload("res://game/item_details.gd"),preload("res://game/calendar.gd"))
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

func packed_frame(command:int,data:PackedByteArray) -> PackedByteArray:
	var packet := server_frame(command,"")
	packet.append_array(data)
	packet.encode_u32(0,packet.size()-4)
	return packet

func check_bag_frames():
	preload("res://tests/bag_grid.gd").run(root,preload("res://game/shop.gd"),preload("res://game/submission.gd"),preload("res://game/crystals.gd"),preload("res://ui/trade.gd"),preload("res://ui/stalls.gd"))
	var driver = preload("res://infra/network/driver/session.gd").new()
	var codec = preload("res://infra/network/driver/proto.gd")
	var direct = preload("res://infra/network/driver/direct.gd")
	driver.role_id = 7
	var body := {1:7,2:40,3:100,5:3,8:1,9:"22$24$59",11:2}
	var add := packed_frame(130,codec.encode("add_goods_data",body))
	driver.ingest(add+server_frame(104,"ok")+add+add,104)
	assert(driver.early_items.size()==2)
	driver.ingest(add,105)
	driver.bind_goods({1:7,27:null})
	var items:Array = driver.character[27]
	assert(items.size()==1 and items[0][3]==-1 and items[0][6]=="22:24:59")
	assert(driver.take_bag().is_empty())
	driver.active = true
	driver.ingest(add)
	body[2] = 41
	for bad in [{1:6},{2:-1},{7:1}]:
		var invalid:Dictionary = body.duplicate()
		invalid.merge(bad,true)
		driver.ingest(packed_frame(130,codec.encode("add_goods_data",invalid)))
	assert(items.size()==1 and driver.take_bag().is_empty())
	assert(driver.warehouse.rows.size()==1 and driver.warehouse.rows[0][1]==41)
	driver.warehouse.clear()
	for byte in packed_frame(130,codec.encode("add_goods_data",body)):
		driver.ingest(PackedByteArray([byte]))
	assert(items.size()==2 and driver.take_bag()[0].amount==3)
	for change in [[-1,3,41,-1,0,9,3,1],[0,3,99,-1,0,4,2,1]]:
		driver.ingest(packed_frame(131,direct.write("item_delta",change)))
	assert(driver.take_bag().is_empty())
	for change in [[0,3,41,-1,0,5,3,1],[0,1,41,3,0,1,4,0],[0,2,41,-1,0,1,3,0],[0,4,41,-1,0,0,3,1]]:
		driver.ingest(packed_frame(131,direct.write("item_delta",change)))
		var event:Dictionary = driver.take_bag()[0]
		assert(event.amount==(2 if change[1]==3 else 0))
		if change[5]>0:
			assert(items[1][11]==change[6] and items[1][3]==change[3])
		if change[1]==1:
			assert(items[1][10]==1)
	assert(items.size()==1)
	driver.drop()
	assert(driver.early_items.is_empty() and driver.take_bag().is_empty())
	driver.free()
	print("PASS bag notifications around login, repeated ID, role, site, delta and removal")

func compare_magic(path:String):
	var root := path.get_base_dir()
	var symbols = JSON.parse_string(FileAccess.get_file_as_string(root+"/formats.json"))
	var descriptions = JSON.parse_string(FileAccess.get_file_as_string(root+"/descriptions.json"))
	var detail = preload("res://game/effect_text.gd")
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
	var attr = preload("res://game/attributes.gd")
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var a:Dictionary = attr.make(row.a.nAttribType,row.a.nValue,row.a.nType)
		var b:Dictionary = attr.make(row.b.nAttribType,row.b.nValue,row.b.nType)
		assert(attr.text(a)==row.label)
		assert(attr.same(a,b)==row.equal and attr.different(a,b)==row.different)
		var combined := {a.id:attr.copy(a)}
		preload("res://game/spells.gd").merge_values(combined,{b.id:b})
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
	var book = preload("res://game/spells.gd").new(JSON.parse_string(world.read_file("spells.json").get_string_from_utf8()))
	var symbols:Dictionary = JSON.parse_string(world.read_file("symbols.json").get_string_from_utf8())
	var schools:Dictionary = JSON.parse_string(world.read_file("visuals.json").get_string_from_utf8()).factions
	world.close()
	preload("res://tests/skill_descriptions.gd").check(path.get_base_dir().path_join("labels.jsonl"),
		preload("res://game/item_details.gd").new(),book,symbols,preload("res://game/skill_tree.gd").new(),schools)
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

func check_status():
	preload("res://tests/skill_sync.gd").run(root,preload("res://game/field.gd"),preload("res://game/spells.gd"),
		preload("res://infra/network/driver/session.gd"),preload("res://infra/network/driver/proto.gd"),
		preload("res://game/quickbar.gd"))
	var status = preload("res://game/effects.gd").new()
	var codec = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.active = true
	driver.role_id = 7
	driver.character = {1:7}
	var skills := {"9":{"Name":"Sample","FullDesc":"","Icon":"badge","IsArua":false}}
	var icons := {"badge":[0,0,45,45]}
	var event := {1:8,2:9,3:21,4:100,5:65100,6:3,7:1,8:""}
	driver.ingest(packed_frame(45015,codec.encode("g2_c_sprite_buff",event)))
	assert(driver.take_status().is_empty())
	event[1]=7
	var frame := packed_frame(45015,codec.encode("g2_c_sprite_buff",event))
	driver.ingest(frame+frame)
	assert(driver.character[36].size()==1)
	status.start(skills,icons,driver.character[36],200)
	for tick in 5:
		assert(status.visible(200).is_empty())
	assert(status.visible(200)[0].timer=="1:04")
	for update in driver.take_status():
		status.receive(skills,icons,update,200)
	assert(status.visible(1200)[0].timer=="1:03")
	assert(status.visible(65200).is_empty() and status.visuals.is_empty())
	event[5]=-1
	status.receive(skills,icons,event,90000)
	assert(status.visible(120000)[0].timer=="15:20")
	status.reset()
	skills["9"].IsArua = true
	event[5]=8500
	status.receive(skills,icons,event,100)
	assert(status.visible(2200)[0].timer=="")
	event[7]=0
	driver.ingest(packed_frame(45015,codec.encode("g2_c_sprite_buff",event)))
	status.receive(skills,icons,driver.take_status()[0],2400)
	assert(driver.character[36].is_empty() and status.visible(2400).is_empty())
	assert(status.clock(86499)=="1 ngày" and status.clock(3700)=="1 giờ")
	driver.drop()
	driver.free()
	preload("res://tests/buff_panel.gd").check(root,status,preload("res://ui/hud/overlay.gd").new())
	print("PASS skill status initial, add, replace, countdown, aura and remove")

func check_shortcuts():
	var quick = preload("res://game/quickbar.gd")
	var proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	var hand := {"WeaponLimit":11,"ID":1,"Type":1,"FactionID":0,"SubID":0}
	var sword := {"WeaponLimit":12,"ID":2,"Type":1,"FactionID":2,"SubID":3}
	var config := {"1":hand,"2":sword}
	assert(quick.arrange(config,"",-1)[0]==1)
	assert(quick.arrange(config,"-1|9|999|bad|-1|-1|-1|-1|-1|-1",12)==[2,2,999,-1,-1,-1,-1,-1,-1,-1])
	assert(quick.level({3:0,6:1})==0 and quick.level({3:5,6:2})==7)
	assert(quick.level({3:255,6:1})==0)
	assert(quick.usable(hand,{},0,0))
	assert(quick.validate(hand,{},0,0)=="")
	assert(quick.validate(sword,{},2,3).contains("Kiếm"))
	assert(quick.validate(sword,{"Category":12},2,1).contains("Hệ phái"))
	for kind in 3:
		var stats := [25,25,25]
		var cost := {1281:{"values":[25,0,0]}}
		assert(quick.resources({"SkillCostType":kind},cost,stats)=="")
		stats[kind] = 24
		assert(quick.resources({"SkillCostType":kind},cost,stats)!="")
	assert(quick.needs_target({"IsSkillNoTarget":false,"Type":1,"TargetType":"enemy"}))
	assert(not quick.needs_target({"IsSkillNoTarget":false,"Type":4,"TargetType":"enemy"}))
	assert(not quick.usable(sword,{},2,3))
	assert(not quick.usable(sword,{"Category":12},2,1))
	assert(quick.usable(sword,{"Category":12},2,3))
	driver.active = true
	driver.character = {1:7}
	var pair := PackedByteArray()
	proto.append_value(pair,1,"int",8)
	for id in [2,101]:
		proto.append_value(pair,2,"skill_data",{2:id,3:7,4:1000,5:5000})
	driver.ingest(packed_frame(45000,pair))
	var learned:Array = driver.character[28]
	assert(driver.character[49]==8 and learned.size()==2)
	var payload := proto.encode("g2_c_skill_cooldown",{1:2,2:5000,3:8000})
	driver.ingest(packed_frame(45011,payload))
	assert(quick.cooldown(learned,2,8000).left==5)
	driver.ingest(server_frame(45024,"101:bad"))
	assert(learned[0][4]==0 and learned[1][4]==1000)
	assert(quick.cooldown(learned,2,20000).left==0)
	driver.drop()
	driver.free()
	print("PASS shortcuts by weapon, renewal, cooldown and exclusion")

func compare_quick(path:String):
	var quick = preload("res://game/quickbar.gd")
	preload("res://tests/skill_tree.gd").check_basic_weapon(quick,preload("res://game/skill_tree.gd"))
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

func check_casting():
	var hunt = preload("res://game/hunt.gd").new()
	var world := {"monsters":{10:{6:50,7:0,9:50,11:23,12:1,17:0},
		11:{6:60,7:0,9:50,11:42,12:1,17:0},12:{6:40,7:0,9:0,11:42,12:1,17:0}},"camp":0}
	var objective := {"type":"monster","id":42}
	assert(hunt.tick(0,false,objective,world,Vector2.ZERO,false).attack==11)
	assert(hunt.tick(199,false,objective,world,Vector2.ZERO,false).is_empty())
	world.monsters.erase(11)
	assert(hunt.tick(200,false,objective,world,Vector2.ZERO,false).is_empty())
	assert(hunt.tick(250,true,objective,world,Vector2.ZERO,true).stop)
	assert(hunt.tick(1249,true,objective,world,Vector2.ZERO,false).is_empty())
	assert(hunt.tick(1250,true,objective,world,Vector2.ZERO,false).report)
	var cast = preload("res://game/casting.gd").new()
	var monsters := {
		1:{6:10,7:0,9:0,12:1,17:0},2:{6:20,7:0,9:1,12:0,17:0},
		3:{6:30,7:0,9:1,12:1,17:10},4:{6:40,7:0,9:1,12:-1,17:0},
		5:{6:801,7:0,9:1,12:1,17:0},6:{6:800,7:0,9:1,12:1,17:0}}
	assert(cast.closest(monsters,0,Vector2.ZERO)==6)
	monsters.erase(6)
	assert(cast.closest(monsters,0,Vector2.ZERO)==-1)
	var book = preload("res://game/spells.gd").new({"skills":{"2":{"ID":2,"Type":5,"AttackRadius":140,
		"IsSkillNoTarget":false,"TargetType":"enemy","WeaponLimit":12,"FactionID":0,"SubID":0,"RawPropertiesConfig":"test"}},"curves":{}})
	var session := {"monsters":monsters,"camp":0,"faction":0,"route":0,"now":101000,
		"learned":[{2:2,3:1,4:100000,5:5000,6:0}],"vitals":{"values":[10,20,30]}}
	var weapon := {"Category":12}
	assert(cast.prepare(2,book,weapon,session,Vector2.ZERO,2,false).warning.contains("phục hồi"))
	session.now = 105000
	assert(cast.prepare(2,book,weapon,session,Vector2.ZERO,2,false).warning.contains("mục tiêu"))
	var free_cast:Dictionary = cast.prepare(2,book,weapon,session,Vector2.ZERO,3,false,-1,{},true)
	assert(free_cast.target==-1 and free_cast.direction==3 and cast.waiting)
	cast.resolve(0)
	assert(cast.prepare(2,book,weapon,session,Vector2(300,0),2,false).stop==120)
	assert(cast.prepare(2,book,weapon,session,Vector2(751,0),2,true).target==5)
	assert(cast.waiting and cast.resolve(3)=="Nội lực không đủ!" and not cast.waiting)
	var peer := {"id":66,"point":Vector2(160,0)}
	assert(cast.prepare(2,book,weapon,session,Vector2.ZERO,2,false,-1,peer).stop==120)
	assert(cast.prepare(2,book,weapon,session,Vector2(80,0),2,true,-1,peer).target==66)
	var driver = preload("res://infra/network/driver/session.gd").new()
	var codec = preload("res://infra/network/driver/proto.gd")
	driver.active = true
	driver.role_id = 7
	driver.ingest(packed_frame(45009,codec.encode("g2_c_use_skill_result",{1:3})))
	driver.ingest(packed_frame(45010,codec.encode("g2_c_use_skill",{1:7,2:3,3:2,4:100,5:200})))
	var events:Array = driver.take_casts()
	assert(events.size()==2 and events[0].result==3 and events[1].point==Vector2(100,200))
	driver.drop()
	driver.free()
	print("PASS casting range, target, cooldown, refusal and server action")

func check_results():
	var driver = preload("res://infra/network/driver/session.gd").new()
	var proto = preload("res://infra/network/driver/proto.gd")
	var hits = preload("res://game/hits.gd").new()
	driver.role_id = 7
	driver.character = {1:7,16:120}
	driver.active = true
	driver.population.monsters[80] = {6:110,7:210,9:450}
	driver.peers[9] = {16:100}
	var first := proto.encode("skill_result",{1:7,2:80,3:5,4:50,5:377})
	var batch := PackedByteArray()
	for row in [{1:7,2:80,3:1,5:377},{1:80,2:7,3:4,4:55,5:70},{1:9,2:80,3:4,4:100,5:0},{1:80,2:9,3:4,4:11,5:80},{1:80,2:7,3:0,5:0}]:
		proto.append_value(batch,1,"skill_result",row)
	driver.ingest(packed_frame(45014,first)+packed_frame(45022,batch))
	assert(driver.character[16]==70 and driver.peers[9][16]==80)
	assert(driver.population.monsters[80][9]==0 and driver.population.changed)
	var events:Array = driver.take_hits()
	assert(events.size()==3 and events[0].hp==377)
	for event in events:
		hits.queue(event,Vector2(100,100))
	var labels:Array = hits.advance(0,Vector2.ZERO)
	assert(labels.size()==2 and labels[0].text=="50" and labels[0].size==46)
	assert(labels[1].text=="55" and labels[1].size==30 and labels[1].color.r==1)
	assert(hits.advance(99,Vector2.ZERO).size()==2)
	assert(hits.advance(100,Vector2.ZERO)[2].text=="Né")
	assert(hits.advance(1500,Vector2.ZERO).size()==1)
	assert(hits.advance(1600,Vector2.ZERO).is_empty())
	driver.drop()
	driver.free()
	print("PASS single and grouped hits, HP authority, filter, delay and lifetime")

func check_itinerary():
	var route = preload("res://game/world/itinerary.gd").new()
	var graph = preload("res://game/world/travel.gd").new({"items":{"22":[0]},
		"sets":[[[1,3,-1,-1,0,0,1]]],"common":[[1,2,60,80,0,0,100],[2,3,60,80,0,0,10]]})
	var bag = preload("res://game/inventory.gd").new()
	var point := Vector2(60,80)
	assert(route.start(graph,[],1,[3],700).is_empty())
	assert(route.tick(graph,bag,1,Vector2.ZERO,false,0).walk==point)
	assert(route.tick(graph,bag,1,point,false,1).is_empty())
	var first:int = route.request_id(1,2)
	assert(first>0 and route.request_id(1,3)==0)
	route.start(graph,[],1,[3],700)
	route.tick(graph,bag,1,point,false,2)
	route.rejected(1,{"id":first,"goal":2},2)
	assert(route.deadline==8)
	route.rejected(1,{"id":route.request_id(1,2),"goal":2},2)
	assert(route.tick(graph,bag,1,point,false,4).step==point)
	assert(route.tick(graph,bag,1,point,false,10).has("warning") and route.path.is_empty())
	route.start(graph,[],1,[3],700)
	route.entering(11)
	route.entered(12)
	assert(route.tick(graph,bag,2,point,false,12.8).is_empty())
	assert(route.tick(graph,bag,2,point,false,13)=={"goal":3,"item":-1,"use_npc":true})
	assert(route.tick(graph,bag,2,point,false,24).is_empty())
	assert(route.tick(graph,bag,2,point,false,25).has("warning"))
	bag.entries = [{2:22,9:1}]
	route.start(graph,bag.entries,1,[3],700)
	assert(route.tick(graph,bag,1,point,false,26)=={"goal":3,"item":22,"use_npc":false})
	route.entering(27)
	route.entered(28)
	assert(route.tick(graph,bag,3,point,false,29)=={"npc":700})
	assert(route.tick(graph,bag,3,point,false,30).is_empty())
	route.start(graph,bag.entries,1,[3],700)
	bag.entries.clear()
	assert(route.tick(graph,bag,1,point,false,31).has("warning") and route.path==[1,2,3])
	route.entering(32)
	assert(route.tick(graph,bag,1,point,false,44).has("warning"))
	route.start(graph,[],1,[3],0)
	route.target = Vector2(188,299)
	assert(route.tick(graph,bag,3,point,false,45)=={"destination":Vector2(188,299)})
	assert(route.target==Vector2.INF)
	route.start(graph,[],1,[3],0)
	route.target = point
	route.stop()
	assert(route.target==Vector2.INF)
	print("PASS travel timeouts, stale and matching portal responses, item loss and entry")

func check_gathering():
	preload("res://tests/field_objects.gd").run(root,AidTransport,preload("res://tests/social_wire.gd"),preload("res://game/actors/crowd.gd"),preload("res://ui/monster_headers.gd"))
	var driver = preload("res://infra/network/driver/session.gd").new()
	var proto = preload("res://infra/network/driver/proto.gd")
	var gather = preload("res://game/gathering.gd").new()
	driver.map_id = 55
	driver.active = true
	var points:Dictionary = driver.population.points
	for id in [1,2,2,3]:
		driver.ingest(packed_frame(50039,proto.encode("grow_point_object",{1:id,2:100 if id==3 else 99,3:"Leaf",4:100+id,5:100})))
	for frame in [5,10,15,20]:
		driver.population.advance_objects(frame)
	assert(points.size()==3 and driver.population.drain().units.size()==3)
	var hero := Vector2(152,100)
	assert(gather.tick(0,99,hero,points,false,null).is_empty())
	assert(gather.tick(500,99,hero,points,false,null).collect==2)
	driver.ingest(packed_frame(50042,proto.encode("g2_c_progress_bar",{1:1,2:4.0,3:1.0,4:"Test"})))
	assert(gather.update(driver.progress_event,1.0).percent==25)
	assert(gather.tick(2100,99,hero,points,false,null).is_empty())
	assert(gather.update({},2.0).percent==50 and gather.update({},0.1).percent==100)
	assert(gather.update({},0.1).is_empty())
	assert(gather.update({1:1,2:4.0,3:0,4:"Test"},0).percent==0)
	assert(gather.update({1:2},0).is_empty())
	driver.ingest(packed_frame(50040,"2:5".to_utf8_buffer()))
	assert(points.has(2))
	driver.ingest(packed_frame(50040,"2:55".to_utf8_buffer()))
	assert(not points.has(2))
	driver.drop()
	driver.free()
	print("PASS gathering spawn, closest, delay, bar, cancel, expiry and removal")

func check_audio():
	await preload("res://tests/effect_animation.gd").check_loading(root,preload("res://infra/content/updater.gd"),
		preload("res://infra/content/actor_animation.gd"),preload("res://tests/offline_maps.gd"))
	await preload("res://tests/actor_animation.gd").run(root,preload("res://infra/content/actor_animation.gd"),
		preload("res://infra/content/updater.gd"),preload("res://game/field.gd"),
		preload("res://infra/services.gd"))
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var sounds = await preload("res://tests/actor_animation.gd").check_sounds(archive,
		preload("res://infra/content/actor_animation.gd"),preload("res://game/actors/presentation.gd"))
	preload("res://tests/equipment_glow.gd").check_hammer(archive,preload("res://game/actors/presentation.gd"),preload("res://game/actors/equipment_glow.gd"))
	var rules:Dictionary = JSON.parse_string(archive.read_file("tables.json").get_string_from_utf8()).rules
	assert(rules.size()==196 and rules.values().filter(func(row): return row.FreePK).size()==47)
	archive.close()
	assert(sounds.size()==22 and sounds.has("click"))
	preload("res://tests/actor_animation.gd").check_actor_cues(root,preload("res://game/field.gd"),preload("res://infra/services.gd"),sounds)
	var services = preload("res://infra/services.gd").new()
	root.add_child(services)
	services.click.stream = sounds.click
	services.play_click(0)
	assert(not services.click.playing)
	services.play_click(35)
	assert(services.click.playing and is_equal_approx(services.click.volume_linear,0.35))
	var crowd = preload("res://game/actors/crowd.gd").new()
	var row := {"portal":false,"key":"9/2/attack1","actor":[490,9,true],"phase":0.0}
	crowd.clips[row.key] = {"frames":[1,2],"sound":sounds.sm001}
	services.units.sync(crowd.sounds([row],0),35)
	var source = services.units.live[row.actor].source
	assert(source.playing and is_equal_approx(source.volume_linear,0.35))
	source.stop()
	services.units.sync(crowd.sounds([row],0),35)
	assert(not source.playing)
	row.phase = 0.7
	services.units.sync(crowd.sounds([row],0),35)
	row.phase = 0.0
	services.units.sync(crowd.sounds([row],0),35)
	assert(source.playing)
	services.units.sync({},35)
	assert(not services.units.live and not source.playing)
	services.play_click(150)
	assert(is_equal_approx(services.click.volume_linear,1.0))
	services.free()
	var player = preload("res://infra/content/voice.gd").new()
	root.add_child(player)
	player.bind(sounds)
	player.advance("FreeWalk",0,"sm001")
	assert(player.playing and player.stream==sounds.sm001)
	player.bind(sounds)
	assert(not player.playing and player.stream==null and not player.pose)
	player.advance("FreeWalk",0,"sm001")
	assert(player.playing)
	player.stop()
	player.advance("FreeWalk",0,"sm001")
	assert(not player.playing)
	player.advance("FreeWalk",1,"sm001")
	assert(player.playing)
	player.advance("RidePuncture",0,"sb004")
	assert(not player.playing and player.stream==null)
	player.free()
	await create_timer(0.15).timeout
	print("PASS character audio 21, loop boundary and missing cue")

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

class LoginDirectory:
	extends "res://infra/network/driver/session.gd"
	var payload := PackedByteArray()

	func configure() -> bool:
		settings = {"login_marker":"","verify_marker":"","forwards":{}}
		return true

	func post(path:String,_kind:String,_body:PackedByteArray) -> Dictionary:
		if path=="LoginSDK.aspx":
			return {3:PackedByteArray([1])}
		assert(path=="VerifyAccount.aspx")
		return {1:"2".to_utf8_buffer(),2:"fixture".to_utf8_buffer(),3:10,4:"0".to_utf8_buffer(),5:PackedByteArray([2])}

	func fetch_sdk(path:String,_kind:String,body:PackedByteArray) -> PackedByteArray:
		assert(path=="GetServerList.aspx" and body.get_string_from_utf8()=="strUID=-1")
		return payload

class SignInTransport:
	extends LoginDirectory
	var checks := {}
	var response := {3:"mock".to_utf8_buffer()}
	var unavailable := ""
	var fetch_count := 0
	var requests := []
	var frame := ""
	var game_status := "3"
	var game_user := ""
	var game_flag := ""

	func configure() -> bool:
		settings = {"login_marker":"","verify_marker":"","forwards":{},"game_port":1111}
		return true

	func post(path:String,_kind:String,_body:PackedByteArray) -> Dictionary:
		sdk_unavailable = path==unavailable
		if sdk_unavailable:
			return {}
		return response if path=="LoginSDK.aspx" else checks

	func fetch_sdk(path:String,kind:String,body:PackedByteArray) -> PackedByteArray:
		fetch_count += 1
		return super.fetch_sdk(path,kind,body)

	func connect_local(_port:int) -> bool:
		return true

	func request(command:int,body:String) -> PackedByteArray:
		requests.append(command)
		match command:
			20:
				assert(body.get_slice(":",4)=="0")
				return frame.to_utf8_buffer()
			100:
				game_user = body.get_slice(":",1)
				game_flag = body.get_slice(":",5)
				return game_status.to_utf8_buffer()
			101:
				return "1:9$0$0$Guest$5$0$".to_utf8_buffer()
			104:
				return Proto.encode("role_data",{1:9,2:"Guest",12:6,13:11,14:14})
			105:
				return "9:0".to_utf8_buffer()
		return PackedByteArray()

func check_directory():
	await preload("res://tests/sign_in.gd").run(root,preload("res://infra/network/session.gd"),
		SignInTransport,preload("res://app/client_dialog.gd"))
	preload("res://tests/server_list.gd").run(root,preload("res://infra/network/session.gd"),
		LoginDirectory,preload("res://ui/account/login/servers.gd"),preload("res://app/client_dialog.gd"))
	var servers = preload("res://infra/network/driver/directory.gd").new()
	var codec = preload("res://infra/network/driver/proto.gd")
	var rows := []
	for i in 21:
		rows.append({2:i+1,5:"Host %d"%i,7:i%4+1})
	var test := codec.encode("buff_server_list_data_ex",{1:rows,2:[rows[3]],3:{2:6,5:"stale"}})
	assert(servers.load_list(test))
	assert(servers.last==6 and servers.by_id[6][5]=="Host 5")
	assert(servers.groups.size()==4 and servers.groups[1].title=="Cụm 21 - 21")
	assert(servers.groups[2].rows.size()==10 and servers.groups[3].rows[0].id==1)
	assert(servers.groups[0].rows[0].status=="Tốt")
	assert(servers.select(1,{"1":1001}).error.contains("bảo trì"))
	assert(servers.select(6,{}).has("error"))
	assert(servers.select(6,{"6":65536}).has("error"))
	assert(servers.select(6,{"6":1200})=={"port":1200,"host":""})
	assert(servers.load_list(codec.encode("buff_server_list_data_ex",{1:rows.slice(0,10),2:[rows[1]],3:{2:11}})))
	assert(servers.last==-1 and servers.groups.size()==2 and servers.groups[1].title=="Cụm 1 - 10")
	assert(not servers.load_list(PackedByteArray()) and servers.by_id.is_empty())
	print("PASS server groups, recent, maintenance, empty and QA mapping")

func check_server_view():
	preload("res://tests/server_history.gd").check(preload("res://infra/network/driver/server_history.gd"),preload("res://infra/network/driver/proto.gd"))
	var servers = preload("res://ui/account/login/servers.gd").new()
	root.add_child(servers)
	var host := {"id":3,"name":"Sample","status":"Tốt","message":"Test"}
	servers.open({"recent":3,"servers":[{"title":"Test","rows":[host]},{"title":"Group","rows":[host]}]})
	assert(not servers.group.visible)
	servers.list.get_child(3).pressed.emit()
	assert(servers.group.visible and servers.list.get_child_count()==1)
	servers.list.get_child(0).pressed.emit()
	assert(servers.drain()==[{"op":"server","id":3}])
	servers.back.pressed.emit()
	assert(servers.drain()==[{"op":"back_login"}])
	servers.free()
	print("PASS server recent, select, group and back")

func check_meter():
	var meter = preload("res://infra/content/download_meter.gd").new()
	var file := {"url":"one","size":10000}
	meter.plan([file,{"url":"two","size":2000}])
	meter.begin(file,0)
	assert(meter.measure(800,900).speed==0)
	var info:Dictionary = meter.measure(1200,6000)
	assert(info.speed==5000 and info.percent==60 and info.done==6000 and info.total==12000)
	meter.finish()
	meter.begin(meter.pending[1],1600)
	info = meter.measure(2000,1000)
	assert(info.speed==0 and info.complete==1 and info.done==11000 and info.percent==50)
	meter.finish()
	assert(meter.snapshot(2600).done==12000)
	meter.plan([])
	assert(meter.snapshot(0).total==0)
	const Screen = preload("res://ui/startup.gd")
	assert(Screen.amount(1024)=="1024B" and Screen.amount(1048576)=="1024KB")
	assert(Screen.amount(1536)=="1.5KB" and Screen.amount(1152)=="1.12KB")
	print("PASS download bytes, speed, files, rounding and reset")

func compare_formatting(path:String):
	const Guild = preload("res://ui/guild_table.gd")
	const Icons = preload("res://ui/money_box.gd").SPRITES
	const Details = preload("res://game/item_details.gd")
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		if row.has("settings"):
			preload("res://tests/play_constants.gd").check(root,row.settings,row.fee,
				preload("res://ui/guild.gd"),preload("res://ui/disconnected.gd"),
				preload("res://game/warehouse.gd"),preload("res://game/radar.gd"),
				preload("res://game/actors/character_travel.gd"),preload("res://game/actors/character_action.gd"),
				preload("res://game/actors/monster_player.gd"))
		elif row.has("rank"):
			var rank := int(row.rank)
			assert(Guild.rank_name(rank)==row.guild)
			assert(preload("res://ui/family_rows.gd").rank_name(rank)==row.family)
			assert((Icons[rank] if rank>=0 and rank<Icons.size() else "")==row.icon)
			assert(Details.currency(rank)==row.currency and Details.sex_name(rank)==row.sex)
		elif row.has("bytes"):
			assert(preload("res://ui/startup.gd").amount(int(row.bytes))==row.size_label)
		elif row.has("value"):
			var amount := int(row.value)
			const Display = preload("res://game/tasks.gd")
			assert(Display.money(amount)==row.money and Display.number(amount)==row.grouped)
			assert(Guild.prestige(amount)==row.grouped)
			assert(preload("res://ui/guild.gd").amount(amount)==row.money)
			assert(preload("res://ui/family.gd").money(amount)==row.money)
			assert(preload("res://ui/recharge.gd").money(amount)==row.money)
		else:
			var seconds := int(row.second)
			assert(preload("res://ui/countdown.gd").display(seconds)==row.compact)
			assert(preload("res://ui/welfare_slots.gd").duration(seconds)==row.online)
			if seconds>=0:
				assert(preload("res://game/effects.gd").clock(seconds)==row.compact)
				assert(preload("res://ui/account/login/challenge_time.gd").display(seconds+1)==row.compact)
		count += 1
	print("PASS UI formatting ",count)
	quit()

func compare_versions(path:String):
	check_manifest_delta()
	const Release = preload("res://infra/content/release_xml.gd")
	var baseline := Release.parse(FileAccess.get_file_as_bytes(path.get_base_dir().path_join("built-in.xml")),true)
	assert(not baseline.is_empty() and Release.decide(baseline,baseline)==Release.Decision.PLAY)
	var input := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		var local := Release.parse(row.local.to_utf8_buffer(),true)
		var remote := Release.parse(row.remote.to_utf8_buffer(),true)
		assert(Release.decide(local,remote)==row.action)
		preload("res://tests/update_choice.gd").run(Catalog,Release.Decision,local,remote,row.action)
		assert(Release.installed(local,remote)==(local if int(local.Application.VerCode)>int(remote.Application.VerCode) else remote))
		assert(Release.parse(Release.encode(local).to_utf8_buffer(),true)==local)
		assert(local.URL=="test&sample" and local.UpdateInfo.has("ChangePasswordSDK")==(count%2==0))
		var manifest := Release.parse(row.manifest.to_utf8_buffer(),false)
		assert(Release.parse(Release.encode(manifest).to_utf8_buffer(),false)==manifest)
		assert(Release.description(local)==row.text)
		const Index = preload("res://infra/content/bundle_index.gd")
		var previous := Release.parse(row.previous.to_utf8_buffer(),false)
		var groups = Index.parse(row.manifest.to_utf8_buffer(),manifest,"Android","2")
		assert(groups!=null and groups.has("base.zip"))
		var plan := Index.plan(groups,row.home,previous)
		assert(plan.archives["base.zip"]==row.archive)
		assert(plan.files.map(func(member): return member.Name)==row.picked)
		var diff := Release.delta(previous,manifest,plan)
		assert(diff.File.size()==manifest.File.size()+row.picked.size())
		assert(diff.Zip.size()==manifest.Zip.size()-(1 if row.archive==null else 0))
		assert(Release.delta(manifest,manifest)=={"File":[],"Zip":[]})
		if count==0:
			assert(Index.parse(row.manifest.to_utf8_buffer(),manifest,"Android","3")==null)
			for path_case in ["../test.unity3d","Data/../test.unity3d","Data/bad /test.unity3d","Data/file.exe"]:
				assert(Index.parse(row.manifest.replace("Data/test.unity3d",path_case).to_utf8_buffer(),manifest,"Android","2")==null)
			var data := {"Zip":[{"IsMap":true,"Flag":1},{"IsMap":true,"Flag":2},{"IsMap":false,"Flag":1}]}
			var maps := {"1":{"ImageFolder":"Data/Resources/Map/sample/Image"}}
			assert(Release.missing_maps(data,maps,row.home)==[data.Zip[0]])
			assert(DirAccess.make_dir_recursive_absolute(row.home.path_join("Data/Resources/Map/sample"))==OK)
			assert(Release.missing_maps(data,maps,row.home).is_empty())
			var tmp:String = row.home.path_join("stage")
			var target:String = row.home.path_join("test/target")
			var stream := FileAccess.open(tmp,FileAccess.WRITE)
			stream.store_buffer(PackedByteArray([1,2]))
			stream.close()
			assert(not Index.install(tmp,target,row.archive,1) and FileAccess.file_exists(tmp))
			assert(Index.install(tmp,target,row.archive,2) and Index.matches(target,row.archive,2))
		var first := Release.initial(manifest)
		assert(first.bytes==row.size and first.items.size()==row.count)
		if not manifest.File.is_empty():
			first.items[0].ID = -1
			assert(manifest.File[0].ID==0)
		count += 1
	assert(Release.parse("<UpdateList><Zip /></UpdateList>".to_utf8_buffer(),false).is_empty())
	assert(Release.parse("<Config />".to_utf8_buffer(),true).is_empty())
	print("PASS release XML ",count)
	quit()

func compare_algorithms(path:String):
	const Deque = preload("res://game/math/deque.gd")
	const Formula = preload("res://game/math/formula.gd")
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

func check_retirement():
	const Lifetime = preload("res://infra/content/lifetime.gd")
	var gate := Lifetime.new()
	gate.begin()
	gate.begin()
	gate.request(Lifetime.Mode.DESTROY)
	assert(gate.retired and gate.take()==Lifetime.Mode.NONE)
	gate.request(Lifetime.Mode.KEEP)
	gate.finish()
	assert(gate.take()==Lifetime.Mode.NONE)
	gate.finish()
	assert(gate.take()==Lifetime.Mode.DESTROY)
	gate.request(Lifetime.Mode.DESTROY)
	assert(gate.take()==Lifetime.Mode.NONE)
	gate = Lifetime.new()
	gate.begin()
	gate.request(Lifetime.Mode.KEEP)
	assert(not gate.retired and gate.take()==Lifetime.Mode.NONE)
	gate.finish()
	assert(gate.take()==Lifetime.Mode.KEEP)
	gate.request(Lifetime.Mode.DESTROY)
	assert(gate.retired and gate.take()==Lifetime.Mode.NONE)
	print("PASS request purge, final release and cache retention")

func compare_lifetime(path:String):
	check_retirement()
	const Lifetime = preload("res://infra/content/lifetime.gd")
	var input := FileAccess.open(path,FileAccess.READ)
	var count := 0
	var gate := Lifetime.new()
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		if count%12==0:
			gate = Lifetime.new()
		match int(row.action):
			0: gate.begin()
			1: gate.finish()
			2,3,4: gate.request(int(row.action)-2)
			_: assert(gate.take()==row.taken)
		assert(gate.retired==row.Retired and (gate.pending!=0)==row.HasPendingRequests)
		count += 1
	print("PASS bundle requests ",count)
	quit()

func compare_numbers(path:String):
	const Reply = preload("res://infra/network/driver/result_codes.gd")
	var expected:Array = JSON.parse_string(FileAccess.get_file_as_string(path.get_base_dir().path_join("error_codes.json")))
	var results := Reply.World.values()+Reply.Ticket.values()+Reply.Login.values()+[Reply.MATCH_ENDED]
	assert(results.size()==78 and PackedInt32Array(results)==PackedInt32Array(expected))
	print("PASS command result codes ",results.size())
	const Driver = preload("res://infra/network/driver/session.gd")
	var codes:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path.get_base_dir().path_join("codes.json")))
	assert(Driver.PROTOCOL==codes.TCPCmdProtocolVer.VerSign)
	const Values = preload("res://game/math/values.gd")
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

func check_local_map():
	var panel = preload("res://ui/local_map.gd").new()
	root.add_child(panel)
	panel.layout(Vector2(1280,720))
	var token:int = panel.present({"id":55,"name":"Field","points":{},"world":Vector2(8300,6800),"hero":Vector2(2881,2288)})
	panel.receive(token,ImageTexture.create_from_image(Image.create(1800,1475,false,Image.FORMAT_RGBA8)))
	var point:Vector2 = panel.unproject(Vector2(615,659)/1.5)
	assert(point.distance_to(Vector2(3000,2290))<10)
	assert(panel.project(point).distance_to(Vector2(615,659)/1.5)<0.01)
	var net = preload("res://infra/network/driver/session.gd").new()
	const Codec = preload("res://infra/network/driver/proto.gd")
	var wire := PackedByteArray()
	for k in 3:
		var entry := Codec.encode("local_map_monster_data",{1:"Sample",2:800,3:1200,4:k==1,5:k>0})
		wire.append(10)
		wire.append_array(Codec.varint(entry.size()))
		wire.append_array(entry)
	net.receive_specials(wire)
	panel.replace_specials(net.specials)
	panel.sync_quests([{1:42,2:1}],{})
	assert(panel.animation.sprite(1)=="1001-1")
	assert(panel.special.map(func(item): return item.tag)==["SpecialMonster","SpecialBoss","DragonPillard"])
	panel._process(0)
	panel._process(1.99)
	assert(panel.animation.sprite(1)=="1001-2")
	panel.sync_quests([{1:42,2:2}],{})
	assert(panel.animation.sprite(2)=="1022-1")
	assert(panel.events.size()==1)
	panel._process(0.02)
	assert(panel.events.size()==2)
	panel.events.clear()
	net.receive_specials(PackedByteArray())
	panel.replace_specials(net.specials)
	assert(panel.special.is_empty())
	net.free()
	panel.submit()
	assert(panel.events.is_empty() and not panel.info.text.is_empty())
	panel.x_input.text = "150"
	panel.y_input.text = "114"
	panel.submit()
	assert(panel.events[0].position==Vector2(3000,2280))
	panel.quick.display({"npc":[[1,"A",100,200],[2,"A",120,220]],"monster":[],"portal":[[3,"B",10,20]]})
	assert(panel.quick.section.keys()==["npc","portal"])
	var group:VBoxContainer = panel.quick.section.npc
	assert(not group.visible)
	panel.quick.expand(true,"npc")
	group.get_child(1).button_pressed = true
	panel.handle_places()
	assert(panel.events.back().position==Vector2(120,220))
	panel.quick.expand(false,"npc")
	assert(not group.get_child(1).button_pressed)
	panel.dismiss()
	assert(panel.quick.section.is_empty())
	panel.receive(token,null)
	assert(not panel.visible and panel.events.is_empty())
	panel.free()
	print("PASS local preview input, projection, grid and dismissal")

func check_interruption():
	var screen = preload("res://ui/disconnected.gd").new()
	root.add_child(screen)
	screen.display("disconnected")
	assert(screen.timer.text.ends_with("1:00"))
	screen._process(1.0)
	assert(screen.timer.text.ends_with("0:59"))
	screen._process(59.5)
	assert(screen.timer.text.ends_with("0:00") and screen.events.is_empty())
	screen._process(0.51)
	assert(screen.events==[{"op":"exit_game"}])
	screen.display("disconnected")
	screen.choose("reconnect")
	screen._process(62)
	assert(screen.events==[{"op":"reconnect"}])
	screen.display("reconnecting")
	assert(not screen.again.visible and screen.events.is_empty())
	screen.display("playing")
	assert(not screen.visible)
	screen.free()
	var net = preload("res://infra/network/driver/session.gd").new()
	net.resume_state = {"user":"sample","ticket":"fixture"}
	net.server_id = 7
	net.role_id = 9
	net.pulse.sign_in("11")
	net.interrupted()
	assert(net.resume_state.server==7 and net.resume_state.role==9 and net.resume_state.token==11)
	net.drop()
	assert(net.resume_state.is_empty())
	net.free()
	print("PASS socket loss, restart, countdown, reconnect and quit")

func compare_archive(path:String):
	const Archive = preload("res://infra/content/archive.gd")
	var input := FileAccess.open(path,FileAccess.READ)
	var count := 0
	var folder := ""
	for name in ["../bad","/bad","C:/bad","dir/../bad","dir//file","dir./file"]:
		assert(Archive.clean(name)=="")
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		if folder!=row.path+".stage":
			folder = row.path+".stage"
			var job := Archive.new()
			assert(not job.start_verified(row.path,folder,"0".repeat(64)))
			assert(not DirAccess.dir_exists_absolute(folder))
			assert(job.start_verified(row.path,folder,FileAccess.get_sha256(row.path)))
			var ticks := 0
			while job.step():
				ticks += 1
			assert(ticks==2 and not job.failed)
			var extra := FileAccess.open(folder.path_join("ignored.txt"),FileAccess.WRITE)
			extra.close()
			var rebuilt := folder+".zip"
			var info := Archive.compress(folder,rebuilt)
			assert(info.size>0 and info.md5==FileAccess.get_md5(rebuilt))
			assert(Archive.new().extract(rebuilt,folder+"-copy"))
			assert(not FileAccess.file_exists((folder+"-copy").path_join("ignored.txt")))
		for current in [folder,folder+"-copy"]:
			assert(FileAccess.get_sha256(current.path_join(row.name))==row.digest,str(count))
		count += 1
	print("PASS zip files ",count)
	quit()

func check_world_map():
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var tables:Dictionary = JSON.parse_string(archive.read_file("tables.json").get_string_from_utf8())
	archive.close()
	var ui = preload("res://ui/world_map.gd").new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	ui.display({"colonies":tables.colonies,"cross":tables.cross,"atlas":tables.atlas,"maps":tables.maps,"current":55},{})
	var pages := {}
	var places:int = tables.atlas.WorldMap.Places.size()
	for region in tables.atlas.WorldMap.Areas:
		ui.open_area(-1)
		ui.select_at(ui.project(Vector2(region.PosX,region.PosY)))
		assert(ui.selected==region.ID)
		if pages.has(region.ID):
			continue
		pages[region.ID] = true
		places += ui.page.Places.size()
		for item in ui.spots:
			if item.has("id"):
				ui.select_at(ui.project(item.point))
				assert(ui.events.back().destination==item.id)
				ui.events.clear()
	ui.open_cross()
	assert(ui.spots.size()==4)
	for item in ui.spots:
		ui.select_at(ui.project(item.point))
		assert(ui.events.back().destination==item.id and ui.events.back().npc==item.npc)
	ui.query()
	var net = preload("res://infra/network/driver/session.gd").new()
	const Codec = preload("res://infra/network/driver/proto.gd")
	var wire := PackedByteArray()
	for code in [90,91]:
		var packet:PackedByteArray = Codec.encode("guild_war_mini_map",{1:12,2:"Sample",3:code,4:"#22ccaa",5:1,6:8})
		wire.append(10)
		wire.append_array(Codec.varint(packet.size()))
		wire.append_array(packet)
	net.receive_owners(wire)
	ui.populate(net.owners)
	assert(ui.spots.size()==35 and ui.territory.guilds.size()==1)
	ui.select_at(Vector2(671,536)/1.5)
	assert("Sample" in ui.detail.text and "2 lãnh thổ" in ui.detail.text and "8%" in ui.detail.text)
	ui.populate([])
	assert(ui.territory.guilds.is_empty() and not "Sample" in ui.territory.detail(90))
	net.free()
	ui.dismiss()
	ui.free()
	assert(pages.size()==5 and places==131 and tables.atlas.WorldMap.Areas.size()==6)
	print("PASS atlas areas, markers and travel destinations")

func compare_pcm(path:String):
	const Pcm = preload("res://infra/content/pcm.gd")
	var input := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		var raw := Marshalls.base64_to_raw(row.raw)
		var meta := Pcm.inspect(raw)
		var stream := Pcm.stream(raw)
		if row.values==null:
			assert(meta.is_empty() and stream==null)
		else:
			assert(meta.rate==row.hz and meta.channels==row.ch)
			var values := Pcm.samples(raw,meta)
			assert(values==PackedFloat32Array(row.values))
			assert(stream.mix_rate==row.hz and stream.stereo==(row.ch==2))
			assert(stream.data.size()==2*values.size())
			for i in values.size():
				assert(abs(stream.data.decode_s16(i*2)/32768.0-values[i])<=1.0/32768)
		count += 1
	print("PASS PCM samples ",count)
	quit()

func check_challenge():
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.receive_challenge(PackedByteArray([18,1,65]))
	assert(driver.challenge==null)
	var image := Image.create(12,12,false,Image.FORMAT_RGB8)
	image.fill(Color.GOLD)
	var raw := image.save_png_to_buffer()
	assert(raw.size()<128)
	driver.receive_challenge(PackedByteArray([10,raw.size()])+raw+PackedByteArray([18,1,65,18,1,66,24,12,32,12]))
	assert(driver.challenge[2]==["A","B"])
	var popup = preload("res://ui/challenge.gd").new()
	root.add_child(popup)
	popup.layout(Vector2(1280,720))
	popup.present(driver.challenge)
	assert(popup.visible and popup.selected==-1 and popup.time_left.text=="0:29" and popup.submit.disabled)
	popup._process(0)
	assert(popup.selected==0 and not popup.submit.disabled)
	popup.choose(1)
	popup.present(driver.challenge)
	assert(popup.selected==-1 and popup.submit.disabled)
	popup._process(0)
	assert(popup.selected==0 and popup.choices.get_child_count()==2)
	popup._process(29)
	assert(popup.visible and popup.time_left.text=="0:00")
	popup._process(1)
	assert(not popup.visible and popup.events.is_empty())
	popup.present(driver.challenge)
	popup.choose(1)
	popup.confirm()
	popup.confirm()
	assert(popup.events==[{"op":"challenge","answer":"B"}] and not popup.visible)
	driver.drop()
	assert(driver.challenge==null)
	driver.free()
	popup.free()
	print("PASS challenge replacement, timeout, manual choice and single submission")

func check_manifest_delta():
	const Release = preload("res://infra/content/release_xml.gd")
	var empty := {"File":[],"Zip":[]}
	var file := {"ID":4,"Name":"a","MD5":"abc","FileSize":1}
	var pack := {"ID":4,"Name":"b.zip","MD5":"def","IsFistDownload":false,"FileSize":8}
	var local := {"File":[file],"Zip":[pack]}
	var next_file := file.duplicate()
	next_file.MD5 = "ABC"
	var next_pack := pack.duplicate()
	next_pack.MD5 = "xxx"
	var remote := {"File":[next_file],"Zip":[next_pack]}
	assert(Release.delta({},local)==local)
	assert(Release.delta(local,local)==empty)
	assert(Release.delta(local,remote)==remote)
	assert(Release.delta(local,empty)==empty)
	var incoming := local.duplicate(true)
	incoming.File[0].ID = 5
	incoming.Zip[0].ID = 7
	assert(Release.delta(local,incoming)==incoming)
	incoming = local.duplicate(true)
	incoming.File[0].Name = "c"
	incoming.File[0].FileSize = 8
	incoming.Zip[0].IsFistDownload = true
	assert(Release.delta(local,incoming)==empty)
	var duplicates := {"File":[file,next_file],"Zip":[pack,next_pack]}
	assert(Release.delta(duplicates,remote)==remote)
	assert(Release.delta(duplicates,local)==empty)
	assert(Release.delta(remote,duplicates)==local)
	var repeated := {"File":[file,file],"Zip":[pack,pack]}
	assert(Release.delta(remote,repeated)==repeated)
	assert(Release.delta({"File":[file]},local)=={"File":[],"Zip":[pack]})
	assert(Release.parse("<html />".to_utf8_buffer(),false).is_empty())
	var bundle := {"ID":2,"Name":"Data/First.zip","MD5":"abc","IsMap":true,
		"Flag":55,"IsFistDownload":true,"FileSize":2147483647}
	var all := {"File":[{"ID":1,"Name":"file","MD5":"a","FileSize":10,"IsEncryption":true}],"Zip":[bundle]}
	var diff := Release.delta({},all,{"archives":{"Data/First.zip":"1".repeat(64)}})
	assert(diff.Zip[0].NativeSha256=="1".repeat(64) and not bundle.has("NativeSha256"))
	var encoded := Release.encode(diff)
	assert("NativeSha256" not in encoded and Release.parse(encoded.to_utf8_buffer(),false)==all)
	var first := Release.initial(diff)
	assert(first.items.size()==2 and first.bytes==2147483657)
	first.items[0].Name = "other"
	assert(diff.File[0].Name=="file")
	var definitions := {"55":{"ImageFolder":"Data/Resources/Map/MixedCase/Image"}}
	assert(Release.missing_maps(all,definitions,"",["mixedcase"]).is_empty())
	assert(Release.missing_maps(all,definitions,"",["MixedCase"])==[bundle])
	assert(Release.missing_maps(all,definitions,"",[])==[bundle])
	assert(Release.missing_maps(all,{},"",[]).is_empty())
	print("PASS manifest delta, independent IDs, deferred zip, path, size, case and duplicates")

func check_access():
	var access = preload("res://app/access.gd").new()
	var dialog = preload("res://ui/account/login/access.gd").new()
	root.add_child(dialog)
	dialog.layout(Vector2(1280,720))
	dialog.open("register")
	dialog.confirm()
	assert(dialog.events.pop_front().action=="register")
	var fields := {"user":"sample01","password":"example","repeat_password":"example","phone":"0123456789","email":"sample@example.org"}
	assert(access.step("recover",{"user":"sample","email":"a@b.co"}).has("error"))
	assert(not access.valid_secret("ABCDEFGH") and access.valid_secret("ABCDEFG!"))
	assert(not access.phone("123") and not access.email("sample@domain"))
	for action in ["register","recover"]:
		var challenge:Dictionary = access.step(action,fields)
		for i in 12:
			assert(challenge.marked.size()==3 and challenge.text.length()==6 and challenge.seconds==30)
			dialog.render(challenge)
			assert(dialog.glyphs.slots.get_child_count()==6)
			assert(access.step("local",{"answer":" "}).has("error"))
			dialog._process(30)
			assert(dialog.events.pop_front().action=="refresh")
			challenge = access.step("refresh",{})
		# Answer the last shown challenge: its marked letters in position order.
		var response := ""
		for i in 6:
			if i in challenge.marked:
				response += challenge.text[i]
		assert(response.length()==3)
		assert(access.step("local",{"answer":response}).submit==action)
		assert(access.step("local",{"answer":response}).is_empty())
		if action=="register":
			assert(access.complete({"code":0}).page=="done")
		else:
			dialog.render(access.complete({"code":200,"captcha":"sample".md5_text(),"expiry":60}))
			assert(dialog.seconds==60 and dialog.mode=="email")
			assert(access.step("email",{"answer":""}).has("error"))
			assert(access.step("email",{"answer":"wrong"}).has("error"))
			assert(access.step("email",{"answer":"sample"}).submit=="email")
			assert(access.complete({"code":200}).page=="replace")
			assert(access.step("replace",fields).has("error"))
			fields.password = "Example!"
			fields.repeat_password = fields.password
			assert(access.step("replace",fields).submit=="replace")
			assert(access.complete({"code":200}).page=="done")
	dialog.cancel()
	assert(dialog.entries.password.text.is_empty() and access.pending.is_empty())
	dialog.free()
	print("PASS account creation, local refresh, recovery codes and password rules")

func check_revival():
	const Model = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.role_id = 9
	driver.character = {1:9}
	driver.peers[10] = {1:10}
	var popup = preload("res://ui/revival.gd").new()
	root.add_child(popup)
	popup.layout(Vector2(1280,720))
	var maps := {"6":{"Name":"Test"}}
	var point := Vector2(3039.75,4620)
	assert(not popup.sync_health(true,maps,6,point))
	assert(not popup.sync_health(false,maps,7,point))
	assert(not popup.visible)
	assert(popup.sync_health(false,maps,6,point))
	assert(popup.visible and popup.buttons[1].disabled)
	assert(popup.notice.get_parsed_text().contains("Test, vị trí (151, 231)") and popup.notice.get_parsed_text().ends_with("Chưa rõ."))
	assert("[color=green]Test[/color]" in popup.notice.text and "[color=#42efff](151, 231)[/color]" in popup.notice.text)
	assert("[color=yellow]Chưa rõ[/color]" in popup.notice.text)
	popup._process(12)
	assert(not popup.sync_health(false,maps,6,Vector2.ZERO))
	assert(popup.elapsed==12 and popup.notice.text.contains("(151, 231)"))
	popup.update_prompt({"message":"<color=red>[b]confirmed[/b]</color>","allowed":true})
	assert(not popup.sync_health(false,maps,6,point))
	assert(popup.elapsed==12 and popup.notice.get_parsed_text()=="[b]confirmed[/b]" and not popup.buttons[1].disabled)
	popup.choose(1)
	assert(not popup.sync_health(true,maps,6,point))
	assert(not popup.visible and popup.events.is_empty())
	driver.show_revival(Model.encode("g2_c_show_revive_frame",{1:"sample",2:false}))
	popup.update_prompt(driver.revival)
	assert(popup.visible and popup.buttons[1].disabled)
	assert(popup.clock.text.ends_with(" 5:00"))
	popup.choose(2)
	assert(popup.events.is_empty())
	popup._process(100)
	driver.show_revival(Model.encode("g2_c_show_revive_frame",{1:"second",2:true}))
	popup.update_prompt(driver.revival)
	assert(popup.elapsed==100 and not popup.buttons[1].disabled)
	assert(popup.clock.text.ends_with(" 3:20"))
	for method in [1,2,3]:
		popup.choose(method)
		assert(popup.events.pop_front().method==method)
		assert(Model.encode("c2_g_client_revive",{1:method})==PackedByteArray([8,method]))
	popup._process(200)
	assert(popup.clock.text.ends_with(" 0:00"))
	assert(popup.events.is_empty())
	popup._process(1)
	popup._process(10)
	assert(popup.events.size()==1 and popup.events[0].method==1)
	driver.revived(Model.encode("monster_realive_data",{1:10,2:127,3:161,4:7,6:50}))
	assert(driver.peers[10][16]==50 and not driver.revival.has("close"))
	driver.revived(Model.encode("monster_realive_data",{1:9,2:144,3:165,4:6,6:40,7:25,8:8}))
	popup.update_prompt(driver.revival)
	assert(not popup.visible and driver.steering.back().stop==Vector2(144,165))
	assert(driver.character[16]==40 and driver.character[18]==25 and driver.character[20]==8)
	popup.free()
	driver.free()
	print("PASS revival choices, timeout, player identity and resource restoration")

func check_messages():
	preload("res://tests/social_wire.gd").notifications(root,AidTransport,preload("res://ui/message_box.gd"),preload("res://ui/event_board.gd"))
	const Model = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	var box = preload("res://ui/message_box.gd").new()
	root.add_child(box)
	box.layout(Vector2(1280,720))
	for args in [[0,["0"]],[0,["1"]],[1,["1","5","2"]],[2,["first"]]]:
		driver.receive_message(Model.encode("g2_c_show_message_box",{1:37,2:args[0],3:"title",4:"body",5:args[1]}))
	box.present(driver.prompts.pop_front())
	assert(not box.cancel.visible and box.visible)
	box.reply(false)
	assert(box.events.is_empty())
	box.reply(true)
	assert(box.events.pop_front().value=="-1")
	box.present(driver.prompts.pop_front())
	box.reply(false)
	assert(not box.events.pop_front().accepted)
	box.present(driver.prompts.pop_front())
	box.adjust(1)
	assert(box.edit.text=="3")
	box.edit.text = "invalid"
	box.reply(true)
	assert(box.visible)
	box.edit.text = "9"
	box.reply(true)
	assert(box.events.pop_front().value=="5")
	box.present(driver.prompts.pop_front())
	assert(box.edit.text=="first")
	box.edit.text = ""
	box.reply(true)
	assert(box.visible and box.events.is_empty())
	box.edit.text = "second"
	box.reply(true)
	assert(box.events.pop_front().value=="second")
	driver.active = true
	driver.ingest(server_frame(50140,""))
	var prompt:Dictionary = driver.prompts.pop_front()
	box.present(prompt)
	assert(box.edit.max_length==6 and box.edit.secret_character=="*" and box.edit.placeholder_text.contains("6"))
	assert(box.content.text.contains("không cung cấp"))
	for invalid in ["","ab1234","00123"]:
		box.edit.text = invalid
		box.reply(true)
		assert(box.visible and box.edit.secret and box.events.is_empty())
		assert(box.warning.contains("6 chữ số" if invalid=="00123" else "chỉ bao gồm số"))
	box.present(prompt)
	assert(box.edit.text=="00123")
	assert(box.content.text.contains("không cung cấp"))
	box.reply(false)
	assert(box.events.is_empty() and box.edit.text.is_empty() and not box.visible)
	box.present(prompt)
	box.edit.text = "0010027"
	assert(box.edit.text=="001002")
	box.reply(true)
	assert(box.events.pop_front()=={"op":"second_password","value":"001002"})
	assert(box.edit.text.is_empty() and not box.edit.secret and not box.visible)
	box.present({2:2,4:"other",5:["long input"]})
	assert(box.edit.text=="long input" and box.edit.max_length==0 and box.edit.placeholder_text=="")
	box.free()
	driver.free()
	var local_box = preload("res://ui/client_dialog.gd").new()
	root.add_child(local_box)
	preload("res://tests/client_dialog.gd").check(local_box,preload("res://app/client_dialog.gd"))
	local_box.free()
	print("PASS confirmation, optional cancel, quantity bounds and nonempty input")

func compare_speech(path:String):
	const Speech = preload("res://infra/content/speech.gd")
	var input := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		assert(Speech.encode(PackedFloat32Array([row.sample]))[0]==row.encoded)
		assert(Speech.decode(PackedByteArray([row.input]),row.gain)[0]==PackedFloat32Array([row.output])[0])
		count += 1
	var clip := Speech.playback(PackedByteArray([0,127,254,255]))
	assert(not clip.stereo and clip.mix_rate==44100)
	assert(clip.data.decode_s16(0)==-32512 and clip.data.decode_s16(2)==0 and clip.data.decode_s16(6)==32767)
	print("PASS voice samples ",count)
	quit()

func check_chat():
	preload("res://tests/chat_controls.gd").exchange(root,preload("res://ui/chat.gd"),
		preload("res://infra/network/session.gd"),AidTransport,preload("res://tests/social_wire.gd"))
	preload("res://tests/chat_controls.gd").run(root,preload("res://ui/chat.gd"))
	preload("res://tests/mini_chat.gd").run(root,preload("res://ui/chat.gd"))
	preload("res://tests/rich_text.gd").run(root,preload("res://ui/chat.gd"),preload("res://infra/network/driver/proto.gd"))
	var panel = preload("res://ui/voice_chat.gd").new()
	var recorder = preload("res://infra/content/voice_recorder.gd").new()
	root.add_child(panel)
	root.add_child(recorder)
	await preload("res://tests/voice_chat.gd").check(panel,recorder,preload("res://infra/content/wave_data.gd"),preload("res://infra/content/pcm.gd"))
	panel.free()
	recorder.free()
	var service = preload("res://infra/network/driver/voice_service.gd").new()
	preload("res://tests/voice_protocol.gd").check(service,preload("res://infra/network/driver/proto.gd"))
	service.free()
	var field = preload("res://game/field.gd").new()
	root.add_child(field)
	field.map_id = 7
	field.hero = Vector2(188.8,299.5)
	field.tables = {"maps":{},"rules":{"7":{"IsCopyScene":true}}}
	assert(field.share_location("",150).warning.contains("Không tìm thấy"))
	field.tables.maps["7"] = {}
	assert(field.share_location("",150).warning.contains("không cho phép"))
	field.tables.rules["7"].IsCopyScene = false
	var token := "@GOTO_7_188_299"
	assert(field.share_location("😀",token.length()+2).has("warning"))
	assert(field.share_location("😀",token.length()+3).token==token)
	field.free()
	var ui = preload("res://ui/chat.gd").new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	ui.me = "Sample"
	ui.clicked({"voice":"ID_42"})
	assert(ui.events.pop_front()=={"op":"voice_download","id":"ID_42"})
	ui.voice.events = [{"op":"voice_send"},{"op":"voice_release"}]
	var voices:Array = ui.take_voice()
	assert(voices[0].to=="Chưa có" and voices[0].channel==ui.selected_channel)
	assert(voices[1].op=="voice_release" and ui.take_voice().is_empty())
	for i in 52:
		ui.append({1:"Other",2:"",3:str(i),4:5})
	assert(ui.history.size()==50 and ui.history[0][3]=="2" and ui.small.size()==20)
	ui.append({1:"Sample",2:"Peer",3:"Hello",4:7})
	assert(ui.preview.text=="[Mật] Bạn nói với Peer: Hello")
	ui.append({1:"Other",2:"Peer",3:"Hidden",4:7})
	ui.append({1:"Peer",2:"Sample",3:"World",4:7})
	assert(ui.preview.text=="[Mật] Peer nói với bạn: World")
	ui.append({1:"",2:"",3:"Notice",4:0})
	ui.append({1:"",2:"",3:"Broadcast",4:1})
	ui.filters.select(ui.filters.get_item_index(0))
	ui.refresh()
	assert(ui.lines.get_parsed_text()=="[Hệ thống]: Notice\n[Hệ thống]: Broadcast")
	ui.filters.select(ui.filters.get_item_index(9))
	ui.refresh()
	assert(ui.lines.get_parsed_text().contains("Hello") and not ui.lines.get_parsed_text().contains("Hidden"))
	ui.select_channel(7)
	ui.draft.text = "  <a>say</a>     hi\t  "
	ui.submit()
	assert(ui.popup.dialog.content.text.begins_with("Không có tên") and not ui.draft.text.is_empty())
	ui.popup.dialog.accept.pressed.emit()
	ui.target.text = "Peer"
	ui.submit()
	assert(ui.events.pop_front()=={"op":"chat","channel":7,"to":"Peer","content":"say hi"})
	ui.reset()
	assert(ui.history.is_empty() and ui.small.is_empty())
	ui.free()
	var link = preload("res://ui/chat.gd").new()
	root.add_child(link)
	link.render_message("[A] Go [x] now",'Go <link="GoTo_7_188_299"><color=#ffaa00>[x]</color></link> now')
	assert(link.lines.get_parsed_text()=="[A] Go [x] now")
	for ms in [0,499,500]:
		link.follow([7,188,299],ms)
	assert(link.events.size()==2 and link.events[0]=={"op":"chat_route","map":7,"position":Vector2(188,299)})
	link.show()
	link.open()
	link.stickers.show()
	assert(not link.lines.visible)
	link.stickers.hide()
	assert(link.lines.visible)
	link.set_stickers(ImageTexture.create_from_image(Image.create(512,320,false,Image.FORMAT_RGBA8)))
	assert(link.stickers.item_count==148)
	link.choose_sticker(0)
	link.choose_sticker(147)
	assert(link.draft.text=="#0#147" and not link.send.disabled)
	link.events.clear()
	link.draft.text = "a".repeat(146)
	link.choose_sticker(147)
	assert(link.events.pop_front().op=="chat_warning")
	link.me = "My Name"
	link.clicked("Friend")
	link.clicked("My Name")
	assert(link.target.text=="Friend" and link.selected_channel==7)
	link.target.text = "  My    Name "
	link.submit()
	assert(link.popup.dialog.content.text.begins_with("Không thể tự") and not link.draft.text.is_empty())
	link.popup.dialog.accept.pressed.emit()
	link.append({1:"Peer",3:"First",4:9})
	link._process(9)
	link.append({1:"Guest",3:"Second",4:9})
	link._process(1)
	assert(link.special.visible and link.special.get_parsed_text()=="[Guest]: Second")
	link._process(9)
	assert(not link.special.visible)
	link.free()
	print("PASS chat queue, channels, private participants and normalization")

func check_board():
	var board = preload("res://ui/event_board.gd").new()
	root.add_child(board)
	board.layout(Vector2(1280,720))
	board.accept(50063,{1:20,2:1})
	board.accept(50061,{1:"Event",2:"TIME|62",3:["first","second"]})
	assert(board.active and board.heading.text=="Event" and board.lines[0].text.text=="first" and board.lines[1].text.text=="second")
	assert(board.label.get_parsed_text().ends_with("1:02"))
	board._process(2)
	assert(board.label.get_parsed_text().ends_with("1:00"))
	board.fold()
	board._process(0.2)
	assert(board.expand.visible and board.panel.position.x<0)
	board.fold()
	board.accept(50062,{1:5})
	board._process(5.5)
	assert(board.streak.visible and is_equal_approx(board.streak.background.modulate.a,0.5))
	board.accept(50062,{1:6})
	assert(board.streak.text.ends_with("6") and board.streak.age==0)
	board._process(6)
	assert(not board.streak.visible)
	board.accept(50063,{1:20,2:0})
	assert(not board.active and not board.panel.visible)
	board.free()
	print("PASS event visibility, countdown, folding and streak refresh")

func check_team():
	preload("res://tests/role_previews.gd").run(root,preload("res://ui/view.gd").new(),preload("res://game/actors/wardrobe.gd").new())
	preload("res://tests/social_wire.gd").run(root,AidTransport,preload("res://ui/team.gd"),preload("res://ui/guild.gd"))
	preload("res://tests/team_frame.gd").run(root,preload("res://ui/team.gd"),preload("res://infra/network/driver/team.gd"),preload("res://infra/network/driver/proto.gd"),preload("res://game/team_cards.gd"))
	preload("res://tests/team_applicants.gd").run(root,preload("res://ui/team.gd"),preload("res://infra/network/driver/team.gd"),preload("res://infra/network/driver/proto.gd"))
	const Model = preload("res://infra/network/driver/proto.gd")
	var team = preload("res://infra/network/driver/team.gd").new()
	var ui = preload("res://ui/team.gd").new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	ui.me = 9
	team.ingest(50016,"4:75:Leader".to_utf8_buffer(),9)
	ui.receive(team.snapshot())
	assert(ui.dialog.visible)
	ui.choose("accept",-1)
	assert(ui.events.pop_front().other==75)
	assert(team.request("accept",75,4)==[50018,"-1|4"])
	assert(team.request("decline",75,4)==[50019,"75|-1|0"])
	assert(team.request("approve",32,4)==[50018,"32|4"])
	assert(team.request("reject",32,4)==[50019,"-1|32|1"])
	var leader := {2:75,3:"Leader",7:18,11:33,12:45}
	var player := {2:9,3:"Sample",7:12,11:35,12:85}
	team.ingest(50018,Model.encode("team_info",{1:4,2:75,3:[leader,player]}),9)
	ui.receive(team.snapshot())
	ui.open()
	assert(not ui.dialog.visible and ui.roster.get_child_count()==6 and ui.display_order==[75,9])
	team.ingest(50022,"9:Sample".to_utf8_buffer(),9)
	ui.receive(team.snapshot())
	ui.choose("select",75)
	assert(ui.controls.kick.visible and ui.controls.promote.visible)
	ui.choose("select",9)
	assert(not ui.controls.kick.visible and not ui.controls.promote.visible)
	var attrs := Model.encode("team_member_attributes",{1:75,2:5,3:80,4:70,5:28,6:88,7:3,8:2})
	team.ingest(50023,PackedByteArray([10,attrs.size()])+attrs,9)
	assert(team.members[75].hp==28 and team.members[75].map==5)
	team.ingest(50027,Model.encode("role_data_mini",{2:32,3:"Peer"}),9)
	assert(team.applicants.has(32))
	team.ingest(50024,Model.encode("team_member_changed",{1:32,7:1,8:"Peer"}),9)
	assert(team.members.has(32) and not team.applicants.has(32))
	team.ingest(50021,Model.encode("team_member_changed",{1:32,7:0,8:"Peer"}),9)
	assert(not team.members.has(32))
	team.ingest(50025,PackedByteArray(),9)
	assert(team.id==-1 and team.members.is_empty())
	team.ingest(50017,"52".to_utf8_buffer(),9)
	assert(team.id==52 and team.leader==9)
	preload("res://tests/mini_team.gd").check(ui,team,Model)
	ui.free()
	print("PASS team protocol, invitation, membership, role swap and leave")

func check_people():
	preload("res://tests/other_roles_events.gd").run(root,AidTransport,preload("res://tests/social_wire.gd"),preload("res://infra/network/session.gd"),preload("res://ui/people.gd"))
	preload("res://tests/contact_details.gd").run(root,preload("res://ui/friends.gd"),preload("res://infra/network/driver/friends.gd"),preload("res://infra/network/driver/proto.gd"))
	preload("res://tests/player_ranking.gd").run(root,preload("res://ui/people.gd"),preload("res://infra/network/driver/proto.gd"))
	const Model = preload("res://infra/network/driver/proto.gd")
	var ui = preload("res://ui/people.gd").new()
	var driver = preload("res://infra/network/driver/session.gd").new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	ui.me = 9
	driver.active = true
	for states in [{1:1,2:2},{1:4}]:
		driver.ingest(packed_frame(616,Model.encode("activity_icon_state_data",{1:states})))
	assert(driver.icon_states=={1:4,2:2})
	driver.ingest(packed_frame(616,PackedByteArray([10,100])))
	assert(driver.icon_states=={1:4,2:2})
	driver.character = {1:9}
	driver.ingest(server_frame(50055,"74:5")+server_frame(50055,"74:x"))
	assert(driver.people==[[50055,74,5]])
	var award := Model.encode("bonus_download",{1:true,2:[{1:99,2:2}]})
	driver.ingest(packed_frame(50071,award)+packed_frame(50071,PackedByteArray([18,99])))
	assert(driver.bonus_updates.size()==2 and driver.bonus_updates[0][2][0][1]==99)
	assert(driver.bonus_updates[1]==null)
	driver.drop()
	assert(driver.icon_states.is_empty() and driver.bonus_updates.is_empty())
	ui.choose("rank",{})
	assert(ui.events.pop_front()=={"op":"people","action":"rank","page":1,"type":0})
	var entry := {2:74,3:"Peer",6:25,7:135,8:1}
	driver.people_reply(50076,Model.encode("ranking",{1:[entry,{8:-1000}],2:0,3:11}))
	ui.receive(50076,driver.people.pop_front()[1])
	assert(ui.pages==2 and ui.page==1 and ui.results.get_child_count()==1)
	ui.turn(1)
	ui.turn(1)
	assert(ui.page==2 and ui.events.size()==1)
	ui.events.clear()
	ui.choose("search",{})
	ui.choose("find",{})
	assert(not ui.footer.text.is_empty() and ui.events.is_empty())
	var player := {2:74,3:"Peer",7:25,8:117,9:240,22:-1,24:5}
	var raw := Model.encode("role_data_mini",player)
	driver.people_reply(50065,PackedByteArray([10,raw.size()])+raw)
	var row:Dictionary = driver.people.pop_front()[1]
	row[1].append({2:9})
	ui.receive(50065,row)
	assert(ui.results.get_child_count()==2)
	ui.details(row[1][0])
	assert(ui.commands.get_child(1).get_child_count()==2)
	ui.choose("ask",player)
	assert(driver.friends.request(ui.events.pop_front(),9)==[146,"74"])
	ui.choose("trade",player)
	var peer:int = ui.events.pop_front().role
	assert(not driver.trade.invite(peer,9,{},driver.tips))
	assert(driver.tips.pop_back().contains("xung quanh"))
	assert(driver.trade.invite(peer,9,{74:{}},[])==[172,"9:74:1:-1"])
	ui.team_id = 4
	ui.details(row[1][0])
	assert(ui.commands.get_child(1).get_child_count()==3)
	ui.names = {"5":{"Name":"Map"}}
	ui.receive(50066,player)
	assert(ui.report.link.get_parsed_text()=="Map (117, 240)")
	preload("res://tests/browse_rows.gd").check(ui,driver,Model)
	preload("res://tests/browse_actions.gd").check(ui,driver,Model)
	var card = preload("res://ui/inspection.gd").new()
	root.add_child(card)
	preload("res://tests/inspection.gd").check(card,preload("res://game/inspection.gd"),Model)
	card.free()
	var npc := Model.encode("npctask_state",{1:42,2:1})
	driver.update_npc_states(154,PackedByteArray([10,npc.size()])+npc)
	for packet in ["41:2","42:x","42:3:1"]:
		driver.update_npc_states(153,packet.to_utf8_buffer())
	assert(driver.character[29]==[{1:42,2:1}])
	driver.update_npc_states(153,"42:2".to_utf8_buffer())
	assert(driver.character[29]==[{1:42,2:2}])
	ui.free()
	driver.free()
	print("PASS player search, ranking pagination, invite availability and map position")

func check_agenda():
	preload("res://tests/agenda.gd").run(root,preload("res://ui/agenda.gd"),preload("res://game/field.gd"),preload("res://game/calendar.gd"))
	var field = preload("res://game/field.gd").new()
	root.add_child(field)
	field.role_level = 19
	field.journal = {"schedule":{"5":{"ID":5,"DayOfWeek":[2,8],"LevelJoin":20,"MsgTips":"tip","NPCID":7,
		"MapCode":12,"ItemReward":[123],"ActivityName":"Activity","State":0,"Time":[]}}}
	field.items = {"123":{"Name":"Reward"}}
	field.journal = JSON.parse_string(JSON.stringify(field.journal))
	var ui = preload("res://ui/agenda.gd").new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	var monday:Dictionary = field.agenda(0,0)
	assert(monday.day==2 and monday.entries[0].rewards[0].name=="Reward")
	assert(field.agenda(0,6*86400000).day==8 and field.agenda(3,0).entries.is_empty())
	ui.show_day(monday)
	ui.rows[0].button.pressed.emit()
	var intent = ui.events.pop_front()
	assert(intent=={"op":"world_travel","activity":5,"npc":7,"destination":12})
	assert(field.activity_warning(intent.activity).contains("20") and ui.panel.visible)
	field.role_level = 20
	assert(field.activity_warning(intent.activity)=="tip")
	field.journal.schedule["5"].MsgTips = ""
	field.alive = true
	assert(field.activity_warning(intent.activity)=="")
	ui.free()
	field.free()
	print("PASS activities, week boundary, level, notice and NPC destination")

func check_creatures():
	preload("res://tests/monster_effect.gd").run(root,preload("res://game/field.gd"),preload("res://game/spells.gd"))
	preload("res://tests/monster_guards.gd").run(root,preload("res://game/field.gd"),preload("res://game/spells.gd"))
	preload("res://tests/stance_request.gd").check(root,preload("res://game/field.gd").new(),preload("res://infra/network/driver/session.gd").new(),preload("res://infra/network/driver/proto.gd"),preload("res://game/actors/stance_request.gd"),preload("res://infra/network/driver/posture.gd"))
	var driver = preload("res://infra/network/driver/session.gd").new()
	var codec = preload("res://infra/network/driver/proto.gd")
	var game = preload("res://game/field.gd").new()
	root.add_child(game)
	driver.character = {1:9}
	preload("res://tests/monster_rank.gd").run(game,driver,codec)
	driver.population.receive(122,codec.encode("monster_data",{1:490,2:"Target",6:210,7:100,8:0,9:100,10:100,11:9,13:10}),55)
	var data := {"monsters":driver.population.monsters,"steering":[]}
	game.creature_step(data,0)
	var crowd = game.sprites.crowd
	crowd.reset(true,{})
	crowd.moving = game.creatures
	crowd.replace({"units":[[490,9,"Target",210,100,0,true]]})
	var area := Rect2(0,0,500,500)
	var origin := Vector2(0,300)
	var items:Array = crowd.visible(area,origin)
	var first:Dictionary = crowd.next(items)
	crowd.complete(first,{"image":1,"frames":[[0]]})
	crowd.next(items)
	driver.receive_motion(107,codec.encode("sprite_notify_other_move_data",{1:490,2:210,3:100,4:330,5:100,6:"210_100|330_100",7:3}))
	data.steering = driver.take_motion()
	game.creature_step(data,0.2)
	assert(data.monsters[490][6]==240 and driver.population.monsters[490][6]==210)
	items = crowd.visible(area,origin)
	var east:Dictionary = crowd.next(items)
	assert(is_equal_approx(items[0].phase,200.0/game.creatures[490].motion.cycle_ms(10)))
	assert(east.direction==6 and east.motion=="normalrun" and items[0].pos==Vector2(240,200))
	assert(crowd.frame(items[0],0).image==1)
	crowd.complete(east,{})
	assert(crowd.next(crowd.visible(area,origin)).motion=="normalstand1")
	driver.receive_motion(413,codec.encode("sprite_stop_move",{1:490,2:250,3:100,5:15,6:4}))
	data = {"monsters":driver.population.monsters,"steering":driver.take_motion()}
	game.creature_step(data,0.2)
	assert(game.creatures[490].point==Vector2(250,100) and game.creatures[490].motion.facing==4)
	driver.active = true
	driver.role_id = 9
	game.spells = preload("res://game/spells.gd").new({"skills":{
		"2":{"FixedAttackActionCount":-1,"IsSkillNoAddAttackSpeedCooldown":false},
		"3":{"FixedAttackActionCount":2,"IsSkillNoAddAttackSpeedCooldown":false},
		"4":{"FixedAttackActionCount":-1,"IsSkillNoAddAttackSpeedCooldown":true}}})
	driver.ingest(packed_frame(45025,codec.encode("g2_c_attack_speed_changed",{1:490,2:50,3:30})))
	driver.ingest(packed_frame(45010,codec.encode("g2_c_use_skill",{1:490,2:6,3:2,4:349,5:100})))
	data.steering = driver.take_motion()
	game.creature_step(data,0.1)
	var actor:Dictionary = game.creatures[490]
	assert(actor.action=="attack1" and actor.point.x==250 and is_equal_approx(actor.period,0.4))
	assert(driver.take_casts().is_empty())
	data.steering = []
	game.creature_step(data,0.31)
	assert(actor.action=="fightstand")
	game.creature_step(data,9.6)
	assert(actor.action=="normalstand1")
	for skill in [3,4]:
		driver.ingest(packed_frame(45010,codec.encode("g2_c_use_skill",{1:490,2:7,3:skill,4:350,5:100,6:true})))
		data.steering = driver.take_motion()
		game.creature_step(data,0.01)
		assert(actor.action=="attack2" and actor.point.x==350 and actor.motion.facing==7)
		assert(is_equal_approx(actor.period,0.35 if skill==3 else 0.2))
		assert(actor.attack_count==(2 if skill==3 else 1))
	data = {"monsters":driver.population.monsters,"steering":[]}
	driver.ingest(packed_frame(45014,codec.encode("skill_result",{1:9,2:490,3:5,4:100,5:0})))
	game.creature_step(data,0)
	assert(game.creatures.is_empty() and game.fallen.has(490))
	crowd.reset(true,{})
	crowd.fallen = game.fallen
	var dying:Array = crowd.visible(area,origin)
	var death:Dictionary = crowd.next(dying)
	assert(death.motion=="die" and dying[0].pos.x==350)
	crowd.complete(death,{"image":1,"frames":[[1],[2],[3]]})
	game.creature_step(data,0.5)
	assert(crowd.frame(crowd.visible(area,origin)[0],0.0).rect==[3])
	game.creature_step(data,2.49)
	assert(game.fallen.size()==1)
	game.creature_step(data,0.02)
	assert(crowd.frame(crowd.visible(area,origin)[0],0.0).rect==[3])
	driver.revived(codec.encode("monster_realive_data",{1:490,2:210,3:100,4:7,6:50}))
	data.steering = driver.take_motion()
	game.creature_step(data,0)
	assert(game.creatures[490].point.x==210 and game.creatures[490].action=="normalstand1")
	driver.drop()
	game.free()
	driver.free()

func check_frame_limits():
	var wire = preload("res://infra/network/driver/wire.gd")
	var login := "080000006400313a6f6b3a30".hex_decode()
	var play := "030000006a0031".hex_decode()
	var stream := login+play
	var envelope := PackedByteArray([255,254])+login+PackedByteArray([253])
	assert(wire.new().feed(envelope.slice(2,-1))==[[100,login.slice(6)]])
	for split in range(1,login.size()):
		var reader = wire.new()
		assert(reader.feed(login.slice(0,split)).is_empty())
		assert(reader.feed(login.slice(split))==[[100,"1:ok:0".to_utf8_buffer()]])
	for chunk in [1,2,5,6,7,19]:
		var reader = wire.new()
		var frames := []
		for start in range(0,stream.size(),chunk):
			frames.append_array(reader.feed(stream.slice(start,start+chunk)))
		assert(frames==[[100,login.slice(6)],[106,play.slice(6)]])
	for length in [0,1,-1,131072,2147483647]:
		var reader = wire.new()
		var invalid := login.duplicate()
		invalid.encode_s32(0,length)
		assert(reader.feed(invalid).is_empty() and reader.failed)
		assert(reader.feed(play).is_empty())
	for count in [0,4096,131069]:
		var body := PackedByteArray()
		body.resize(count)
		for i in count:
			body[i] = (i*17)&255
		var frame := play.slice(0,6)+body
		frame.encode_u32(0,count+2)
		var reader = wire.new()
		var frames := []
		for start in range(0,frame.size(),4093):
			frames.append_array(reader.feed(frame.slice(start,start+4093)))
		assert(frames==[[106,body]])
	for count in [0,1,32,131060,131061,131072]:
		var body := PackedByteArray()
		body.resize(count+4)
		for i in body.size():
			body[i] = i&255
		var frame:PackedByteArray = wire.payload(100,body.slice(2,-2),500)
		if count>131060:
			assert(frame.is_empty())
		else:
			for i in frame.size():
				frame[i] ^= wire.MASK
			assert(frame.size()==count+11 and frame.decode_u32(0)==count+7)
			assert(frame.decode_u16(4)==100 and frame.slice(11)==body.slice(2,-2))
			# No shared packet to finalize again. A subsequent encode cannot
			# alter the length, command or payload of this one.
			var saved := frame.duplicate()
			var another:PackedByteArray = wire.payload(101,body.slice(2,-2),501)
			another.fill(0)
			assert(frame==saved)
	var parser = wire.new()
	assert(parser.feed(PackedByteArray()).is_empty())
	assert(parser.feed(login.slice(0,login.size()-1)).is_empty())
	parser = wire.new()
	parser.offset = 7
	var shifted := play.duplicate()
	shifted.encode_u16(4,113)
	assert(parser.feed(shifted+login)==[[106,play.slice(6)],[100,login.slice(6)]])
	for code in [20,100,101]:
		var encoded:PackedByteArray = wire.payload(code,play,5,7)
		assert((encoded.decode_u16(4)^0x8c8c)==(code+7 if code>100 else code))
	var driver = preload("res://infra/network/driver/session.gd").new()
	assert(driver.write_frame(PackedByteArray())==ERR_INVALID_DATA)
	driver.free()
	print("PASS protocol splits, coalescing and payload limits")

func check_gameplay_baseline():
	var tasks = preload("res://game/tasks.gd").new()
	assert(not tasks.ready({2:123,3:100}))
	for kind in [0,8,9]:
		tasks.start({"123":{"TargetType":kind,"TargetNum":5}},[],[])
		for value in [0,1,2]:
			assert(tasks.ready({2:123,3:value})==(value>=1))
	for kind in [1,2,3,4,5,6,7,10,11,12]:
		tasks.start({"123":{"TargetType":kind,"TargetNum":5}},[],[])
		for value in [4,5,6]:
			assert(tasks.ready({2:123,3:value})==(value>=5))
	for kind in [-1,999]:
		tasks.start({"123":{"TargetType":kind,"TargetNum":1}},[],[])
		assert(not tasks.ready({2:123,3:100}))
	var bag = preload("res://game/inventory.gd").new()
	for empty in [null,[]]:
		bag.load_role(empty)
		assert(bag.first(3).is_empty())
	var loose := {1:100,3:-1,7:0,9:1,11:1}
	bag.load_role([loose,{1:101,3:3},{1:102,3:0}])
	assert(bag.first(3)[1]==101)
	bag.load_role([loose,{1:101,3:0}])
	assert(bag.first(3).is_empty())
	bag.load_role([{1:100,3:3},{1:101,3:-1,7:0,9:1,11:1},{1:102,3:3}])
	assert(bag.first(3)[1]==100 and bag.worn.size()==1 and bag.worn[3][1]==102)
	print("PASS objective kinds, missing quest, empty bag and duplicate slots")

func check_quest_target_wire():
	preload("res://tests/auto_target.gd").run(root,preload("res://game/auto_target.gd"),preload("res://game/hunt.gd"),
		preload("res://game/field.gd"),preload("res://game/spells.gd"),preload("res://infra/network/driver/session.gd"))
	var proto = preload("res://infra/network/driver/proto.gd")
	var picker = preload("res://game/casting.gd").new()
	var hunt = preload("res://game/hunt.gd").new()
	var units := {}
	for entry in [[1001,456,40,0],[1002,454,90,0],[1003,454,10,10]]:
		var frame:PackedByteArray = proto.encode("monster_data",{1:entry[0],6:entry[2],9:100,11:entry[1],12:2,17:entry[3]})
		units[entry[0]] = proto.decode("monster_data",frame,[1])
	assert(picker.closest(units,1,Vector2.ZERO)==1001)
	assert(hunt.target(units,454,1,Vector2.ZERO)==1002)
	units.erase(1002)
	assert(hunt.target(units,454,1,Vector2.ZERO)==-1)
	hunt.clear()
	assert(picker.closest(units,1,Vector2.ZERO)==1001)
	print("PASS dynamic NPC excluded and quest monster required")

func check_packet_contract(folder:String):
	const Wire = preload("res://infra/network/driver/wire.gd")
	const Codec = preload("res://infra/network/driver/proto.gd")
	var cases := 0
	for line in FileAccess.get_file_as_string(folder.path_join("packets.txt")).split("\n",false):
		if line.begins_with("invariants="):
			continue
		var args := line.get_slice("=",0).split("/")
		if args[2]=="0123456789ABCDEF":
			continue
		var n := args[0].to_int()
		var start := args[1].to_int()
		var key := args[2].left(2).hex_to_int()
		var data := PackedByteArray()
		for index in range(n+start+8):
			data.append((37*index+11)&255)
		var original := data.duplicate()
		preload("res://tests/social_wire.gd").mask_range(data,start,n,key)
		assert(data==line.get_slice("=",1).strip_edges().hex_decode())
		preload("res://tests/social_wire.gd").mask_range(data,start,n,key)
		assert(original==data)
		cases += 1
	assert(cases==126)
	var models := {
		"login_rep":["080112036261641a01742201782a0179",{1:1,2:"bad",3:"t",4:"x",5:"y",6:0}],
		"register_rep":["08011203626164",{1:1,2:"bad"}],
		"client_verify_siddata":["0a01741080808080081a016d",{1:"t",2:2147483648,3:"m"}],
		"server_verify_siddata":["0a017512016118012201312a0174",{1:"u",2:"a",3:1,4:"1",5:"t"}]}
	for model in models:
		var raw:PackedByteArray = models[model][0].hex_decode()
		var result = Codec.decode(model,raw)
		assert(result==models[model][1] and Codec.encode(model,result)==raw,model)
	for data in ["08011203626164a00607".hex_decode(),"ff08011203626164ff".hex_decode().slice(1,-1)]:
		assert(Codec.decode("register_rep",data)==models.register_rep[1])
	for invalid in ["","12056261","08ff"]:
		assert(Codec.new().fields(invalid.hex_decode()).is_empty())
	var missing:Dictionary = Codec.decode("login_rep","a00607".hex_decode())
	assert(missing[1]==0 and missing[2]=="" and missing[3]=="")
	var full := {1:3,2:"Tải dữ liệu — đã ngắt. ".repeat(300)}
	var compressed := Codec.encode("register_rep",full).compress(FileAccess.COMPRESSION_DEFLATE)
	var wrapped := PackedByteArray([255,255])+compressed+PackedByteArray([255])
	var part := wrapped.slice(2,-1)
	assert(compressed[0]==0x78 and Codec.decode("register_rep",Codec.unwrap(part))==full)
	# Exercise the same SDK receive path used by the registration form.
	var response := Codec.new().fields(part)
	var decoded := preload("res://infra/network/driver/account.gd").decode("register",response)
	assert(decoded.code==3 and decoded.message==full[2])
	assert(Codec.encode("login_rep",{}).is_empty())
	print("PASS 126 Windows packet vectors and account fields")

func check_resource_slices():
	const Bundle = preload("res://infra/content/legacy_bundle.gd")
	const Manifest = preload("res://infra/content/release_xml.gd")
	const VoiceService = preload("res://infra/network/driver/voice_service.gd")
	assert(VoiceService.label_hash("")=="D41D8CD98F00B204E9800998ECF8427E")
	assert(VoiceService.label_hash("abc")=="900150983CD24FB0D6963F7D28E17F72")
	assert(VoiceService.label_hash("ế")==VoiceService.label_hash("?"))
	var entry := {"ID":1,"FileSize":2147483647,"Name":"Đồng bằng","MD5":"x","IsEncryption":false}
	var zip := {"ID":2,"FileSize":2147483647,"Name":"a.zip","MD5":"y","Flag":1,"IsMap":false,"IsFistDownload":true}
	var xml := Manifest.encode({"File":[entry],"Zip":[zip]})
	assert(xml.contains('IsFistDownload="true"') and not xml.contains("IsFirstDownload"))
	var parsed := Manifest.parse(xml.to_utf8_buffer(),false)
	var list := Manifest.initial(parsed)
	assert(list.bytes==4294967294 and list.items.size()==2)
	assert(Manifest.parse("<UpdateList><File/></UpdateList>".to_utf8_buffer(),false).is_empty())
	for size in [136,140,256,1024,300002]:
		var raw := PackedByteArray()
		raw.resize(size)
		for index in size:
			raw[index] = (31*index+97)&255
		var key := PackedByteArray()
		for i in 128:
			key.append((i*17+1)&255)
		var writer := Bundle.new()
		assert(writer.open(raw.duplicate(),key))
		writer.encode()
		assert(writer.block.slice(0,136)==raw.slice(0,136))
		if size>136:
			assert(writer.block!=raw)
		if size==300002:
			var digest := HashingContext.new()
			digest.start(HashingContext.HASH_SHA256)
			digest.update(writer.block)
			assert(digest.finish().hex_encode()=="4f3539d65a7313c8c7d66b8e905fd411b6fbde2e911478e709453375758691e5")
		for limit in [31,65536]:
			var reader := Bundle.new()
			assert(reader.open(writer.block.duplicate(),key))
			assert(reader.step(0)==ERR_INVALID_PARAMETER)
			var frames := 0
			while reader.step(limit)==ERR_BUSY:
				frames += 1
			assert(reader.block==raw and (size!=300002 or frames>0))
	print("PASS resource header, slices, initial download and label hashes")

func check_overlays():
	var canvas = preload("res://ui/canvas.gd").new()
	root.add_child(canvas)
	preload("res://tests/canvas.gd").check(canvas)
	canvas.free()
	var ui = preload("res://ui/view.gd").new()
	root.add_child(ui)
	var notices = ui.notifications
	notices.layout(Vector2(1280,720))
	for i in 5:
		notices.push("Thông báo %d"%i)
	assert(notices.messages.size()==4 and notices.messages[0].node.text=="Thông báo 1")
	notices.action_top = 590
	notices._process(5.0)
	for row in notices.messages:
		assert(row.node.get_rect().end.y<=notices.action_top-8)
	notices.action_top = INF
	assert(notices.messages[0].node.modulate.a==1)
	notices._process(1)
	assert(is_equal_approx(notices.messages[0].node.modulate.a,0.5))
	notices.broadcast("<color=red>One</color>")
	notices.broadcast("Two")
	notices._process(1)
	assert(notices.messages.is_empty() and notices.caption.get_parsed_text()=="One")
	notices._process(8)
	assert(notices.gap==2)
	notices._process(1.9)
	assert(notices.caption.get_parsed_text()=="One")
	notices._process(.11)
	assert(notices.caption.get_parsed_text()=="Two")
	notices.reset()
	assert(not notices.is_processing() and not notices.marquee.visible)
	var buttons := [ui.nearby.launch,ui.agenda.open,ui.skill_tree.launch,ui.tokens.launch,ui.welfare.launch,ui.guild.launch,
		ui.settings.launch,ui.family.launch,ui.friends.launch,ui.mail.launch,ui.prayer.launch,
		ui.crafting.launch,ui.profile.launch,ui.book.launch,ui.shells.launch,ui.mount,ui.auto_panel.launch,ui.team.launcher]
	for i in buttons.size():
		for j in i:
			assert(not buttons[i].get_global_rect().intersects(buttons[j].get_global_rect()),buttons[i].text+" / "+buttons[j].text)
	for child in [ui.tokens.order,ui.guild.list,ui.guild.board,ui.guild.land,ui.guild.prompt]:
		assert(child.get_theme_stylebox("panel").bg_color.a==1.0)
	ui.settings.show()
	for window in [ui.people,ui.team,ui.chat,ui.agenda]:
		window.show()
	for panel in [ui.people.panel,ui.team.panel,ui.team.dialog,ui.agenda.panel,ui.chat.panel]:
		panel.show()
		assert(not ui.top_functions.visible and not ui.team.launcher.visible)
		assert(not ui.chat.preview.visible and not ui.agenda.open.visible)
		assert(panel.get_theme_stylebox("panel").bg_color.a==1.0)
		panel.hide()
		assert(ui.top_functions.visible and ui.chat.preview.visible)
		assert(not ui.people.launch.visible and not ui.welfare.launch.visible)
	ui.free()
	print("PASS overlay visibility and opaque panels")

func check_timing():
	var timer = preload("res://infra/network/driver/timing.gd").new()
	assert(not timer.due(23,50000))
	timer.enter(123)
	assert(not timer.due(23,10122) and timer.due(23,10123))
	assert(not timer.due(23,10124) and timer.due(23,45124))
	assert(not timer.due(23,45124) and not timer.due(23,55123))
	timer.enter(50100)
	assert(not timer.due(23,60099) and timer.due(23,60100))
	timer.enter(123)
	assert(not timer.position_due(922) and timer.position_due(923) and not timer.position_due(924))
	assert(timer.sample(9,2122,4000).is_empty())
	assert(timer.sample(9,2123,4000)=="9:0:0")
	timer.received(613,2123)
	assert(timer.displayed==20 and timer.waiting==0)
	assert(timer.sample(9,4131,6010)=="9:2008:2010")
	assert(timer.label(14131)==9999)
	timer.received(613,14132)
	assert(timer.label(14133)==10001)
	for command in [23,107,112,114]:
		timer.sent(command,60000)
		timer.received(command,60021)
		assert(timer.half_trip==10)
	var ui = preload("res://ui/view.gd").new()
	root.add_child(ui)
	for ms in [300,301,800,801]:
		ui.network_info(ms,1,60.0,74)
		assert(ui.network.caption.text.begins_with("Ping: %dms"%ms))
		assert(ui.network.caption.modulate.is_equal_approx(Color("17e43e" if ms==300 else ("ff0000" if ms==801 else "fac60d"))))
	assert(ui.network.battery.value==74 and ui.network.caption.text.contains("FPS: 60.0"))
	ui.network_info(801,2,45.0,-1)
	assert(ui.network.battery.value==0 and ui.network.caption.text.contains("FPS: 45.0") and not ui.network.caption.text.contains("%"))
	var meter = preload("res://infra/platform/frame_rate.gd").new()
	meter.record(16,0.25)
	assert(meter.fps==64.0)
	meter.record(17,0.3)
	assert(is_equal_approx(meter.fps,20.0) and timer.samples==2)
	preload("res://tests/ping.gd").check(preload("res://infra/network/driver/session.gd").new(),ui)
	ui.network_info(-1,0,0,-1)
	assert(not ui.network.visible)
	ui.free()
	print("PASS position timer, ping, timeout clock and text colors")

func check_retarget():
	var hunt = preload("res://game/hunt.gd").new()
	for row in [[0,1002,false,false],[4999,1002,false,false],[5000,101,false,true],
			[5000,100,false,false],[0,0,true,true]]:
		assert(hunt.recover(row[0],row[1],row[2])==row[3])
	var units := {4:{6:50,7:0,9:100,11:454,12:2,17:0},5:{6:80,7:0,9:100,11:454,12:2,17:0}}
	var quest := {"type":"monster","id":454}
	var state := {"monsters":units,"camp":1}
	assert(hunt.tick(0,false,quest,state,Vector2.ZERO,false).attack==4)
	hunt.path_failed(4)
	units[4][9] = 99
	assert(hunt.tick(200,false,quest,state,Vector2.ZERO,false).attack==4)
	hunt.path_failed(4)
	assert(hunt.tick(400,false,quest,state,Vector2.ZERO,false).attack==5)
	assert(hunt.tick(5400,false,quest,state,Vector2.ONE,false,true).attack==5)
	units[5][9] = 50
	assert(hunt.tick(5600,false,quest,state,Vector2.ONE,false).attack==5)
	assert(hunt.ignored.is_empty())
	assert(hunt.tick(10600,false,quest,state,Vector2.ONE,false).attack==4)
	print("PASS stationary recovery, failed path, movement and HP progress")

func check_preferences():
	preload("res://tests/auto_settings.gd").run(root,preload("res://game/field.gd"),preload("res://game/spells.gd"),
		preload("res://infra/network/session.gd"))
	const Auto = preload("res://game/automation.gd")
	var prefs = preload("res://infra/network/driver/preferences.gd").new()
	prefs.load_role("")
	assert(prefs.needs_save and prefs.accepts() and prefs.data[1][2]==50 and prefs.data[3][2]==800)
	var encoded:String = prefs.encode()
	prefs.load_role(encoded)
	assert(not prefs.needs_save and prefs.data==prefs.defaults())
	prefs.data[1][15] = false
	prefs.data[3][4] = [2,3,4,5,-1]
	prefs.load_role(prefs.encode())
	assert(not prefs.accepts() and prefs.data[3][4]==[2,3,4,5,-1])
	var trained := [{2:2,3:1,6:0},{2:3,3:2,6:0},{2:4,3:4,6:1},{2:5,3:0,6:3}]
	var skills := {"2":{"Type":1,"IsArua":false},"3":{"Type":3,"IsArua":false},
		"4":{"Type":1,"IsArua":true},"5":{"Type":1,"IsArua":false}}
	assert(Auto.selections(prefs.data[3][4],trained,skills)==[2,-1,-1,-1,-1])
	for start in [183,385]:
		assert(not Auto.crystal_allowed(start-1,0) and not Auto.crystal_allowed(start+12,1))
		for i in 12:
			assert(Auto.crystal_allowed(start+i,i+1) and not Auto.crystal_allowed(start+i,i+2))
	print("PASS defaults, saved automation, combat skills and crystal bounds")

func check_supplies():
	var worker = preload("res://game/consumables.gd").new()
	var config = preload("res://infra/network/driver/preferences.gd").defaults()
	config[1][12] = 7
	config[1][13] = 8
	var state := {"auto_config":config,"effects":null,"goods":[],"vitals":{"values":[50,30],"limits":[100,60]}}
	var items := {"7":{"Name":"A"},"8":{"Name":"B"}}
	for pair in [[1,10,20],[2,15,19],[3,15,21],[4,16,20]]:
		items[str(pair[0])] = {"Name":"Food","MedicineProp":[{"MagicName":"lifegrow_v","Value":pair[1]},
			{"MagicName":"managrow_v","Value":pair[2]}]}
	for id in [1,2,3,4,7,8]:
		state.goods.append({1:id+100,2:id,9:1})
	assert(worker.tick(0,state,items).uses==[[103],[107,108]])
	assert(worker.tick(999,state,items).is_empty())
	state.vitals.values[0] = 51
	assert(worker.tick(1000,state,items).uses==[[108]])
	state.effects = [{1:100020}]
	assert(worker.tick(2000,state,items).uses==[[108]])
	state.goods.clear()
	assert(worker.tick(3000,state,items).messages==["Không tìm thấy B!"])
	assert(worker.tick(4000,state,items).messages.is_empty())
	state.effects = []
	assert(worker.tick(6000,state,items).messages==["Không tìm thấy thức ăn!"])
	config[1][1] = false
	config[1][4] = false
	assert(worker.tick(14000,state,items).messages.is_empty())
	print("PASS food buff, dual stat priority, HP/MP thresholds and notice throttle")

func check_sprite_glow():
	const Glow = preload("res://game/actors/equipment_glow.gd")
	preload("res://tests/equipment_glow.gd").run(Glow)
	print("SpriteGlow model PASS")
	if DisplayServer.get_name()!="headless":
		await preload("res://tests/sprite_glow.gd").gpu(root,Glow,preload("res://game/inspection.gd"))
	quit()

func check_mobile_post():
	const Tests = preload("res://tests/mobile_post.gd")
	const Camera = preload("res://game/camera/mobile.gd")
	Tests.run(root,Camera.new())
	check_display()
	if DisplayServer.get_name()!="headless":
		await Tests.gpu(root,Camera.new())
	quit()

func check_display():
	preload("res://tests/character_action.gd").run(root,preload("res://game/field.gd"),preload("res://game/spells.gd"),
		preload("res://infra/network/driver/session.gd"),preload("res://infra/network/driver/proto.gd"),preload("res://tests/social_wire.gd"))
	preload("res://tests/office_marks.gd").run(root,preload("res://game/field.gd"),preload("res://infra/network/driver/identity.gd"))
	preload("res://tests/display_queue.gd").run(preload("res://game/actors/display_queue.gd").new())
	preload("res://tests/display_queue.gd").audio(root,preload("res://game/field.gd").new(),preload("res://infra/services.gd").new())
	const Preferences = preload("res://game/display.gd")
	preload("res://tests/system_settings.gd").run(root,preload("res://ui/settings.gd").new(),Preferences,preload("res://app/flow.gd").new())
	var defaults := Preferences.load_values("",true)
	assert(Preferences.encode(defaults)=="100|100|300|0|0|0|0|0|0|0|0|0|0|0|1")
	assert(Preferences.load_values("",false)[14]==3)
	var input := "20|30|450|1|2|1|0|1|0|0|0|0|0|0|bad"
	var values := Preferences.load_values(input,true)
	assert(values[3]==1 and values[4]==0 and values[14]==1)
	var menu = preload("res://ui/settings.gd").new()
	root.add_child(menu)
	menu.layout(Vector2(1280,720))
	menu.open(values)
	menu.controls[2].value = 150
	menu.finish(false)
	assert(menu.events.is_empty() and values[2]==450)
	menu.open(values)
	assert(menu.controls[2].value==450)
	menu.controls[5].button_pressed = false
	menu.finish(true)
	assert(Preferences.encode(menu.events[0].values)=="20|30|450|1|0|0|0|1|0|0|0|0|0|0|1")
	menu.free()
	print("PASS system defaults, bounds, cancel and explicit save")

func check_zones():
	const Codec = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.active = true
	driver.map_id = 55
	driver.role_id = 9
	driver.character = {1:9}
	for x in [75,95]:
		driver.ingest(packed_frame(50050,Codec.encode("dynamic_area",{1:34,2:x,3:85,4:20022,5:"Camp"})))
	driver.population.advance_objects(5)
	assert(driver.population.zones[34][2]==75)
	driver.population.advance_objects(10)
	assert(driver.population.drain().units[0].slice(0,7)==[0x7F410000+34,20022,"Camp",95,85,0,false])
	driver.ingest(packed_frame(50073,Codec.encode("role_data_mini",{2:65,3:"Guest",8:120,9:98,11:90,14:10})))
	assert(driver.bots.has(65) and not driver.peers.has(65))
	driver.bot_stage.advance(5,driver.steering)
	var events:Array = driver.take_motion()
	assert(events.size()==2 and events[0].spawn==Vector2(120,98) and events[1].has("gear"))
	for map in [4,55]:
		driver.ingest(server_frame(50074,"65:"+str(map)))
		driver.ingest(server_frame(50051,"34:"+str(map)))
		assert(driver.bots.has(65)==(map==4) and driver.population.zones.has(34)==(map==4))
	assert(driver.take_motion()==[{"peer":65,"leave":true}])
	driver.drop()
	driver.free()
	print("PASS area replacement, bot spawn, scoped removal and peer separation")

func check_camp():
	var camp = preload("res://game/camp.gd").new()
	var conf := preload("res://infra/network/driver/preferences.gd").defaults()
	var session := {"auto_config":conf,"group_id":4,"group_size":5,"nearby":{7:{34:-1},9:{34:1}},
		"effects":[],"zones":{1:{4:20022}},"goods":[{1:2,2:10,9:1},{1:3,2:10,9:1}]}
	var items := {"10":{"Name":"A","DetailType":1,"ParticularType":48}}
	var first:Dictionary = camp.support(0,session,items)
	assert(first.invite==[7] and first.wine==3)
	assert(camp.support(1999,session,items)=={"invite":[]})
	session.group_size = 6
	session.effects = [{1:378}]
	assert(camp.support(5000,session,items)=={"invite":[]})
	session.group_id = -1
	session.group_size = 0
	session.zones = {}
	session.effects = []
	assert(camp.support(10000,session,items)=={"invite":[]})
	var points := {1:{2:20016,4:300,5:0},2:{2:20016,4:90,5:20},3:{2:20022,4:0,5:0}}
	assert(camp.choose(0,Vector2.ZERO,points)==2)
	assert(camp.choose(1999,Vector2.ZERO,points)==-1)
	assert(camp.choose(2000,Vector2.ZERO,points)==1)
	assert(camp.choose(4000,Vector2.ZERO,points)==-1)
	assert(camp.choose(10000,Vector2.ZERO,points)==-1)
	preload("res://tests/fire_camp.gd").run(root,preload("res://game/field.gd"),conf,AidTransport,
		preload("res://infra/network/driver/proto.gd"),preload("res://infra/network/session.gd"))
	print("PASS invitation cap, wine buff, nearby wood and exclusion until restart")

class WalkableLoot:
	const SIDE := 64
	var mask := PackedByteArray()
	func _init():
		# The first ten columns, x below 200, are open.
		mask.resize(SIDE*SIDE)
		for i in SIDE*10:
			mask[i] = 1
	func ground() -> Array:
		return [mask,SIDE,Vector2i(SIDE,SIDE)]
	func walkable(point:Vector2) -> bool:
		return KtmNavigation.new().walkable(ground(),point)

func check_loot():
	preload("res://tests/drop_queue.gd").run(preload("res://infra/network/session.gd"),preload("res://tests/social_wire.gd"),preload("res://game/loot.gd"))
	const Codec = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.active = true
	driver.map_id = 55
	driver.character = {1:9}
	var pop = driver.population
	pop.packs.catalog = {"106":{}}
	for x in [150,180]:
		driver.ingest(packed_frame(147,Codec.encode("new_goods_pack_data",{2:31,3:x,4:100,5:106,8:"#00ff00"})))
	pop.packs.advance(5,100,0)
	pop.packs.advance(10,200,0)
	assert(pop.drops.size()==1 and pop.drops[31][3]==150)
	var loot = preload("res://game/loot.gd").new()
	var land := WalkableLoot.new()
	var hero := Vector2(100,100)
	var options:Dictionary = preload("res://infra/network/driver/preferences.gd").defaults()[2]
	var items := {"106":{"IsEquip":false,"Name":"Food","IconBundleDir":"a","Icon":"b"}}
	assert(loot.order(pop.drops[31],hero,land)=={"take":31,"goods":106})
	assert(loot.order(pop.drops[31],Vector2(99,100),land).walk==Vector2(105,100))
	assert(loot.approach==31 and loot.order({},hero,land).is_empty() and loot.approach<0)
	assert(loot.order({2:33,3:250,4:100},hero,land).has("warning"))
	var bag := []
	bag.resize(99)
	bag.fill({3:-1})
	assert(loot.nearest(0,hero,pop.drops,items,bag,options)==31)
	assert(loot.nearest(499,hero,pop.drops,items,bag,options)==-1)
	bag.append({3:-1})
	assert(loot.nearest(500,hero,pop.drops,items,bag,options)==-1)
	bag[0] = {3:1}
	options[2] = 49
	assert(loot.nearest(1000,hero,pop.drops,items,bag,options)==-1)
	options[2] = 50
	assert(loot.nearest(1500,hero,pop.drops,items,bag,options)==31)
	assert(not loot.accepts({5:90,10:1},{"IsEquip":true},options))
	assert(loot.accepts({5:90,10:2},{"IsEquip":true},options))
	options[3] = false
	assert(not loot.accepts({5:183},{},options))
	loot.project(pop.drops,items,{},Vector2(0,200),Rect2(0,0,300,300),hero,2.0)
	assert(loot.hit(Vector2(200,100))==31 and loot.hit(hero)==-1)
	var deadline:int = pop.packs.expires[31]
	pop.packs.advance(11,deadline-1,0)
	assert(pop.drops.has(31))
	driver.ingest(packed_frame(148,"31:9".to_utf8_buffer()))
	assert(not pop.drops and not pop.packs.expires)
	pop.receive(147,Codec.encode("new_goods_pack_data",{2:33,5:106}),55)
	pop.packs.advance(15,deadline,0)
	var next_expiry:int = pop.packs.expires[33]
	pop.packs.advance(16,next_expiry,0)
	assert(pop.drops.has(33))
	pop.packs.advance(17,next_expiry,0)
	assert(not pop.drops)
	driver.free()

func check_auto_panel():
	var prefs = preload("res://infra/network/driver/preferences.gd").new()
	var menu = preload("res://ui/auto_panel.gd").new()
	get_root().add_child(menu)
	var source:Dictionary = prefs.defaults()
	source[1][11] = [24,-1,-1,-1,-1]
	source[1][12] = 101
	source[4][2] = 107
	menu.open(source)
	menu.fields[0][2].button_pressed = false
	menu.finish(false)
	assert(menu.events.is_empty() and source[1][1])
	menu.open(source)
	menu.select(1)
	assert(menu.pages[1].visible and not menu.pages[0].visible)
	for slot in menu.fields:
		if slot[0]==2 and slot[1]==2:
			slot[2].value = 1100
		if slot[0]==3 and slot[1]==3:
			slot[2].button_pressed = false
	menu.finish(true)
	prefs.data = menu.events[0].values
	prefs.load_role(prefs.encode())
	assert(prefs.data[2][2]==1000 and prefs.data[3][3]==2)
	assert(prefs.data[1][11]==source[1][11] and prefs.data[1][12]==101 and prefs.data[4][2]==107)
	assert(source[2][2]==800 and source[3][3]==1)
	var ignored = preload("res://ui/ignored_items.gd").new()
	root.add_child(ignored)
	preload("res://tests/ignored_items.gd").check(ignored,prefs)
	ignored.free()
	menu.free()
	print("PASS automation menu bounds, mode, cancellation and untouched fields")

func check_pickers():
	const Config = preload("res://game/automation.gd")
	var skills := {}
	var learned := []
	for id in range(1,8):
		learned.append({2:id,3:0 if id==5 else 1})
		skills[str(id)] = {"ID":id,"Type":3 if id==2 else 5,"IsArua":id==3,"Name":"A","Icon":"b",
			"WeaponLimit":12 if id==4 else 11,"FactionID":1 if id>=6 else 0,"SubID":2 if id==7 else 0}
	var items := {}
	for i in range(4):
		items[str(i)] = {"Name":"HP","IconBundleDir":"a","Icon":"b","MedicineProp":[
			{"MagicName":"lifepotion_v" if i!=2 else "manapotion_v"}]}
	var goods := [{2:1,9:1},{2:1,9:2},{2:2,9:1},{2:3,9:0}]
	var result := Config.choices(learned,skills,{}, {},1,1,items,goods,{})
	assert(result.skills.size()==2 and result.skills[0].id==1 and result.skills[1].id==6)
	assert(result.hp.size()==1 and result.hp[0].id==1 and result.mp.size()==1 and result.mp[0].id==2)
	var menu = preload("res://ui/auto_panel.gd").new()
	get_root().add_child(menu)
	var source:Dictionary = preload("res://infra/network/driver/preferences.gd").defaults()
	menu.open(source,result)
	for button in [0,5,6,8]:
		menu.show_choices(menu.slots[button])
		menu.grid.get_child(0).pressed.emit()
	menu.finish(true)
	var data:Dictionary = menu.events[0].values
	assert(data[1][11][0]==1 and data[1][12]==1 and data[1][13]==2 and data[3][4][1]==1)
	# Only the two skill lists are shared in memory with the open Unity panel.
	assert(source[1][12]==-1 and source[1][11][0]==1)
	preload("res://tests/auto_fight.gd").run(root,menu,Config,preload("res://infra/network/driver/preferences.gd"),preload("res://infra/network/session.gd"))
	menu.free()
	print("PASS spell and potion filters and five separate slots per mode")

func check_attention():
	var crowd = preload("res://game/actors/crowd.gd").new()
	crowd.reset(true,{})
	var area := Rect2(-300,-300,600,600)
	crowd.replace({"units":[[21,34,"Guide",60,50,1,false],[22,34,"Guide",70,50,2,false]]})
	var vectors := [Vector2.UP,Vector2(-1,-1),Vector2.LEFT,Vector2(-1,1),Vector2.DOWN,Vector2(1,1),Vector2.RIGHT,Vector2(1,-1)]
	for heading in 8:
		crowd.watch(21,Vector2(60,50)+vectors[heading],0)
		assert(crowd.watching[21].direction==heading)
	crowd.watch(21,Vector2(100,50),0)
	var snapshot:Array = crowd.visible(area,Vector2.ZERO)
	assert(snapshot[0].key=="34/6/normalstand1" and snapshot[1].key=="34/2/normalstand1")
	crowd.orient(Vector2(60,70),199)
	assert(crowd.watching[21].direction==6)
	crowd.orient(Vector2(60,70),200)
	assert(crowd.watching[21].direction==4)
	crowd.watch(21,Vector2(10,50),250)
	assert(crowd.watching[21].direction==2)
	for n in range(1,51):
		crowd.orient(Vector2(10,50),250+200*n)
	assert(crowd.watching.has(21))
	crowd.orient(Vector2(10,50),10450)
	assert(not crowd.watching and crowd.visible(area,Vector2.ZERO)[0].key=="34/1/normalstand1")
	crowd.watch(21,Vector2(10,50),11000)
	crowd.replace({"units":[]})
	crowd.orient(Vector2.ZERO,11001)
	assert(not crowd.watching)
	print("PASS NPC facing, independent instances, rescheduling and restoration")

func check_layers():
	preload("res://tests/wardrobe.gd").run(preload("res://game/actors/wardrobe.gd"),
		preload("res://game/actors/presentation.gd"),preload("res://infra/content/updater.gd"))
	var rack = preload("res://game/actors/wardrobe.gd").new()
	var skin := {"Head":"helm11","Armor":"armor01","Weapon":"danshoujian01","Mantle":"","Rider":""}
	var data := {"order":{"DEFAULT":{"Dirs":{"6":[5.0,0.0]}},"MeleeWRun":{"Layers":{"96":[0.0,5.0]}}},
		"action":"MeleeWRun","parts":{"Armor":{"image":"a","frames":{96:{5:[]},97:{5:[]}}},
			"Head":{"image":"b","frames":{96:{0:[]},97:{0:[]}}}}}
	assert(rack.select(skin,true,6,"Run")=="")
	var job:Dictionary = rack.take()
	assert(rack.take().is_empty())
	rack.reset()
	rack.complete(job,data)
	assert(not rack.cache)
	rack.select(skin,true,6,"Run")
	rack.complete(rack.take(),data)
	var key:String = rack.select(skin,true,6,"Run")
	assert(rack.cache[key][0][0][1]=="b" and rack.cache[key][1][0][1]=="a")
	assert(rack.select(skin,false,6,"Run")=="")
	rack.complete(rack.take(),{})
	assert(rack.failed.size()==1 and rack.cache.size()==1)
	print("PASS equipment frame-specific order, direction fallback and stale load")

func check_mount_state():
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9,54:false}
	driver.peers[34] = {"appearance":[1,0,1,-1,3459],54:false}
	for item in ["9:1","34:1","9:bad","34:bad","19:0"]:
		driver.ingest(packed_frame(50046,item.to_utf8_buffer()))
	assert(driver.character[54] and driver.peers[34][54])
	var changes:Array = driver.take_motion()
	assert(changes.size()==1 and changes[0].mounted and changes[0].gear[4]==3459)
	driver.ingest(packed_frame(50046,"9:0".to_utf8_buffer()))
	assert(not driver.character[54] and driver.peers[34][54])
	driver.free()
	var game = preload("res://game/field.gd").new()
	root.add_child(game)
	game.visuals = {"parts":{"Rider":{"1":"horse01"},"MaleHead":{"1":"helm11"},"MaleArmor":{"1":"armor01"}}}
	game.items = {"3459":{"ResMale":1},"3419":{"ResMale":1},"3172":{"ResMale":1}}
	game.inventory.entries = [{2:3459,3:10},{2:3419,3:0},{2:3172,3:1}]
	game.update_suit()
	assert(game.suit.Rider=="" and game.suit.Head=="helm11" and game.suit.Armor=="armor01")
	game.alive = true
	assert(game.mount_warning().is_empty())
	game.conditions.active[6] = 3.0
	assert(game.mount_warning().contains("khống chế"))
	game.conditions.active.clear()
	game.riding = true
	game.update_suit()
	assert(game.suit.Rider=="horse01")
	game.inventory.entries.clear()
	assert(game.mount_warning().contains("chưa trang bị"))
	game.free()
	print("PASS local and nearby mount status by role and equipped slots")

func check_conditions():
	const Codec = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9}
	var game = preload("res://game/field.gd").new()
	root.add_child(game)
	game.alive = true
	game.hero = Vector2(10,20)
	var states = game.conditions
	for id in [9,21,5]:
		driver.ingest(packed_frame(45021,Codec.encode("g2_c_sprite_series_state",{1:9,2:id,3:1.0,4:1})))
	game.apply_motion(driver.take_motion())
	assert(not states.move_allowed() and states.action_allowed() and states.tint()==Color("ffa229"))
	states.advance(0.75)
	states.change({2:21,3:1.0,4:1},game.hero,game.motion)
	states.advance(0.25)
	assert(states.move_allowed() and states.tint()==Color("149900"))
	states.change({2:13,3:1.0,4:1},game.hero,game.motion)
	assert(states.move_allowed() and not states.steer_allowed() and not states.action_allowed())
	states.change({2:13,4:0},game.hero,game.motion)
	for id in [2,6,10,12,18]:
		states.change({2:id,3:1.0,4:1},game.hero,game.motion)
		assert(not states.action_allowed() and not states.move_allowed())
		states.change({2:id,4:0},game.hero,game.motion)
	game.apply_motion([{"condition":{2:15,3:1.0,4:1,5:51,6:60}}])
	for expected in [Vector2(30,40),Vector2(51,60)]:
		states.advance(0.5)
		game.hero = game.posture.advance(game.hero,game.motion,0.5,false)
		assert(game.hero==expected)
	assert(states.active.is_empty() and not game.posture.flying)
	assert(states.tint()==Color.WHITE and states.steer_allowed())
	states.change({2:26,3:4.0,4:1},game.hero,game.motion)
	assert(not states.active)
	game.free()
	driver.free()
	print("PASS role restrictions, refresh, tint order, removal and pull")

func check_contacts():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	var book = driver.friends
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9}
	var menu = preload("res://ui/friends.gd").new()
	root.add_child(menu)
	var data := Proto.encode("friend_data",{1:6,2:12,3:"Guest",4:10,6:1})
	var wire := PackedByteArray([10,data.size()])
	wire.append_array(data)
	driver.ingest(packed_frame(142,wire))
	menu.receive(book.snapshot(),{})
	assert(menu.panel.visible and menu.lines.get_child_count()==1)
	menu.show()
	menu.layout(Vector2(1280,720))
	var popup = menu.popup
	popup.open(Vector2(100,100),menu.panel.size,{1:6,2:12})
	popup.outside.opened = -1
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = popup.global_position+Vector2(20,20)
	popup._input(touch)
	assert(popup.outside.delay<0)
	popup._process(0.2)
	assert(popup.visible and popup.current[2]==12)
	touch.position = Vector2.ZERO
	popup._input(touch)
	popup._process(0.05)
	assert(popup.visible and popup.events.is_empty())
	popup._process(0.06)
	assert(not popup.visible and popup.events.is_empty())
	popup.open(Vector2(100,100),menu.panel.size,{1:6,2:12})
	popup.remove.pressed.emit()
	assert(book.request(popup.events.pop_front(),9)==[144,"6:9"] and not popup.visible)
	popup.open(Vector2(100,100),menu.panel.size,{1:6,2:12})
	popup.info.pressed.emit()
	assert(popup.events.pop_front().role==12 and not popup.visible)
	assert(book.request({"action":"list"},9)==[142,"9"])
	for i in 2:
		driver.ingest(packed_frame(146,Proto.encode("role_data_mini",{2:22,3:"Alpha",7:48})))
	assert(book.requests.size()==1)
	menu.receive(book.snapshot(),{})
	menu.select(3)
	menu.pending.accept.pressed.emit()
	assert(book.request(menu.events.pop_back(),9)==[143,"-1:22:Alpha:0"])
	assert(book.request({"action":"reject","role":22},9)==[145,"22"])
	driver.ingest(packed_frame(145,"9:22".to_utf8_buffer()))
	assert(book.requests.is_empty())
	for kind in [0,1,2]:
		driver.ingest(packed_frame(143,Proto.encode("friend_data",{1:6,2:12,3:"Guest",10:kind})))
		assert(book.contacts.size()==1 and book.contacts[6][10]==kind)
	assert(book.receive(143,Proto.encode("friend_data",{1:-10001,10:1}),9).contains("Chặn"))
	assert(book.request({"action":"remove","db":6},9)==[144,"6:9"])
	driver.ingest(packed_frame(144,"6:Guest:9".to_utf8_buffer()))
	assert(not book.contacts)
	assert(menu.page_rows(range(6),1)==range(5))
	assert(menu.page_rows(range(7),2).is_empty())
	assert(menu.page_rows(range(17),2)==range(6,17))
	menu.free()
	driver.free()
	print("PASS contact types, invitations, removal and reference page ranges")

func check_book():
	var tasks = preload("res://game/tasks.gd").new()
	var row := {"ID":100,"Title":"Quest","TaskClass":0,"PrevTask":-1,"NextTask":100,"MinLevel":9,
		"MaxLevel":-1,"DoingTalk":"Test","Taskaward":"5,3#x,1#8,4#2#5,1#5,4,1","Experienceaward":2000,
		"Bac":0,"BacKhoa":100,"DongKhoa":0,"TargetType":0}
	tasks.start({"100":row},[{1:4,2:100,3:0}],[])
	var items := {"5":{"Name":"Item","Icon":"test","IconBundleDir":"a"}}
	assert(tasks.chain(0).size()==1 and not tasks.chain(5))
	var data:Dictionary = tasks.detail(100,9,items,{})
	assert(data.items.size()==3 and data.items[0].quantity==3 and data.progress=="1/1")
	assert(data.rewards=="Kinh nghiệm: 2.000, Bạc khóa: 100" and data.eligible)
	assert(not tasks.detail(100,8,items,{}).eligible)
	assert(tasks.money(100020003)=="1 Ức 2 Vạn 3")
	var view = preload("res://ui/quest_book.gd").new()
	root.add_child(view)
	view.show()
	view.show_list(tasks.chain(0))
	for pair in [[1.0,1],[0.65,1],[0.55,3]]:
		var detail := data.duplicate(true)
		detail.items.resize(pair[1])
		detail.text = "Gặp <color=#FFCC00>Bạch Thu</color> [b]ở <color=red>thôn</color>"
		view.scale = Vector2.ONE*pair[0]
		view.show_detail(detail)
		await process_frame
		await process_frame
		assert(view.icons.get_child_count()==pair[1])
		assert(view.story.get_parsed_text()=="Gặp Bạch Thu [b]ở thôn")
		assert(view.story.text.contains("[color=#FFCC00]Bạch Thu[/color]"))
		assert(preload("res://ui/hud/markup.gd").colors("<color=#00CC00>X")=="[color=#00CC00]X[/color]")
		var edge := -INF
		for icon in view.icons.get_children():
			var box:Rect2 = icon.get_global_rect()
			assert(box.size.x>0 and box.size.y>0 and box.position.x>edge)
			assert(box.position.y>=view.awards.get_global_rect().end.y)
			edge = box.end.x
	view.cancel()
	assert(view.events.back()=={"op":"abandon","id":100,"db":4})
	view.free()
	print("PASS quest reward layout 100%, 65%, 55%, currency and cyclic chain")
func check_clicks():
	var clicks = preload("res://ui/button_audio.gd").new()
	var button := Button.new()
	button.size = Vector2(160,90)
	root.add_child(button)
	root.add_child(clicks)
	var received := []
	button.pressed.connect(func(): received.append(1))
	await process_frame
	button.pressed.emit()
	assert(clicks.take()==0 and received.size()==1)
	var move := InputEventMouseMotion.new()
	move.position = Vector2(20,20)
	root.push_input(move,true)
	for cancelled in [true,false]:
		for down in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = move.position
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			event.canceled = cancelled and not down
			root.push_input(event,true)
		assert(clicks.take()==int(not cancelled))
	for cancelled in [true,false]:
		for down in [true,false]:
			var tap := InputEventScreenTouch.new()
			tap.position = move.position
			tap.pressed = down
			tap.canceled = cancelled and not down
			root.push_input(tap,true)
		assert(clicks.take()==int(not cancelled))
	for down in [true,false]:
		button.grab_focus()
		var submit := InputEventAction.new()
		submit.action = "ui_accept"
		submit.pressed = down
		root.push_input(submit,true)
	assert(clicks.take()==1)
	assert(received.size()==4)
	button.disabled = true
	clicks.observe(button)
	button.pressed.emit()
	assert(clicks.take()==0)
	clicks.free()
	button.free()

func check_timers():
	preload("res://tests/timed_effects.gd").check(preload("res://game/actors/magic.gd").new(),preload("res://infra/network/driver/duel.gd").new(),preload("res://infra/network/driver/welfare.gd").new())
	preload("res://tests/frame_tasks.gd").check(preload("res://ui/frame_tasks.gd").new())
	var jobs = preload("res://game/actors/timers.gd").new()
	jobs.once("turn",0,10)
	jobs.once("turn",7,10)
	assert(jobs.advance("turn",10)==jobs.WAITING)
	assert(jobs.advance("turn",17)==jobs.DONE)
	assert(jobs.advance("turn",18)==jobs.WAITING)
	jobs.repeat("turn",18,0.5,200)
	assert(jobs.advance("turn",18)==jobs.TICK)
	assert(jobs.advance("turn",600)==jobs.TICK)
	assert(jobs.advance("turn",600)==jobs.WAITING)
	assert(jobs.advance("turn",800)==jobs.TICK)
	assert(jobs.advance("turn",1000)==jobs.DONE)
	jobs.once("cancel",1000,20)
	jobs.cancel("cancel")
	assert(jobs.advance("cancel",1020)==jobs.WAITING)

func check_press():
	var button = preload("res://ui/bag_close.gd").new()
	root.add_child(button)
	button.size = Vector2(110,52)
	button.button_down.emit()
	await button.tween.finished
	assert(button.graphic.scale.is_equal_approx(Vector2(0.9,0.9)) and button.size==Vector2(110,52))
	button.mouse_exited.emit()
	await button.tween.finished
	assert(button.graphic.scale==Vector2.ONE)
	button.mouse_entered.emit()
	await button.tween.finished
	assert(button.graphic.scale.x<1.0)
	button.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(button.graphic.scale==Vector2.ONE and not button.held)
	button.button_down.emit()
	button.button_up.emit()
	await button.tween.finished
	assert(button.graphic.scale==Vector2.ONE)
	button.free()

func check_duel():
	preload("res://tests/combat_order.gd").run(root,preload("res://game/field.gd"),preload("res://game/spells.gd"),
		preload("res://infra/network/driver/preferences.gd").defaults(),AidTransport,preload("res://infra/network/driver/proto.gd"),
		preload("res://infra/network/session.gd"))
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.active = true
	var box = preload("res://ui/message_box.gd").new()
	root.add_child(box)
	for ok in [false,true]:
		driver.ingest(server_frame(50034,"75:Leader"))
		box.present(driver.prompts.pop_front())
		box.reply(ok)
		assert(driver.duel.request(box.events.pop_front(),{},[])==[50035,"75:"+str(int(ok))])
		assert(driver.duel.opponent==-1)
	assert(not driver.duel.request({"role":75},{},[]))
	assert(driver.duel.request({"role":75},{75:{}},[])==[50034,"75"])
	driver.ingest(server_frame(50036,"75:Leader"))
	assert(driver.duel.opponent==75)
	driver.ingest(server_frame(50037,"9:75:Leader"))
	assert(driver.duel.opponent==-1 and driver.duel.result.winner==9)
	driver.ingest(server_frame(50037,"-1:75:Leader"))
	assert(not driver.duel.result)
	driver.ingest(server_frame(50053,"75:Leader")+server_frame(50053,"75:Leader"))
	assert(driver.duel.hostile.size()==1)
	driver.ingest(server_frame(50054,"75:Leader"))
	assert(not driver.duel.hostile)
	box.free()
	driver.free()

func check_fight():
	var field = preload("res://game/field.gd").new()
	root.add_child(field)
	field.map_id = 6
	var box = preload("res://ui/message_box.gd").new()
	root.add_child(box)
	var data := {"role":75,"name":"Peer","points":0}
	assert(field.confirm_fight(data).has("warning"))
	field.nearby_ids = {75:{}}
	for free in [true,false]:
		field.tables = {"rules":{"6":{"FreePK":free}}}
		for own in [0,20]:
			field.pk_value = own
			for other in [0,20]:
				data.points = other
				var prompt:Dictionary = field.confirm_fight(data)
				assert(prompt[4].contains("sẽ làm")== (not free and not (other>0 and own==0)))
				box.present(prompt)
				box.reply(false)
				assert(not box.events)
				box.present(prompt)
				box.reply(true)
				assert(box.events.pop_front()=={"op":"fight","role":75,"confirmed":true})
	box.free()
	field.free()

func check_music():
	var player = preload("res://infra/content/music.gd").new()
	root.add_child(player)
	var clip := AudioStreamWAV.new()
	clip.data = PackedByteArray([0,0,0,0])
	player.change(clip)
	for i in 8:
		player.poll(1.0)
	assert(not player.playing)
	player.poll(1.0)
	assert(player.playing)
	player.stop()
	player.poll(20.0)
	assert(not player.playing and player.silent==1)
	for i in 9:
		player.poll(1.0)
	assert(player.playing)
	player.change(null)
	assert(not player.playing and player.silent==0)
	player.free()

func check_profile():
	preload("res://tests/role_part.gd").run(root,preload("res://ui/profile.gd"),preload("res://ui/hud/meters.gd"),preload("res://ui/nearby.gd"))
	preload("res://tests/role_allocation.gd").run(root,preload("res://ui/profile.gd"))
	preload("res://tests/profile_gear.gd").run(root,preload("res://ui/profile.gd"),preload("res://game/profile_gear.gd"),preload("res://infra/network/driver/bag_modify.gd"),preload("res://infra/network/driver/warehouse.gd"))
	var driver = preload("res://infra/network/driver/session.gd").new()
	var panel = preload("res://ui/profile.gd").new()
	root.add_child(panel)
	preload("res://tests/role_tabs.gd").run(panel,preload("res://infra/network/driver/proto.gd"))
	for child in panel.panel.get_children():
		if child is Button:
			assert(child.get_index()<panel.titles.get_index())
	assert(panel.panel.get_index()<panel.picker.get_index())
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9,24:1000,30:"5|0|0|0|0|0|0|0|0|0"}
	assert(driver.profile_request()=="9:5")
	driver.character[30] = "5|0"
	assert(driver.profile_request()=="9:-1")
	for flag in [0,1,0]:
		driver.ingest(packed_frame(50001,PackedByteArray([10,2,8,45,16,flag])))
		assert(driver.profiles.size()==1)
		panel.receive(driver.profiles.pop_front())
		assert(panel.panel.visible==(flag==1 or not panel.values.text.is_empty()))
	assert(panel.values.text.contains("45"))
	var a = panel.allocation
	a.open()
	a.change(0,50)
	a.change(1,3)
	assert(a.left()==0 and a.delta==[45,0,0,0])
	a.ask("reset")
	a.popup.dialog.accept.pressed.emit()
	assert(a.left()==0 and a.accept.disabled and a.delta==[0,0,0,0])
	a.ask("close")
	a.open()
	a.change(1,2)
	a.change(2,3)
	a.change(3,4)
	a.ask("close")
	a.popup.dialog.cancel.pressed.emit()
	assert(a.visible and a.left()==36)
	a.ask("save")
	a.popup.dialog.accept.pressed.emit()
	assert(driver.allocation_bytes(a.events.pop_front().points)==PackedByteArray([8,9,24,4,32,2,40,3]))
	driver.ingest(server_frame(516,"-1:9"))
	assert(driver.profiles.is_empty() and a.left()==36)
	driver.ingest(server_frame(516,"1:9"))
	panel.receive(driver.profiles.pop_front())
	assert(a.left()==45 and a.visible)
	a.hide()
	panel.populate({"a":{"ID":1,"Sex":0,"SpriteName":"M"},"b":{"ID":1001,"Sex":1,"SpriteName":"F"}},{},1)
	assert(panel.list.get_child_count()==1)
	panel.face.pressed.emit()
	panel.list.get_child(0).pressed.emit()
	assert(not panel.picker.visible and panel.events.pop_front()=={"op":"portrait","id":1001})
	assert(driver.character[24]==1000)
	driver.ingest(server_frame(50055,"9:1001"))
	assert(driver.character[24]==1001)
	driver.peers[7] = {24:0}
	driver.ingest(server_frame(50055,"7:2"))
	assert(driver.peers[7][24]==2 and driver.character[24]==1001)
	preload("res://tests/pk_modes.gd").check(panel)
	driver.ingest(server_frame(151,"9:4:8"))
	driver.ingest(server_frame(152,"9:73"))
	driver.ingest(server_frame(151,"7:3:6"))
	driver.ingest(server_frame(152,"7:2"))
	driver.ingest(server_frame(151,"9:1:invalid"))
	assert(driver.character[10]==4 and driver.character[51]==8 and driver.character[11]==73)
	assert(driver.peers[7][10]==3 and driver.peers[7][51]==6 and driver.peers[7][11]==2)
	driver.population.monsters[15] = {12:2}
	driver.ingest(server_frame(151,"15:4:7"))
	assert(driver.population.monsters[15][12]==7)
	panel.free()
	driver.free()

func check_production():
	preload("res://tests/crafting.gd").run(root,preload("res://game/crafting.gd"),preload("res://ui/crafting.gd"),preload("res://infra/network/session.gd"))
	var service = preload("res://infra/network/driver/session.gd").new()
	service.active = true
	service.character = {56:{1:{2:1,3:0}}}
	var craft = preload("res://game/crafting.gd").new()
	var menu = preload("res://ui/crafting.gd").new()
	root.add_child(menu)
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	craft.data = JSON.parse_string(archive.read_file("tables.json").get_string_from_utf8()).trades
	archive.close()
	assert(craft.data.TotalRecipe.size()==1751)
	craft.items = {"2184":{"Name":"A"},"2194":{"Name":"B"}}
	var snapshot := {"energy":[0,4],"trades":service.character[56],"goods":[],"production":service.production}
	craft.observe(snapshot)
	menu.refresh(craft.choices(),0)
	assert(menu.menus[1].item_count>1)
	craft.choose(1,5,1)
	var list:Dictionary = craft.choices()
	assert(list.levels.size()==1 and list.recipes[1]=="B")
	menu.refresh(list,3)
	craft.select(1)
	assert(not craft.ready)
	craft.energy[1] = 5
	craft.select(1)
	craft.automatic = true
	assert(craft.request().has("warning") and not craft.automatic)
	craft.goods = [{2:2184,9:1},{2:2184,9:2}]
	assert(craft.quantity(2184)==3 and craft.details().contains("3/1"))
	assert(craft.request()=={"op":"craft","id":1})
	service.ingest(server_frame(50058,"1"))
	craft.begin()
	craft.advance(0.5)
	assert(craft.percent==50)
	craft.advance(0.5)
	assert(craft.percent==100 and craft.pending and not craft.request())
	service.ingest(server_frame(50059,"1:2:100"))
	assert(service.production==[50058,50059])
	craft.observe(snapshot)
	assert(craft.ready and not craft.pending and craft.rank()==2)
	assert(craft.status().text.contains("100/"))
	service.ingest(server_frame(50059,"-1"))
	assert(service.production.size()==3 and craft.rank()==2)
	menu.update_status(craft.status())
	assert(menu.experience.report.text.contains("100/"))
	menu.free()
	service.free()

func check_sort():
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.active = true
	driver.character = {27:[{1:7}]}
	driver.ingest(packed_frame(237,PackedByteArray([10,4,8])))
	assert(driver.character[27][0][1]==7 and not driver.take_bag())
	driver.ingest(packed_frame(237,PackedByteArray([10,4,8,42,88,2,10,4,8,45,88,1])))
	assert(driver.character[27].size()==2 and driver.character[27][0][11]==2 and driver.character[27][1][1]==45)
	assert(driver.take_bag()[0].reload)
	driver.ingest(packed_frame(237,PackedByteArray()))
	assert(driver.character[27]==[])
	driver.free()

func check_titles():
	preload("res://tests/title_selection.gd").run(root,preload("res://ui/titles.gd"),preload("res://infra/network/driver/identity.gd"))
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.active = true
	driver.character = {1:9,2:"A",59:[{1:3,2:0,3:0}],64:-1}
	driver.honors.catalog = {"100":{"Text":"Test","Description":"Known"}}
	driver.ingest(server_frame(50131,"1:100")+server_frame(50131,"1:100")+server_frame(50131,"1:999"))
	assert(driver.character[63]==[100])
	var titles = preload("res://ui/titles.gd").new()
	root.add_child(titles)
	titles.update_list(driver.character[63],-1,driver.honors.catalog)
	titles.select(0)
	titles.send()
	titles.send()
	assert(titles.events==[{"op":"title","id":100}] and driver.character[64]==-1)
	driver.ingest(server_frame(50130,"9:100"))
	assert(driver.character[64]==100)
	titles.update_list(driver.character[63],100,driver.honors.catalog)
	assert(titles.apply.disabled and titles.detail.text=="Known")
	driver.ingest(server_frame(50131,"-1:100"))
	titles.update_list(driver.character[63],100,driver.honors.catalog)
	assert(not titles.apply.visible and titles.selected==-1)
	driver.ingest(packed_frame(50068,PackedByteArray([8,9,18,1,66])))
	assert(driver.character[2]=="B" and driver.role_name=="B")
	driver.ingest(packed_frame(50067,PackedByteArray([8,9,18,1,67,26,1,68])))
	assert(driver.character[57]=="C" and driver.character[58]=="D")
	driver.ingest(packed_frame(50069,PackedByteArray([8,3,16,2,24,7])))
	assert(driver.character[59][0]=={1:3,2:2,3:7})
	driver.free()
	titles.free()
func check_popup_visibility():
	var screen = preload("res://ui/view.gd").new()
	root.add_child(screen)
	screen.hud.show()
	screen.auto_panel.show()
	screen.hud.popup.show()
	assert(not screen.auto_panel.launch.visible and not screen.settings.launch.visible)
	screen.hud.popup.hide()
	assert(screen.auto_panel.launch.visible)
	screen.free()

func check_standing():
	preload("res://tests/role_packets.gd").run(preload("res://infra/network/session.gd"),preload("res://infra/network/driver/proto.gd"))
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.active = true
	driver.character = {1:9,59:[{1:101,2:1,3:0}]}
	driver.peers[7] = {1:7}
	driver.ingest(server_frame(50070,"9:9876543210"))
	assert(driver.character[60]==9876543210)
	driver.ingest(server_frame(50122,"7:5:4:3:2:1"))
	assert(driver.peers[7]=={1:7,6:5,38:4,8:3,39:2,62:1})
	driver.ingest(server_frame(50133,"91:92:93:94"))
	assert(driver.character[47]==91 and driver.character[46]==92)
	driver.ingest(server_frame(50133,"0:0:x:0"))
	assert(driver.character[47]==91)
	driver.ingest(server_frame(213,"x:1"))
	assert(driver.character[43]==1)
	for bad in ["1:0:0","1:y","1:2147483648"]:
		driver.ingest(server_frame(213,bad))
	assert(driver.character[43]==1)
	driver.ingest(server_frame(213,"9: 0 "))
	assert(driver.character[43]==0)
	driver.ingest(packed_frame(50069,PackedByteArray([8,101,16,1,24,45])))
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var rows:Array = JSON.parse_string(archive.read_file("tables.json").get_string_from_utf8()).reputation
	archive.close()
	assert(rows.size()==12)
	var panel = preload("res://ui/standing.gd").new()
	root.add_child(panel)
	panel.refresh(rows,driver.character[59],91,92,9876543210)
	assert(panel.list.item_count==13 and panel.list.get_item_text(1).contains("45/100"))
	driver.character[59][0][2] = 999
	panel.refresh(rows,driver.character[59],91,92,9876543210)
	assert(panel.list.get_item_text(1).ends_with("0/0"))
	preload("res://tests/role_reputation.gd").run(panel,preload("res://infra/network/driver/identity.gd"),preload("res://infra/network/driver/proto.gd"),rows)
	panel.free()
	driver.free()

func check_forge():
	preload("res://tests/forge_school.gd").run(root,AidTransport,preload("res://infra/network/driver/proto.gd"),
		preload("res://infra/network/driver/forge.gd"),preload("res://ui/other_face.gd"),
		preload("res://game/field.gd"),preload("res://game/spells.gd"))
	const Forge = preload("res://infra/network/driver/forge.gd")
	var order := {"item":8,"stones":[3,130],"recipe":24,"product":67,"kind":4,"currency":2}
	assert(Forge.encode(50047,order)==PackedByteArray([8,8,16,3,16,130,1,24,2]))
	assert(Forge.encode(50048,order)==PackedByteArray([8,3,8,130,1,16,2]))
	assert(Forge.encode(50049,order)==PackedByteArray([8,8,16,2]))
	assert(Forge.encode(50075,order)==PackedByteArray([8,8,16,3,16,130,1,24,4]))
	assert(Forge.encode(50137,order)==PackedByteArray([8,8,16,24,24,3,24,130,1,32,67]))
	assert(Forge.encode(50138,order)=="8".to_ascii_buffer())
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.active = true
	for code in [50047,50048,50049,50075]:
		driver.ingest(server_frame(code,"-1"))
		assert(not driver.forge_results)
		driver.ingest(server_frame(code,"0"))
		assert(driver.forge_results.size()==int(code==50047))
		if code==50047:
			var failed:Dictionary = driver.forge_results.pop_front()
			assert(not failed.effect and not failed.refresh and failed.clear)
		driver.ingest(server_frame(code,"1"))
		var result:Dictionary = driver.forge_results.pop_front()
		assert(result.clear and result.effect==(code in [50047,50075]) and result.remove_source==(code==50049))
	driver.ingest(server_frame(50137,"")+server_frame(50138,""))
	assert(driver.forge_results[0].close and driver.forge_results[1].clear)
	driver.free()

func check_crystal_flow():
	var mixer = preload("res://game/crystals.gd").new()
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var items:Dictionary = JSON.parse_string(archive.read_file("items.json").get_string_from_utf8())
	archive.close()
	mixer.load_items(items)
	preload("res://tests/crystals.gd").run(root,preload("res://game/crystals.gd"),preload("res://ui/crystals.gd"),preload("res://infra/network/driver/forge.gd"),items)
	assert(mixer.stones.size()==24)
	var refine = preload("res://game/crystals.gd").new()
	assert(refine.configure("UIEquipRefineToFS",null,items,{}))
	var gear := {1:70,2:3619,4:0,6:"",10:1}
	assert(refine.allowed(gear) and refine.order(0,0).has("warning"))
	assert(refine.add(gear)=="" and refine.add(gear)!="")
	assert(refine.view(items).products[0].name=="Ngũ Hành Hồn Thạch" and refine.view(items).products[0].count==153)
	assert(refine.order(0,0)=={"command":50138,"item":70})
	refine.complete()
	assert(refine.slots.is_empty())
	var now := preload("res://game/math/values.gd").milliseconds("2025-01-01T00:00:00")
	gear[6] = "2025-01-01 23:59:59"
	assert(refine.refined(gear,items["3619"],now)==null)
	gear[6] = "2025-01-03 00:00:00"
	assert(refine.refined(gear,items["3619"],now)==10)
	var normal := {"DetailType":3,"MakeCost":1999,"Level":7,"IsEquip":true}
	gear[10] = 0
	assert(refine.refined(gear,normal,now)==null)
	gear[14] = {3:"Maker"}
	assert(refine.refined(gear,normal,now)==1)
	gear[4] = 1
	assert(refine.refined(gear,normal,now)==null)
	for mode in [-1,-2]:
		var split = preload("res://game/crystals.gd").new()
		archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))
		var prices:Dictionary = JSON.parse_string(archive.read_file("upgrades.json").get_string_from_utf8()).values
		archive.close()
		assert(split.configure("UISplitEquipCrystalStones" if mode==-1 else "UISplitCrystalStone",[10,80],items,prices))
		assert(split.order(0,0).has("warning"))
		assert(split.add({1:6,2:3737 if mode==-1 else 183,4:9,10:0})!="")
		assert(split.add({1:7,2:3737 if mode==-1 else 192,4:10,10:0})=="")
		assert(split.order(0,0)=={"command":50049,"item":7,"currency":mode})
		assert(not split.view(items).products.is_empty())
		split.complete()
		assert(split.slots.is_empty()==(mode==-2))
	assert(mixer.order(0,0).has("warning"))
	for id in 15:
		assert(mixer.add({1:id,2:183,10:0})=="")
	assert(mixer.add({1:26,2:183,10:0})!="")
	mixer.slots.erase(1)
	mixer.add({1:91,2:183,10:0})
	assert(mixer.order(10000,0).has("warning"))
	assert(mixer.order(0,150).stones[1]==91)
	mixer.bound = false
	assert(mixer.order(150,0).currency==1)
	var panel = preload("res://ui/crystals.gd").new()
	root.add_child(panel)
	panel.display(mixer.view(items))
	assert(panel.slots.size()==15 and panel.fee.text=="150")
	panel.slots[1].pressed.emit()
	assert(panel.events[0].actions[0].intent.id==1)
	panel.free()

func check_submission():
	preload("res://tests/custom_windows.gd").run(AidTransport,preload("res://infra/network/session.gd"),
		preload("res://infra/network/driver/proto.gd"),preload("res://game/crystals.gd"),
		preload("res://tests/social_wire.gd"),preload("res://tests/forge_school.gd"))
	const Proto = preload("res://infra/network/driver/proto.gd")
	const Packet = preload("res://infra/network/driver/submission.gd")
	var model = preload("res://game/submission.gd").new()
	var panel = preload("res://ui/submission.gd").new()
	root.add_child(panel)
	var items := {"10":{"Name":"A","IsEquip":true},"11":{"Name":"B","IsEquip":false}}
	var stock := [{1:1,2:10,3:-1,9:1},{1:2,2:10,3:-1,9:1}]
	for i in range(3,19):
		stock.append({1:i,2:11,3:-1,9:2})
	for required in [false,true]:
		var request := Packet.open(50079,Proto.encode("g2_c_input_equip_and_materials",{1:"Test",4:required,5:"tag"}))
		model.open(request,stock,items)
		assert(model.submit().has("warning"))
		assert(model.put(1).is_empty() and not model.put(2).is_empty())
		assert(model.submit().has("warning")==required)
		model.put(3)
		model.put(4)
		var reply = Proto.decode("c2_g_input_equip_and_materials",Packet.encode(model.submit()))
		assert(reply[1][1]==1 and reply[2].size()==1 and reply[2][0][1]==4 and reply[3]=="tag")
		panel.display(model.view())
		assert(panel.placed.get_child_count()==15 and panel.equipment.entry.source[1]==1)
		model.remove(-1)
		assert(model.submit().has("warning"))
	model.open(Packet.open(50078,Proto.encode("g2_c_input_items",{1:"Test",4:"tag2"})),stock,items)
	assert(model.submit().has("warning"))
	model.put(1)
	var response = Proto.decode("c2_g_input_items",Packet.encode(model.submit()))
	assert(response[1][0][1]==1 and response[2]=="tag2")
	panel.display({})
	assert(panel.code.visible and not panel.bag.visible)
	panel.free()

func check_mail():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var box = preload("res://infra/network/driver/mail.gd").new()
	var panel = preload("res://ui/mail.gd").new()
	root.add_child(panel)
	var packet := PackedByteArray()
	Proto.append_value(packet,1,"mail_data",{1:7,10:1,11:"Test",13:2,14:3})
	box.receive(365,packet)
	panel.receive(box.snapshot())
	assert(panel.panel.visible and panel.rows.item_count==1 and panel.claim.disabled)
	assert(box.request({"action":"read","id":7},9)==[366,"9:7"])
	box.receive(366,Proto.encode("mail_data",{1:7,12:"Coins"}))
	panel.receive(box.snapshot())
	assert(not panel.claim.disabled and panel.message.text.contains("Coins"))
	box.receive(366,Proto.encode("mail_data",{1:7,12:"Body",15:[{2:37,9:2}]}))
	panel.receive(box.snapshot())
	assert(not panel.claim.disabled and panel.message.text.contains("Body") and box.letters[7][8]==1)
	assert(box.receive(367,"-125:9:7".to_utf8_buffer()).contains("đầy"))
	assert(box.receive(368,"9:7:-101".to_utf8_buffer()).contains("chưa nhận"))
	assert(box.snapshot().is_empty() and box.letters[7][13]==2)
	box.receive(367,"1:9:7".to_utf8_buffer())
	panel.receive(box.snapshot())
	assert(panel.claim.disabled and not panel.remove.disabled and not box.letters[7][15])
	assert(box.request({"action":"claim","id":7},9).is_empty())
	box.receive(368,"9:7:1".to_utf8_buffer())
	panel.receive(box.snapshot())
	assert(panel.rows.item_count==0 and panel.remove.disabled)
	preload("res://tests/mail_rows.gd").check(panel,box,Proto)
	box.clear()
	panel.free()

func check_shop():
	const Proto = preload("res://infra/network/driver/proto.gd")
	const Shop = preload("res://game/shop.gd")
	var driver = preload("res://infra/network/driver/shop.gd").new()
	var panel = preload("res://ui/shop.gd").new()
	root.add_child(panel)
	var role := {41:5}
	var tab := {1:"Store",2:25,3:[{1:33,2:3141,12:9,13:-1}],5:75}
	driver.receive(50032,Proto.encode("shop_tab",tab),role)
	var items := {"3141":{"Name":"Test","Price":11,"BindType":2,"IsEquip":true}}
	var funds := [65,89,99,108]
	var state:Dictionary = driver.snapshot()
	var view := Shop.view(state,items,funds)
	assert(view.offers[0].price==8 and view.offers[0].maximum==8)
	const Sale = preload("res://ui/sale_limit.gd")
	assert(Sale.duration(86400)=="1 ngày" and Sale.duration(7200)=="2 giờ" and Sale.duration(63)=="1:03")
	var timed:Dictionary = state.duplicate(true)
	timed.tab[7] = "2099-01-01 00:00:00"
	timed.tab[3][0][13] = 1
	timed.tab[3][0][14] = 3
	var sale:Dictionary = Shop.view(timed,items,funds).offers[0]
	assert(sale.limit==3 and sale.maximum==8 and sale.duration_ms>0)
	var ordinary:Dictionary = Shop.view(timed,items,funds,false).offers[0]
	assert(ordinary.maximum==3 and Sale.caption(ordinary,0,true)=="Tuần 3")
	sale.duration_ms = 61000
	assert(Sale.caption(sale,0,false)=="Thời gian 1:00")
	assert(Sale.caption(sale,61,false)=="Thời gian 0:00")
	assert(Sale.caption(sale,61,true)=="Thời gian 0:-1")
	panel.display(view)
	panel.select(0)
	panel.change(1)
	panel.confirm()
	assert(driver.request(panel.events[0],9)==[128,"9:33:2:25:-1"])
	for kind in 4:
		state.tab[4] = kind
		var row:Dictionary = state.tab[3][0]
		for rule in [-1,0,1,2,3]:
			row[13] = rule
			row[14] = 2
			var offer:Dictionary = Shop.view(state,items,funds).offers[0]
			assert(offer.price==(8 if kind<2 else 9))
			assert(offer.maximum==([8,11,11,12][kind] if rule in [-1,3] else 2))
	var sold := Proto.encode("g2_c_player_sell_item_to_npcshop",{1:9,2:{1:81,2:3141,9:3},3:91})
	for i in 2:
		driver.receive(129,sold,role)
	var stock := Shop.stock([{1:81,2:3141,3:-1,4:1,9:1,10:1},{1:82,2:3141,3:-1,4:0,9:1,10:0}],items,false)
	preload("res://tests/npc_counter.gd").run(panel,driver,Shop,state,items,funds,stock)
	assert(role[41]==91 and driver.current_tab()[8].size()==1)
	assert(driver.request({"action":"recover","id":81},9)==[128,"9:81:3:9999:-1"])
	driver.receive(128,"0:0:81".to_utf8_buffer(),role)
	assert(driver.current_tab()[8].size()==1)
	driver.receive(128,"1:3:81".to_utf8_buffer(),role)
	assert(not driver.current_tab()[8] and role[41]==91)
	driver.clear()
	panel.free()

func check_charts():
	const Proto = preload("res://infra/network/driver/proto.gd")
	const Charts = preload("res://infra/network/driver/boards.gd")
	var ui = preload("res://ui/event_board.gd").new()
	root.add_child(ui)
	for id in [20,21,50]:
		ui.accept(50063,{1:id,2:1})
		assert(ui.launch.visible)
		ui.launch.pressed.emit()
		assert(ui.events.pop_back().event==id)
		ui.accept(50063,{1:id,2:0})
		assert(not ui.launch.visible)
	for code in [50064,50081]:
		var rows := [{1:1,2:"Guest",5:3},{1:9,2:"Self"}]
		var packet := Proto.encode(Charts.TYPES[code],{1:rows})
		ui.accept(code,Charts.decode(code,packet))
		assert(ui.chart.list.item_count==1 and ui.chart.heading.text.contains("9"))
		assert(ui.chart.get_index()>ui.panel.get_index() and ui.chart.get_index()>ui.streak.get_index())
		assert(ui.chart.list.get_item_text(0).contains("Guest"))
	ui.accept(50081,Charts.decode(50081,Proto.encode("faction_pvp_ranking_info",{4:1,3:[{1:"A",2:"B",4:1,5:2}]})))
	assert(ui.chart.list.get_item_text(0).contains("Đài 2"))
	ui.accept(50124,Charts.decode(50124,Proto.encode("guild_war_report",{1:{1:9},2:[{1:"Guest",2:3}],3:[{1:"M",2:10,3:1}]})))
	assert(ui.chart.list.item_count==2)
	assert(Charts.decode(26,PackedByteArray())==null)
	var body := PackedByteArray()
	Proto.append_value(body,1,"team_battle_info",{2:"Team",5:7,8:1})
	ui.accept(26,Charts.decode(26,body))
	assert(ui.chart.list.get_item_text(0).contains("Team"))
	preload("res://tests/standings_rows.gd").check(ui,Proto,Charts)
	ui.reset()
	assert(not ui.chart.visible)
	ui.free()

func check_prayer():
	preload("res://tests/activity_results.gd").run(AidTransport,preload("res://tests/social_wire.gd"),preload("res://game/prayer.gd"))
	const Packet = preload("res://infra/network/driver/prayer.gd")
	var spin = preload("res://game/prayer.gd").new()
	var panel = preload("res://ui/prayer.gd").new()
	root.add_child(panel)
	assert(Packet.decode("1:2:3".to_utf8_buffer()).is_empty())
	var opening := Packet.decode("0:1_3:0:1:2".to_utf8_buffer())
	spin.apply(opening,20)
	assert(spin.target==164 and spin.selected==3)
	panel.display(opening,spin.describe(opening,[],{},{}))
	assert(panel.panel.visible and not panel.begin.disabled and panel.take.disabled)
	assert(panel.history.get_parsed_text()=="Kim - Thủy")
	for fps in [15,30,60,120]:
		for slot in range(1,6):
			var state := Packet.decode(("1:3:%d:1_2_0_0_0:1:0:1"%slot).to_utf8_buffer())
			spin.apply(state,51)
			panel.lock()
			assert(panel.begin.disabled and panel.take.disabled)
			for i in fps*40:
				spin.step(1.0/fps)
				if not spin.rolling:
					break
			assert(not spin.rolling and spin.angle()==(slot-1)*72+51)
			assert(spin.position(360-int(spin.angle()))==slot)
			panel.display(state,spin.describe(state,[],{},{}))
			assert(panel.history.get_parsed_text()=="Kim - Mộc" and not panel.take.disabled)
	var cleared := Packet.decode("2:0".to_utf8_buffer())
	spin.apply(cleared,50)
	panel.display(cleared,spin.describe(cleared,[],{},{}))
	assert(spin.target==0 and panel.begin.disabled and panel.take.disabled)
	panel.free()

func check_draw():
	preload("res://tests/prize_draw.gd").run(root,preload("res://game/prize_draw.gd"),preload("res://ui/prize_draw.gd"),preload("res://infra/network/session.gd"),preload("res://infra/network/driver/core_special_events.gd"))
	const Proto = preload("res://infra/network/driver/proto.gd")
	var model = preload("res://game/prize_draw.gd").new()
	var panel = preload("res://ui/prize_draw.gd").new()
	root.add_child(panel)
	var items := {"106":{"Name":"Example"}}
	var rows := []
	for i in 28:
		rows.append({1:106,2:i+1,3:2})
	var source := Proto.encode("g2_c_lucky_circle",{1:rows,2:0,3:[0]})
	var data = Proto.decode("g2_c_lucky_circle",source)
	assert(model.receive(data,items,3))
	panel.display(model.view(),true)
	assert(panel.begin.disabled and not panel.claim.disabled and panel.cells.size()==28)
	assert(not model.request(1,1))
	assert(model.request(2,1).action==2)
	assert(model.receive({2:0,3:[2]},items,3))
	assert(model.history[0].qty==1)
	for method in [1,2,3]:
		for target in 28:
			assert(model.request(1,method).method==method and not model.request(1,method))
			assert(model.receive({2:target,3:[1,2]},items,method+2))
			assert(not model.request(2,method))
			for i in 28*(method+2)+target:
				assert(model.step(1.0))
			assert(model.index==target and model.claim)
			assert(model.request(2,method).action==2)
			assert(model.receive({2:target,3:[2]},items,3))
			assert(model.history[-1].qty==target+1)
	panel.display(model.view())
	assert(panel.history.item_count==85 and not panel.begin.disabled)
	assert(model.receive({2:0,3:[3,0,0]},items,3) and not model.begin)
	assert(not model.receive({1:[],2:0,3:[0]},items,3))
	panel.free()

func check_rounds():
	const Packet = preload("res://infra/network/driver/rounds.gd")
	var panel = preload("res://ui/rounds.gd").new()
	root.add_child(panel)
	var items := {"106":{"Name":"Sample"}}
	assert(Packet.decode("1:106:9".to_utf8_buffer()).is_empty())
	panel.display(Packet.decode("0:106_1|106_2|106_1|888_3".to_utf8_buffer()),items)
	assert(panel.cells.size()==20 and panel.pool.size()==3)
	panel.choose(0)
	assert(panel.events.pop_front().action==0)
	panel.display(Packet.decode("1:106_1:12:1".to_utf8_buffer()),items)
	assert(not panel.pool[0] and panel.pool[2]==[106,1])
	panel.choose(3)
	assert(panel.events.is_empty())
	panel.choose(0)
	panel.choose(2)
	assert(panel.events.pop_front().action==1 and panel.events.pop_front().action==2)
	panel.display(Packet.decode("2".to_utf8_buffer()),items)
	for code in [3,4]:
		panel.choose(code)
		assert(panel.events.pop_front().action==code)
	panel.choose(-1)
	panel.confirm.dialog.accept.pressed.emit()
	assert(panel.events.pop_front().action==-1)
	panel.display(Packet.decode("-1".to_utf8_buffer()),items)
	assert(not panel.visible)
	panel.free()

func check_shells():
	preload("res://tests/shells.gd").run(root,preload("res://game/shells.gd"),preload("res://ui/shells.gd"),preload("res://infra/network/driver/shells.gd"),preload("res://infra/network/session.gd"),preload("res://infra/network/driver/core_special_events.gd"))
	const Shells = preload("res://game/shells.gd")
	const Packet = preload("res://infra/network/driver/shells.gd")
	assert(Shells.item_name({},746)=="[lb]]")
	var world := ZIPReader.new()
	assert(world.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var items:Dictionary = JSON.parse_string(world.read_file("items.json").get_string_from_utf8())
	world.close()
	assert(Shells.item_name(items,745)=="[lb]"+items["745"].Name+"]")
	assert(items["746"].Name=="Vỏ sò vàng")
	var wheel = Shells.new()
	var panel = preload("res://ui/shells.gd").new()
	root.add_child(panel)
	assert(Packet.read("1:1:2".to_utf8_buffer()).is_empty())
	var data := Packet.read("0:1:5200000000:-1:21:0:1:0:0:1".to_utf8_buffer())
	wheel.receive(data,items)
	assert(wheel.storage==5200000000 and wheel.bet==2)
	panel.display({"enabled":wheel.enabled,"stage":-1,"bet":wheel.bet,"pos":21,"owned":0,
		"storage":wheel.storage,"reward":"","history":[]},true)
	assert(panel.panel.visible and panel.selected()==2 and panel.actions[2].disabled)
	assert(not wheel.request(1,1) and wheel.request(1,10).bet==10 and not wheel.request(1,10))
	wheel.receive(Packet.read("1:1:21:2000:2:0:0:1:1:0:120:1".to_utf8_buffer()),items)
	assert(not wheel.advance(0.5) and wheel.advance(0.5) and wheel.pos==0 and not wheel.enabled[2])
	assert(wheel.advance(1.0) and wheel.pos==1 and wheel.enabled[2] and wheel.stage==0)
	var config := {"BetRates":{"Bet_10":5},"TreasurePosition":[3.0],"ExchangeSeashells":[{"Value":50}],
		"Cells":[{"Position_1":[1.0],"Position_2":[],"Position_3":[],"Type":1,"Name":"Coin","ValuesByStage":[10000]}]}
	panel.award.text = wheel.reward(config,items)
	assert(panel.award.get_parsed_text()=="Nhận được 5 Vạn Bạc khóa hoặc đổi được 5 [Vỏ sò vàng]")
	assert(wheel.stages(config,items)==["1 Vạn Coin"])
	panel.labels = wheel.stages(config,items)
	panel.current = 0
	panel.rates = config.BetRates
	panel.bets[1].button_pressed = true
	assert(panel.prizes[0].text=="1 Vạn Coin x5" and panel.borders[0].visible and not panel.prizes[1].visible)
	panel.highlight(1,true)
	assert(panel.trails[1].modulate.a==1)
	panel.highlight(2,false)
	assert(panel.highlights[1].modulate.a==0 and panel.highlights[2].modulate.a>0)
	assert(wheel.request(2,10).bet==-1 and not wheel.request(3,10))
	wheel.receive(Packet.read("2:0:0:1:1:0".to_utf8_buffer()),items)
	assert(wheel.enabled[3] and wheel.stage==0)
	wheel.receive(Packet.read("3:1:1:0:0:1:5".to_utf8_buffer()),items)
	panel.history.append_text(wheel.history[-1])
	assert(wheel.reward(config,items)=="" and panel.history.get_parsed_text()=="Đổi được 5 [Vỏ sò vàng].")
	panel.free()

func check_wallet():
	const Wallet = preload("res://game/wallet.gd")
	const Update = preload("res://infra/network/driver/updates.gd")
	var role := {1:9,7:12,41:66,32:120,40:88}
	var bag = preload("res://ui/bag.gd").new()
	var gains = preload("res://ui/gains.gd").new()
	root.add_child(bag)
	root.add_child(gains)
	for text in ["7:5:1","9:1:a","9:2147483648:5","9:1:0:8"]:
		assert(not Update.apply(138,text.to_utf8_buffer(),role,{}))
		assert(role[7]==12 and role[41]==66)
	var a := Update.apply(138,"9:10012:65".to_utf8_buffer(),role,{})
	var b := Update.apply(170,"9:120:100000088".to_utf8_buffer(),role,{})
	var output := Wallet.messages(a+b+["Kinh nghiệm +20"])
	assert(output.size()==3 and output[0].text=="Bạc +1 Vạn")
	assert(output[1].chat[3]=="<color=red>Nhận được <color=yellow>1 Ức Đồng khóa</color></color>")
	assert(not output[2].has("chat"))
	for value in output:
		gains.enqueue(value)
	gains._process(0.1)
	assert(gains.active.back().label.text==output[0].text)
	gains._process(1.6)
	assert(gains.active.back().label.text==output[1].text)
	gains.clear()
	assert(not gains.visible and not gains.queue)
	bag.wallet(Wallet.labels([role[41],role[7],role[32],role[40]]))
	assert(bag.balances[0].text=="Bạc khóa  65" and bag.balances[1].text=="Bạc  1 Vạn 12")
	assert(not Update.apply(170,"9:100:90".to_utf8_buffer(),role,{}))
	bag.free()
	gains.free()

func check_merchant():
	preload("res://tests/auto_inventory.gd").run(root,preload("res://game/field.gd"),preload("res://game/merchant.gd"),
		preload("res://infra/network/session.gd"))
	const Merchant = preload("res://game/merchant.gd")
	var sale = Merchant.new()
	var cfg := {8:true,7:true}
	var bag := []
	for i in 99:
		bag.append({1:i,3:-1,4:0})
	bag.append({1:100,3:1,4:0})
	assert(not sale.start(0,cfg,bag,55,Vector2.ZERO))
	bag.append({1:101,3:-1,4:0})
	assert(not sale.start(9999,cfg,bag,55,Vector2.ZERO))
	assert(sale.start(10000,cfg,bag,55,Vector2(2,4)))
	var item := {"IsEquip":true,"BindType":2}
	assert(not Merchant.eligible({3:0,4:0},item) and not Merchant.eligible({3:1,4:0},item))
	assert(not Merchant.eligible({3:-1,4:1},item))
	item.BindType = 3
	assert(not Merchant.eligible({3:-1,4:0},item))
	assert(Merchant.below({"StarLevel":9},5) and not Merchant.below({"StarLevel":10},5))
	# Rows 2 and 5 rate below five stars, so the sale queues them in order.
	for row in bag:
		row[2] = 106 if row[1] in [2,5] else 107
	var rated := {"106":{"IsEquip":true,"BindType":1,"Name":"A","stars":9},"107":{"IsEquip":true,"BindType":1,"Name":"B","stars":10}}
	sale.collect(bag,rated,preload("res://tests/auto_inventory.gd").Rating.new(),5,10500)
	assert(sale.pending.map(func(order): return order.sell)==[2,5])
	assert(sale.tick(10500,cfg,bag).sell==2)
	assert(not sale.tick(11499,cfg,bag))
	assert(sale.tick(11500,cfg,bag).sell==5)
	var end:Dictionary = sale.tick(12500,cfg,bag)
	assert(end.sort and not cfg[8] and end.back.point==Vector2(2,4))
	sale.stop()
	assert(not sale.active and not sale.tick(20000,cfg,bag))
	var scene = preload("res://game/field.gd").new()
	root.add_child(scene)
	scene.online = true
	scene.alive = true
	scene.map_id = 55
	scene.hero = Vector2(5,9)
	scene.markers = {"npc":[[6781,1,5,9]]}
	for row in bag:
		row[2] = 106
	cfg = {7:true,8:true,9:5}
	var state := {"auto_config":{2:cfg},"goods":bag}
	assert(scene.merchant.start(0,cfg,bag,55,scene.hero))
	var back:Dictionary = scene.quest_action(state,0)
	assert(back.has("back") and not back.sort and not cfg[8])
	scene.quest_action(state,1)
	assert(not scene.merchant.active)
	scene.free()

class AidTransport extends "res://infra/network/driver/session.gd":
	var frames := []
	func write_frame(packet:PackedByteArray) -> Error:
		frames.append(packet)
		return OK

func check_aid():
	preload("res://tests/aid.gd").run(root,preload("res://game/field.gd"),preload("res://game/spells.gd"),
		AidTransport,preload("res://infra/network/driver/proto.gd"))
	var aid = preload("res://game/aid.gd").new()
	var cast = preload("res://game/casting.gd").new()
	var state := {"group_id":-1,"role":9,"faction":5,"route":0,"now":9000,"learned":[],
		"members":{7:{"hp":49,"max_hp":100}},"vitals":{"values":[49,100,100],"limits":[100,100,100]},
		"auto_config":{1:{5:true,6:50,7:true}}}
	var people := {7:{"point":Vector2(600,0),"hp":49}}
	var skills := {}
	for id in [98,110,839,861,120,121]:
		skills[str(id)] = {"ID":id,"Type":2,"AttackRadius":600,"TargetType":{98:"ally",110:"revivable"}.get(id,"self"),
			"IsSkillNoTarget":false,"WeaponLimit":0,"FactionID":0,"SubID":0,"RawPropertiesConfig":"test"}
		state.learned.append({2:id,3:1,4:0,5:0,6:0})
	var book = preload("res://game/spells.gd").new({"skills":skills,"curves":{}})
	assert(aid.recipient(98,state,people,Vector2.ZERO)==9)
	state.group_id = 8
	assert(aid.recipient(98,state,people,Vector2.ZERO)==-1)
	people[7].point.x = 599
	state.members[7].hp = 50
	assert(aid.recipient(98,state,people,Vector2.ZERO)==-1)
	state.members[7].hp = 49
	var choice:Dictionary = aid.select(0,state,book,people,Vector2.ZERO,{},{})
	assert(choice.id==98 and choice.target==7)
	cast.selected = 60
	assert(cast.prepare(98,book,{},state,Vector2.ZERO,2,false,7).target==7 and cast.selected==60)
	assert(not aid.select(999,state,book,people,Vector2.ZERO,{},{}))
	people[7].hp = 0
	people[7].point.x = 500
	assert(not aid.select(1000,state,book,people,Vector2.ZERO,{},{}))
	people[7].point.x = 499
	assert(aid.select(2000,state,book,people,Vector2.ZERO,{},{}).id==110)
	state.faction = 1
	assert(not aid.select(9999,state,book,people,Vector2.ZERO,{},{}))
	assert(aid.select(10000,state,book,people,Vector2.ZERO,{120:true},{}).id==121)
	assert(not aid.select(20000,state,book,people,Vector2.ZERO,{120:true,121:true},{}))

func check_family():
	preload("res://tests/social_windows.gd").run(root,AidTransport,preload("res://tests/social_wire.gd"),preload("res://ui/view.gd"))
	preload("res://tests/family_ui.gd").run(root,preload("res://ui/family.gd"),preload("res://infra/network/driver/family.gd"),preload("res://infra/network/driver/proto.gd"))
	const Proto = preload("res://infra/network/driver/proto.gd")
	var family = preload("res://infra/network/driver/family.gd").new()
	var view = preload("res://ui/family.gd").new()
	root.add_child(view)
	var tips := []
	var packet := PackedByteArray()
	for size in [29,30]:
		Proto.append_value(packet,1,"family_info",{1:size,2:"Test",5:"Req",7:size})
	family.receive(50085,packet)
	view.receive(family.snapshot().merged({"member":false}))
	assert(view.rows.item_count==2 and view.message.text=="Req")
	view.apply()
	assert(view.events.is_empty() and view.popup.dialog.visible)
	view.popup.dialog.accept.pressed.emit()
	var join:Dictionary = view.events.pop_front()
	assert(family.request(join,9,0,tips)==[50083,"9:29"])
	assert(family.request(join,9,3,tips).is_empty())
	join.id = 30
	assert(family.request(join,9,0,tips).is_empty())
	join.id = 0
	assert(family.request(join,9,0,tips).is_empty())
	for title in ["","!!!","Á!"]:
		var result:Array = family.request({"action":"create","title":title},9,0,tips)
		assert(result==([50082,"9:Á!"] if title=="Á!" else []))
	assert(tips.size()==5)
	view.dismiss()
	family.request(view.events.pop_front(),9,0,tips)
	packet.clear()
	Proto.append_value(packet,1,"family_info",{1:1})
	family.receive(50085,packet)
	view.receive(family.snapshot().merged({"member":false}))
	assert(view.message.text=="")
	view.receive({"mode":"create"})
	family.receive(50082,PackedByteArray())
	view.receive(family.snapshot())
	assert(not view.panel.visible)
	view.free()

func check_roster():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var family = preload("res://infra/network/driver/family.gd").new()
	var view = preload("res://ui/family.gd").new()
	root.add_child(view)
	var tips := []
	assert(family.request({"action":"open"},9,0,tips)==[] and tips.size()==1)
	assert(family.request({"action":"open"},9,33,tips)==[50092,"33"])
	var data := {1:33,2:"Lotus",7:[{1:9,2:"Leader",4:1}],9:[{2:23,3:"Guest"}]}
	family.receive(50092,Proto.encode("family",data))
	view.receive(family.snapshot())
	assert(view.rows.item_count==1 and view.info.fields[1].text=="Leader")
	family.receive(50090,"200:23:Guest".to_utf8_buffer())
	assert(not family.pending and family.roster[9].size()==1)
	family.receive(50090,"200:23:Guest:2:0:11:100:1".to_utf8_buffer())
	assert(family.roster[9].is_empty() and view.rows.item_count==1)
	family.receive(50089,"23:2".to_utf8_buffer())
	family.receive(50087,Proto.encode("change_slogen_family",{1:33,2:"Welcome"}))
	view.receive(family.snapshot())
	assert(view.rows.item_count==2 and view.info.fields[2].text=="Guest" and view.info.slogan.text=="Welcome")
	family.receive(50084,"-1:23".to_utf8_buffer())
	assert(family.roster[7].size()==2)
	family.receive(50084,"1:23".to_utf8_buffer())
	assert(family.roster[7].size()==1)
	family.clear()
	assert(not family.roster and not family.pending)
	view.free()

func check_officers():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var family = preload("res://infra/network/driver/family.gd").new()
	var view = preload("res://ui/family.gd").new()
	root.add_child(view)
	var tips := []
	var data := {1:33,2:"Lotus",7:[{1:9,2:"Leader",4:1},{1:15,2:"Peer"}],9:[{2:23,3:"Guest"}]}
	family.receive(50092,Proto.encode("family",data))
	view.receive(family.snapshot().merged({"rank":1,"role":9}))
	var actor := {1:9,8:33,39:1}
	view.choose("requests")
	view.choose("admit")
	assert(view.events.is_empty())
	view.popup.dialog.accept.pressed.emit()
	var intent:Dictionary = view.events.pop_front()
	assert(family.manage(intent,actor,tips)==[50090,"23:1:33"])
	intent.action = "deny"
	assert(family.manage(intent,actor,tips)==[50090,"23:0:33"])
	intent.action = "quit"
	assert(not family.manage(intent,actor,tips))
	assert(view.page=="requests")
	view.cancel.pressed.emit()
	view.select(1)
	view.choose("ranks")
	view.choose("appoint",2)
	view.popup.dialog.accept.pressed.emit()
	intent = view.events.pop_front()
	assert(family.manage(intent,actor,tips)==[50089,"15:2"])
	actor[39] = 2
	assert(not family.manage(intent,actor,tips))
	intent.rank = 0
	assert(family.manage(intent,actor,tips)==[50089,"15:0"])
	intent.action = "kick"
	assert(family.manage(intent,actor,tips)==[50084,"15:33"])
	intent.id = 9
	assert(not family.manage(intent,actor,tips))
	for action in ["notice","condition"]:
		view.choose(action)
		view.title.text = ""
		view.apply()
		assert(view.events.is_empty())
		view.title.text = "Test"
		view.apply()
		var packet:Array = family.manage(view.events.pop_front(),actor,tips)
		assert(packet[0]==(50087 if action=="notice" else 50088))
		assert(Proto.decode("change_slogen_family",packet[1])=={1:33,2:"Test"})
	actor[39] = 0
	intent.id = 15
	assert(not family.manage(intent,actor,tips))
	intent.action = "quit"
	assert(family.manage(intent,actor,tips)==[50091,"9:33"])
	view.free()

func check_spell_frames():
	preload("res://tests/effect_animation.gd").run(preload("res://infra/content/effect_animation.gd"),
		preload("res://infra/content/updater.gd"),preload("res://game/actors/magic.gd"))
	const Loader = preload("res://infra/content/updater.gd")
	var digest := "a".repeat(64)
	var entry := {"sha256":digest,"url":"regions/"+digest+".zip","size":42}
	var row := {"Fly":[],"FadeOut":[null],"Explode":[entry]}
	for index in 16:
		row.Fly.append(entry.merged({"slot":index}))
	for index in 16:
		assert(Loader.spell_item(row,"Fly",index).slot==index)
		assert(Loader.spell_item(row,"Explode",index)==entry)
		assert(not Loader.spell_item(row,"FadeOut",index))
	assert(not Loader.spell_item(row,"Fly",16))
	assert(not Loader.spell_item(row,"Fly",-1))
	assert(not Loader.spell_item(row,"Unknown",0))
	row.Fly.pop_back()
	assert(not Loader.spell_item(row,"Fly",0))

func check_bursts():
	preload("res://tests/fx_pool.gd").run(preload("res://game/actors/magic.gd").new())
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	var magic = preload("res://game/actors/magic.gd").new()
	var row := {1:7,2:1,3:100,4:200,5:0.25,6:9}
	driver.active = true
	driver.ingest(packed_frame(45013,Proto.encode("g2_c_bullet_explode",row)))
	var list := PackedByteArray()
	for i in 2:
		Proto.append_value(list,1,"g2_c_bullet_explode",row)
	driver.ingest(packed_frame(45018,list))
	assert(driver.take_bursts()==[row,row,row] and not driver.take_bursts())
	driver.free()
	var points := {9:Vector2(1,2)}
	magic.burst(row,points,20,false)
	magic.burst(row,points,60,true)
	assert(not magic.running)
	for i in 2:
		magic.burst(row,points,21,false)
	assert(magic.running.size()==1)
	var job:Dictionary = magic.take()
	assert(job.phase=="Explode" and not magic.take())
	assert(not magic.advance(0.25,points))
	assert(not magic.advance(1.0,points))
	var clip := {"image":null,"frames":[1,2]}
	magic.complete(job,clip)
	assert(magic.advance(0.25,points)[0].rect==1)
	points[9] = Vector2(2,3)
	var frame:Dictionary = magic.advance(0.25,points)[0]
	assert(frame.rect==2 and frame.point==points[9])
	assert(not magic.advance(0.1,points))
	magic.clear()
	magic.complete(job,clip)
	assert(not magic.clips)

func check_flights():
	preload("res://tests/flight_playback.gd").run(preload("res://game/actors/magic.gd").new())
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	var magic = preload("res://game/actors/magic.gd").new()
	var row := {1:8,2:100,3:10,4:30,5:110,6:30,7:-1,8:100,9:2.0,10:true,11:0.25,12:9}
	driver.active = true
	driver.ingest(packed_frame(45012,Proto.encode("g2_c_create_bullet",row)))
	var list := PackedByteArray()
	Proto.append_value(list,1,"g2_c_create_bullet",row)
	driver.ingest(packed_frame(45017,list))
	assert(driver.take_flights()==[row,row])
	driver.free()
	for i in 16:
		assert(magic.direction(Vector2.RIGHT.rotated(i*PI/8))==posmod(12-i,16))
	magic.spawn(row,{},21,false)
	var job:Dictionary = magic.take()
	assert(job.direction==12)
	var clip := {"image":null,"frames":[1,2],"action":{"StartHeight":28,"LifeTime":18}}
	magic.complete(job,clip)
	assert(not magic.advance(0.25,{}))
	assert(magic.advance(0.5,{})[0].point==Vector2(10,30))
	assert(magic.advance(0.5,{})[0].point==Vector2(60,30))
	assert(magic.advance(0.1,{})[0].point==Vector2(110,30))
	assert(not magic.advance(0.1,{}))
	row[11] = 0.0
	row[7] = 9
	magic.spawn(row,{},60,false)
	assert(not magic.motion)
	var targets := {9:Vector2(110,30)}
	magic.spawn(row,targets,60,false)
	assert(magic.advance(0.25,targets)[0].point==Vector2(35,30))
	assert(not magic.advance(0.01,{}))
	row[7] = -1
	row[5] = 10
	magic.spawn(row,{},60,false)
	magic.spawn(row,{},60,false)
	assert(magic.motion.size()==1)
	magic.complete(magic.take(),clip)
	assert(magic.advance(0.5,{})[0].point==Vector2(10,48))
	assert(magic.advance(0.5,{})[0].point==Vector2(10,39))
	assert(magic.advance(0.1,{})[0].point==Vector2(10,30))
	magic.advance(0.1,{})
	var fade:Dictionary = magic.take()
	assert(fade.phase=="FadeOut")
	magic.complete(fade,{})
	assert(not magic.advance(0.1,{}) and not magic.motion)

func check_spell_sounds():
	preload("res://tests/spell_pool.gd").run(root,preload("res://infra/content/spell_players.gd"))
	var audio = preload("res://infra/content/spell_players.gd").new()
	root.add_child(audio)
	var magic = preload("res://game/actors/magic.gd").new()
	var job := {}
	var stream := AudioStreamWAV.new()
	stream.data = PackedByteArray([0,1,2,3])
	var clip := {"name":"impact","sound":stream}
	magic.cue(job,clip,0)
	audio.play(magic.sounds,60,20)
	assert(not audio.live)
	audio.play(magic.sounds,60,21)
	assert(audio.live.size()==1)
	var original = audio.live.impact
	audio.play(magic.sounds,10,60)
	assert(audio.live.impact==original and is_equal_approx(original.volume_linear,0.6))
	magic.sounds.clear()
	magic.cue(job,clip,0)
	assert(not magic.sounds)
	magic.cue(job,clip,1)
	magic.cue(job,clip,0)
	assert(magic.sounds.size()==1)
	original.finished.emit()
	assert(not audio.live)
	audio.play(magic.sounds,60,21)
	assert(audio.live.impact!=original)
	audio.clear()
	audio.free()

func check_ground_fx():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	var magic = preload("res://game/actors/magic.gd").new()
	driver.active = true
	var row := {1:71,2:100,3:11,4:28,5:60.0,6:9}
	driver.ingest(packed_frame(50012,Proto.encode("trap_role",row)))
	driver.ingest(packed_frame(50013,"71".to_utf8_buffer()))
	driver.ingest(packed_frame(50013,"71:6".to_utf8_buffer()))
	var data:Array = driver.take_flights()
	driver.free()
	assert(data.size()==2 and data[0].ground and data[1].remove==71)
	magic.spawn(data[0],{},21,false)
	assert(magic.motion.size()==1 and magic.motion[0].point==Vector2(11,28))
	magic.spawn(data[1],{},10,true)
	assert(not magic.motion)
	magic.spawn(data[0],{},21,false)
	data[0][1] = 72
	data[0].ground = false
	magic.spawn(data[0],{},21,false)
	magic.advance(5.0,{})
	assert(magic.motion.size()==1 and magic.motion[0].uid==71)
	magic.advance(24.0,{})
	assert(magic.motion.size()==1)
	magic.advance(1.0,{})
	assert(not magic.motion)

func check_quest_anchors():
	const Sprites = preload("res://game/actors/sprites.gd")
	var actors = preload("res://game/actors/sprite_index.gd").new()
	var magic = preload("res://game/actors/magic.gd").new()
	var rows := {1:{1:1,2:77,5:8620,6:3260}}
	# First poses of main, side and daily markers, including the atlas model offset.
	var poses := {11:[1,1,59,64,-31,-150],12:[1,1,64,64,-33,-150],
		67:[1,1,59,62,-30,-160],68:[1,1,64,64,-32,-160],
		56:[1,1,61,63,-30,-150],57:[1,1,64,64,-33,-155]}
	var task := 0
	for id in poses:
		task += 1
		for mark in actors.sync(rows,[{1:77,2:task}],true):
			magic.aura(mark,0,60)
		var job:Dictionary = magic.take()
		assert(job.id==id)
		magic.complete(job,{"loop":true,"ground":false,"image":null,"frames":[poses[id]]})
		var points := {}
		actors.append_points(points,{},{},{})
		var layers:Array = magic.overlays(points,false,0.01)
		assert(layers.size()==1)
		for origin in [Vector2.ZERO,Vector2(-140,60)]:
			var corner := Sprites.effect_position(layers[0],origin)
			var expected:Vector2 = origin+Vector2(8620,-3260)+Vector2(poses[id][4],poses[id][5]-20)
			assert(corner==expected,"Quest marker %d at %s, expected %s" % [id,corner,expected])
	# Independent projectiles, explosions and the half-size walking target share that offset (#251).
	var free_fx := {"point":Vector2(20,10),"rect":[0,0,64,64,-192,108]}
	assert(Sprites.effect_position(free_fx,Vector2.ZERO)==Vector2(-172,78))
	free_fx.scale = 0.5
	assert(Sprites.effect_position(free_fx,Vector2.ZERO)==Vector2(-76,34))
	# An explosion sits on the monster it hit, not beside it.
	var struck := {7:Vector2(8735,2965)}
	magic.clear()
	magic.burst({2:21,3:8731,4:2970,5:0.0,6:7},struck,60,false)
	magic.complete(magic.take(),{"loop":false,"ground":false,"image":null,"frames":[[0,0,100,60,-50,-10]]})
	var blasts:Array = magic.advance(0.01,struck)
	assert(blasts.size()==1 and Sprites.effect_position(blasts[0],Vector2.ZERO)==Vector2(8685,-2995))

func check_auras():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	var magic = preload("res://game/actors/magic.gd").new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9}
	driver.peers[7] = {1:7}
	var row := {1:7,2:101,3:140,4:1000,5:5000,6:1,7:1}
	driver.ingest(packed_frame(45015,Proto.encode("g2_c_sprite_buff",row)))
	assert(driver.take_auras().size()==1 and not driver.take_status())
	driver.free()
	var points := {7:Vector2(1,1)}
	magic.aura(row,1000,20)
	assert(not magic.auras)
	magic.aura(row,1000,21)
	var job:Dictionary = magic.take()
	assert(job.phase=="Aura" and job.id==140)
	magic.complete(job,{"loop":true,"ground":false,"image":null,"frames":[0,1]})
	assert(magic.overlays(points,false,0.6)[0].rect==0)
	assert(magic.overlays(points,false,0.1)[0].rect==1)
	magic.aura(row,1600,21)
	assert(magic.overlays(points,false,0.1)[0].rect==0)
	assert(not magic.overlays(points,true,0.95))
	assert(not magic.overlays(points,false,0.1))
	assert(magic.overlays(points,false,0.1)[0].rect==0)
	magic.aura(row,6001,30)
	assert(not magic.overlays(points,false,0.1))
	row[5] = -1
	magic.aura(row,6001,30)
	assert(magic.overlays(points,false,10).size()==1)
	row[7] = 0
	magic.aura(row,20000,10)
	assert(not magic.auras)

func check_cast_fx():
	var magic = preload("res://game/actors/magic.gd").new()
	var skill := {"CastEffectID":159,"MaleCastSound":"male","FemaleCastSound":"female"}
	magic.cast(9,skill,0,20,false)
	assert(not magic.pending)
	magic.cast(9,skill,1,21,true)
	var job:Dictionary = magic.take()
	assert(job.name=="female" and not magic.auras)
	magic.complete(job,{"name":job.name,"sound":1})
	magic.advance(0.1,{})
	assert(magic.sounds=={"female":1})
	magic.advance(0.1,{})
	assert(not magic.sounds)
	magic.cast(9,skill,0,21,false)
	magic.cast(7,skill,-1,21,false)
	assert(magic.auras.size()==2 and magic.voices=={"Cast/male":true})
	while true:
		job = magic.take()
		if not job:
			break
		if job.phase=="Aura":
			magic.complete(job,{"ground":false,"loop":false,"frames":[1],"image":null})
		else:
			magic.complete(job,{})
	var points := {9:Vector2.ZERO,7:Vector2.ONE}
	assert(magic.overlays(points,true,0.5,false).size()==2)
	assert(not magic.overlays(points,false,0.5,true))
	assert(not magic.overlays(points,false,0.1,false))
	assert(magic.overlays(points,false,0.1,false).size()==2)
	assert(magic.overlays(points,false,0.9,false).size()==2)
	assert(not magic.overlays(points,false,0.1,false))

func check_level_fx():
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9,5:10,9:100}
	for body in ["9:10:110:0","8:11:20:0","9:11:10:0:50","9:11:30:0"]:
		driver.ingest(packed_frame(141,body.to_utf8_buffer()))
	assert(driver.take_levels()==[86] and not driver.take_levels())
	driver.free()

func check_guild():
	preload("res://tests/guild_ui.gd").run(root,preload("res://ui/guild.gd"),preload("res://infra/network/driver/guild.gd"),preload("res://infra/network/driver/proto.gd"))
	const Proto = preload("res://infra/network/driver/proto.gd")
	var guild = preload("res://infra/network/driver/guild.gd").new()
	var role := {1:9,6:0,38:0}
	var tips := []
	assert(not guild.request({"action":"open"},role,tips))
	for name in ["","!!!"]:
		assert(not guild.request({"action":"create","title":name},role,tips))
	assert(guild.request({"action":"create","title":"Thử"},role,tips)==[50100,"Th?"])
	assert(guild.snapshot().close)
	assert(not guild.receive(50100,"-1:3:Test".to_utf8_buffer(),role,tips) and role[6]==0)
	assert(guild.receive(50100,"0:3:Test".to_utf8_buffer(),role,tips)==[50101,"9:3"])
	assert(role[6]==3 and role[38]==1)
	assert(not guild.request({"action":"create","title":"Test"},role,tips))
	guild.receive(50101,Proto.encode("guild_infomation",{1:3,2:"Test",8:12,12:"Leader"}),role,tips)
	var view = preload("res://ui/guild.gd").new()
	root.add_child(view)
	view.receive(guild.snapshot().merged({7:"0",9:"0",10:"0"}))
	assert(view.summary.text.contains("Leader") and view.summary.text.contains("12%"))
	view.free()

func check_membership():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var guild = preload("res://infra/network/driver/guild.gd").new()
	var view = preload("res://ui/guild_members.gd").new()
	root.add_child(view)
	var role := {1:9,6:24,38:1}
	var tips := []
	var rows := {1:[{1:33,2:"Lotus"}],2:[{1:9,2:"Me"},{1:22,2:"Other"}],3:1,4:2}
	var data := Proto.encode("guild_member_data",rows)
	guild.receive(50102,data,role,tips)
	view.display(guild.snapshot())
	assert(view.back.disabled and not view.forward.disabled)
	view.page(1)
	assert(guild.request(view.events.pop_front(),role,tips)==[50102,"9:24:2"])
	view.select(0)
	assert(not view.options.visible)
	view.select(1)
	assert(view.ranks.get_selected_id()==2)
	view.change.pressed.emit()
	view.confirm.pressed.emit()
	var intent:Dictionary = view.events.pop_front()
	assert(guild.request(intent,role,tips)==[50103,"22:2"])
	view.ask()
	assert(view.events.is_empty() and view.popup.dialog.visible)
	view.popup.dialog.accept.pressed.emit()
	assert(guild.request(view.events.pop_back(),role,tips)==[50104,"24:33"])
	assert(guild.receive(50103,"2".to_utf8_buffer(),role,tips)==[50102,"9:24:1"])
	assert(role[38]==2)
	guild.receive(50102,data,role,tips)
	assert(not guild.request(intent,role,tips))
	intent.rank = 4
	assert(guild.request(intent,role,tips)==[50103,"22:4"])
	view.display(guild.snapshot())
	view.select(1)
	view.interact("Kết bạn")
	assert(guild.request(view.events.pop_back(),role,tips)==[146,"22"])
	assert(guild.receive(50104,"1".to_utf8_buffer(),role,tips)==[50102,"9:0:1"])
	assert(not role[38] and not role[6])
	view.free()

func check_treasury():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var guild = preload("res://infra/network/driver/guild.gd").new()
	var view = preload("res://ui/guild.gd").new()
	root.add_child(view)
	var actor := {1:9,6:24,7:300,38:2,39:1}
	var tips := []
	guild.receive(50101,Proto.encode("guild_infomation",{1:24,2:"River",7:900,8:65,10:15,12:"Test"}),actor,tips)
	view.receive(guild.snapshot().merged({7:"900",9:"0",10:"15","silver":300,"family_rank":1}))
	view.edit("donate")
	view.donation.pressed.emit()
	view.numbers.dialog.edit.text = "301"
	view.numbers.dialog.edit.text_changed.emit("301")
	assert(view.numbers.dialog.edit.text=="300" and not view.events)
	view.numbers.dialog.accept.pressed.emit()
	view.submit()
	assert(not view.events and view.numbers.dialog.visible and view.numbers.dialog.title.text=="Cống hiến")
	view.numbers.dialog.accept.pressed.emit()
	assert(guild.request(view.events.pop_front(),actor,tips)==[50108,"9:24:300"])
	guild.receive(50108,"1200".to_utf8_buffer(),actor,tips)
	assert(guild.snapshot().donated==1200)
	for amount in [49,50,100,101]:
		var result:Array = guild.request({"action":"profit","value":amount},actor,tips)
		assert(result==([50113,"24:%d"%amount] if amount in [50,100] else []))
	assert(guild.info[8]==65)
	guild.receive(50113,"80".to_utf8_buffer(),actor,tips)
	assert(guild.info[8]==80)
	assert(guild.request({"action":"withdraw","value":15},actor,tips)==[50120,"15"])
	guild.receive(50120,"1".to_utf8_buffer(),actor,tips)
	assert(not guild.request({"action":"withdraw","value":1},actor,tips))
	assert(guild.request({"action":"quit","confirmed":true},actor,tips)==[50121,"24"])
	var packet:Array = guild.request({"action":"slogan","title":"Hello"},actor,tips)
	assert(packet[0]==50114)
	guild.receive(50114,packet[1],actor,tips)
	assert(guild.info[11]=="Hello")
	actor[38] = 0
	assert(not guild.request({"action":"profit","value":80},actor,tips))
	view.free()

func check_guild_vote():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var guild = preload("res://infra/network/driver/guild.gd").new()
	var view = preload("res://ui/guild_board.gd").new()
	root.add_child(view)
	var actor := {1:9,6:24}
	var tips := []
	var ballot := {1:7,2:"A",3:"B",5:[{1:5,2:"Other",5:30,9:"Guest",13:40,14:3}],6:2,7:1}
	guild.receive(50105,Proto.encode("guild_vote_info",ballot),actor,tips)
	view.display(guild.snapshot().board)
	assert(not view.vote.disabled)
	view.submit()
	var intent:Dictionary = view.events.pop_front()
	assert(guild.request(intent,actor,tips)==[50107,"9:24:5"])
	assert(guild.receive(50107,"Other".to_utf8_buffer(),actor,tips)==[50105,"9:24:1"])
	ballot[4] = "Other"
	guild.receive(50105,Proto.encode("guild_vote_info",ballot),actor,tips)
	view.display(guild.snapshot().board)
	assert(view.vote.disabled and not guild.request(intent,actor,tips))
	var shares := {1:2,2:1,3:[{1:1,4:"A",7:5.129,8:"Test",9:1}]}
	guild.receive(50115,Proto.encode("guild_share_info",shares),actor,tips)
	view.display(guild.snapshot().board)
	assert(view.rows.get_item_text(0).ends_with("5.12%"))
	view.page(1)
	assert(guild.request(view.events.pop_front(),actor,tips)==[50115,"24:2"])
	guild.receive(50106,Proto.encode("office_rank_info",{1:3,2:[{2:"Other",3:"A",4:"B"}]}),actor,tips)
	view.display(guild.snapshot().board)
	assert(view.rows.item_count==1 and not view.vote.visible)
	view.free()

func check_recruit():
	const People = preload("res://ui/people.gd")
	var guild = preload("res://infra/network/driver/guild.gd").new()
	var family := {1:9,6:0,8:33,38:0,39:1}
	var leader := {1:21,6:24,8:57,38:1,39:1}
	assert(People.guild_action([24,1,57,1],{35:0,38:33,41:1})=="recruit")
	assert(People.guild_action([24,2,57,1],{35:0,38:33,41:1})=="")
	assert(People.guild_action([0,0,33,1],{35:24,40:1})=="apply")
	assert(People.guild_action([0,0,33,2],{35:24,40:1})=="")
	var prompts := []
	guild.invitation(50116,"9:Other:33:Lotus",family,prompts)
	guild.invitation(50118,"21:Leader:24:River",leader,prompts)
	assert(not prompts)
	guild.invitation(50116,"9:Other:33:Lotus",leader,prompts)
	guild.invitation(50118,"21:Leader:24:River",family,prompts)
	assert(prompts.size()==2)
	var view = preload("res://ui/message_box.gd").new()
	root.add_child(view)
	view.present(prompts[0])
	view.reply(true)
	assert(guild.request(view.events.pop_front(),leader,[])==[50117,"1:9:33:24"])
	view.present(prompts[1])
	view.reply(false)
	assert(guild.request(view.events.pop_front(),family,[])==[50119,"0:21:24:33:9"])
	view.free()

func check_lands():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var guild = preload("res://infra/network/driver/guild.gd").new()
	var view = preload("res://ui/guild_land.gd").new()
	root.add_child(view)
	var role := {1:9,6:24,38:2}
	var request := {"action":"land"}
	assert(guild.request(request,role,[])==[50109,"24"])
	var rows := {1:2,2:[{2:1,3:"A",6:2,8:1},{2:6,3:"B",6:4}]}
	guild.receive(50109,Proto.encode("territory_info",rows),role,[])
	view.display(guild.snapshot().land)
	assert(view.castle.disabled)
	view.rows.select(1)
	view.select(1)
	view.ask()
	assert(view.events.is_empty() and view.popup.dialog.visible)
	view.popup.dialog.accept.pressed.emit()
	assert(guild.request(view.events.pop_front(),role,[])==[50110,"24:6"])
	for tax in [0,1,5,6]:
		var packet:Array = guild.request({"action":"tax","id":1,"tax":tax},role,[])
		assert(packet==([50111,"24:1:%d"%tax] if tax in [1,5] else []))
	assert(guild.receive(50111,PackedByteArray(),role,[])==[50109,"24"])
	role[38] = 0
	assert(not guild.request({"action":"tax","id":1,"tax":2},role,[]))
	guild.request({"action":"leave_land"},role,[])
	assert(not guild.receive(50110,PackedByteArray(),role,[]))
	view.free()

func check_welfare():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/welfare.gd").new()
	var panel = preload("res://ui/welfare.gd").new()
	root.add_child(panel)
	var tips := []
	for kind in [634,553]:
		panel.choose(kind)
		assert(driver.request(panel.events.pop_front(),9)==[kind,"9"])
		var page := {1:[{1:15,2:2,3:"37,2"},{1:16,2:1},{1:17,2:10}]}
		if kind==634:
			page[2] = [0,2]
		else:
			page.merge({3:true,4:3,5:65536})
		driver.receive(kind,Proto.encode("level_up_gift_config" if kind==634 else "total_day_login_series",page),3,tips)
		panel.receive(driver.snapshot(),{"37":{"Name":"Food"}})
		var first = panel.milestones.cards[0]
		assert(first.goods[0].label=="Food ×2" and not first.claim.disabled)
		assert(panel.rows[1].state==2 and panel.rows[2].state==0)
		first.claim.pressed.emit()
		var claim = panel.events.pop_front()
		assert(driver.request(claim,9)==[kind+1,"9:15"])
		driver.receive(kind+1,("-103:15" if kind==634 else "9:15:-2").to_utf8_buffer(),3,tips)
		assert(tips.pop_back() and driver.request(claim,9))
		driver.receive(kind+1,("1:15" if kind==634 else "9:15:1").to_utf8_buffer(),3,tips)
		panel.receive(driver.snapshot(),{})
		assert(first.claim.disabled and not driver.request(claim,9))
	preload("res://tests/welfare_slots.gd").check(panel,driver,Proto)
	preload("res://tests/welfare_hints.gd").check(panel,driver,Proto)
	preload("res://tests/milestones.gd").check(panel)
	preload("res://tests/welfare_tabs.gd").check(panel,preload("res://infra/network/driver/welfare_tabs.gd").new(),Proto)
	panel.free()

func check_daily():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/welfare.gd").new()
	for code in [541,543]:
		var schema := "every_day_on_line_event" if code==541 else "seven_days_login"
		var first := 300 if code==541 else 1
		var goods := [{1:37,2:5}]
		var page := {2:true,3:[{1:2,2:600,3:goods},{1:1,2:first,3:goods}]} if code==541 else {1:[{1:goods,2:14,3:first},{1:goods,2:18,3:2}],3:true}
		var claim := {"action":"claim","kind":code}
		assert(driver.request({"action":"open","kind":code},9)==[code,"9"])
		for seconds in [first,first+1]:
			page[4] = seconds
			driver.receive(code,Proto.encode(schema,page),3,[],100)
			assert(driver.snapshot(100).rows.size()==2)
			assert(driver.request(claim,9)==([] if seconds==first else [code+1,"9"]))
		driver.receive(code+1,"9:1:1:700:37,3".to_utf8_buffer(),3,[],100)
		assert(driver.snapshot(101).rolling and not driver.request(claim,9))
		assert(not driver.snapshot(7099))
		var rows:Array = driver.snapshot(7100).rows
		assert(rows[0 if code==541 else 1].state==1)
		assert(rows[1 if code==541 else 0].goods=="37,3")
		driver.clear()

func check_bonuses():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/welfare.gd").new()
	var panel = preload("res://ui/welfare.gd").new()
	root.add_child(panel)
	var tips := []
	panel.choose(637)
	assert(driver.request(panel.events.pop_front(),9)==[637,"9"])
	var gifts := {1:[{1:13,2:50,3:"37,2"},{1:9,2:100,3:"37,3"}],2:"1,0:80"}
	var data := {1:gifts,2:gifts,3:{1:[{1:37,2:3}],4:"1:0"},4:gifts}
	driver.receive(637,Proto.encode("rechage_acitivty",data),0,tips)
	panel.receive(driver.snapshot(),{"37":{"Name":"Food"}})
	assert(panel.rows.size()==7 and panel.recharge.visible)
	for i in [0,1,3,5]:
		panel.open_bonus([1,27,0,38,0,39][i])
		var button = panel.bonus_pages[panel.bonus_page].cards[0].claim
		button.pressed.emit()
		var claim:Dictionary = panel.events.pop_front()
		var activity:int = [1,27,0,38,0,39][i]
		assert(driver.request(claim,9)==[638,"9:%d:%d"%[activity,-1 if i==0 else 13]])
		driver.receive(638,("-20:%d:0"%activity).to_utf8_buffer(),0,tips)
		assert(tips.pop_back() and not driver.snapshot())
		driver.receive(638,("1:%d:"%activity+("2" if i==0 else "2,0")).to_utf8_buffer(),0,tips)
		panel.receive(driver.snapshot(),{})
		assert(button.disabled and not driver.request(claim,9))
		if i:
			assert(panel.rows[i+1].state==2)
	preload("res://tests/recharge.gd").check(panel,driver,Proto)
	panel.free()

func check_monthly():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/welfare.gd").new()
	var panel = preload("res://ui/welfare.gd").new()
	root.add_child(panel)
	var tips := []
	var data := {2:2,3:"10",4:27,5:{1:[{1:1,2:"37,2"},{1:2,2:"37,1"},{1:3,2:"37,4"}]}}
	panel.choose(850)
	assert(driver.request(panel.events.pop_front(),9)==[850,"9"])
	for owned in [false,true]:
		data[1] = owned
		driver.receive(850,Proto.encode("yue_ka_data",data),0,tips)
		panel.receive(driver.snapshot(),{})
		assert(panel.buy.visible and panel.buy.disabled==owned)
		assert(driver.request({"action":"buy","kind":850},9)==([] if owned else [811,""]))
		assert(panel.rows[0].state==2 and panel.rows[2].state==0)
		assert(panel.rows[1].state==int(owned))
	for result in [5,0]:
		panel.monthly.cells[1].box.pressed.emit()
		panel.claim.pressed.emit()
		var claim = panel.events.pop_front()
		assert(driver.request(claim,9)==[851,"9:2"])
		assert(not driver.request(claim,9))
		driver.receive(851,("9:%d"%result).to_utf8_buffer(),0,tips)
		panel.receive(driver.snapshot(),{})
		assert(panel.claim.disabled==(result==0))
	assert(tips.size()==1 and driver.monthly.state(2)==1)
	driver.monthly.data[3] = "1"
	assert(driver.monthly.state(2)==0)
	preload("res://tests/monthly.gd").check(panel)
	panel.free()

func check_school():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var identity = preload("res://infra/network/driver/identity.gd").new()
	var role := {1:9,4:1,45:3,30:"-1|101|1401|-1|-1|-1|-1|-1|-1|-1",31:"123_1"}
	for actor in [12,9]:
		var change := {1:actor,2:5,3:2}
		identity.apply(50003,Proto.encode("role_faction_changed",change),role,{},{})
		if actor!=9:
			assert(role[4]==1 and role[45]==3 and role[31]=="123_1" and role[30].contains("101"))
	assert(role[4]==5 and role[45]==2 and role[31]=="-1_0")
	assert(role[30]=="-1|-1|-1|-1|-1|-1|-1|-1|-1|-1")

func check_tokens():
	preload("res://tests/token_shop.gd").run(root,preload("res://ui/tokens.gd"),preload("res://game/shop.gd"),preload("res://infra/network/driver/shop.gd"),preload("res://infra/network/driver/proto.gd"))
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/shop.gd").new()
	var panel = preload("res://ui/tokens.gd").new()
	root.add_child(panel)
	panel.launch.pressed.emit()
	assert(driver.request(panel.events.pop_front(),9)==[50043,""])
	var offers := []
	for i in 10:
		offers.append({1:i+10,2:37,12:40+i,13:-1})
	var data := {1:[{1:"A",2:33,3:offers,4:2}],2:[{1:"B",2:44,3:offers.slice(1),4:3}],3:[{1:"test",2:"Pack",5:true,6:50}]}
	driver.receive(50043,Proto.encode("token_shop",data),{})
	var page = driver.take_catalog()
	assert(page and not driver.take_catalog())
	panel.open(preload("res://game/shop.gd").catalog(page,{"37":{"Name":"Food"}},[0,0,123,145]))
	assert(panel.tabs.text=="A" and panel.offers.item_count==9 and not panel.next.disabled)
	panel.next.pressed.emit()
	assert(panel.offers.item_count==1 and panel.offers.get_item_text(0).contains("49"))
	panel.change(2)
	assert(panel.tabs.text=="B" and panel.next.disabled and panel.offers.item_count==9)
	panel.change(3)
	assert(panel.offers.item_count==1 and panel.offers.get_item_text(0).contains("★ Pack"))
	panel.free()

func check_checkout():
	const Proto = preload("res://infra/network/driver/proto.gd")
	const Store = preload("res://game/shop.gd")
	var driver = preload("res://infra/network/driver/shop.gd").new()
	var panel = preload("res://ui/tokens.gd").new()
	root.add_child(panel)
	var data := {1:[{1:"A",2:25,3:[{1:33,2:37,12:11,13:-1}],4:2}]}
	var items := {"37":{"Name":"Food"}}
	var goods := []
	for id in range(1549,1556):
		items[str(id)] = {"Name":"Sale","ParticularType":id,"ItemValue":25}
		goods.append({1:id+10,2:id})
	driver.receive(50043,Proto.encode("token_shop",data),{})
	# The catalog is taken once; the shop keeps no copy for the host.
	var catalog:Dictionary = driver.take_catalog()
	panel.open(Store.catalog(catalog,items,[0,0,25,0],goods))
	panel.select(0)
	assert(panel.catalog.coupons.size()==5 and panel.count.max_value==2)
	panel.count.value = 3
	panel.coupon.pressed.emit()
	panel.picker.list.get_child(0).pressed.emit()
	panel.refresh()
	assert(panel.total.text.contains("16 đồng") and Store.cost(11,2,25)==16)
	panel.confirm()
	assert(driver.request(panel.events.pop_front(),9)==[128,"9:33:2:25:1560"])
	panel.select(0)
	panel.confirm()
	assert(driver.request(panel.events.pop_front(),9)==[128,"9:33:1:25:-1"])
	panel.open(Store.catalog(catalog,items,[0,0,10,0],goods))
	panel.select(0)
	panel.confirm()
	assert(panel.purchase.disabled and not panel.events)
	panel.free()

func check_packs():
	var driver = preload("res://infra/network/driver/shop.gd").new()
	var panel = preload("res://ui/tokens.gd").new()
	var dialog = preload("res://ui/message_box.gd").new()
	root.add_child(panel)
	root.add_child(dialog)
	driver.receive(50043,preload("res://infra/network/driver/proto.gd").encode("token_shop",
		{1:[],2:[],3:[{1:"pkg",2:"Demo",3:"",5:false,6:20}]}),{})
	panel.open(preload("res://game/shop.gd").catalog(driver.take_catalog(),{},[]))
	panel.change(3)
	panel.select(0)
	assert(driver.request(panel.events.pop_front(),9)==[50200,"2024:pkg"])
	assert(not driver.request({"action":"pack","id":"missing"},9))
	var prompts := []
	for packet in ["1:demo","-1","-1:demo"]:
		driver.pack_reply(packet.to_utf8_buffer(),prompts)
	assert(prompts.size()==1 and not str(prompts).contains("demo"))
	dialog.present(prompts[0])
	dialog.reply(false)
	assert(dialog.events.is_empty())
	dialog.present(prompts[0])
	dialog.reply(true)
	assert(dialog.events.pop_front()=={"op":"shop","action":"top_up"})
	panel.free()
	dialog.free()

func check_login_view():
	preload("res://tests/server_switch.gd").run(root,preload("res://infra/network/session.gd"),
		SwitchSession,preload("res://tests/social_wire.gd"))
	preload("res://tests/play_refusal.gd").run(root,preload("res://infra/network/session.gd"),SwitchSession,
		preload("res://app/client_dialog.gd"),preload("res://infra/network/driver/proto.gd"),
		preload("res://tests/server_switch.gd"),preload("res://tests/social_wire.gd"))
	preload("res://tests/role_manager.gd").run(root,preload("res://infra/network/session.gd"),CreationSession,
		preload("res://ui/account/login/form.gd"),preload("res://app/flow.gd"),preload("res://infra/network/driver/proto.gd"))
	var roles = preload("res://infra/network/session.gd").new()
	roles.driver.free()
	roles.driver = CreationSession.new()
	root.add_child(roles)
	preload("res://tests/role_gate.gd").check(roles,preload("res://infra/network/driver/proto.gd"),preload("res://app/flow.gd").new())
	roles.free()
	var form = preload("res://ui/account/login/form.gd").new()
	root.add_child(form)
	form.display("guest",[])
	form.user.text = "sample"
	form.password.text = "fixture"
	form.display("authenticating",[])
	assert(form.user.visible and form.password.visible and not form.password.editable)
	form.display("guest",[])
	assert(form.password.text=="fixture")
	for phase in ["servers","roster","entering","loading_region","playing"]:
		form.display(phase,[])
		assert(not form.user.visible and not form.password.visible)
		assert(form.password.text.is_empty() and form.user.text.is_empty())
	form.button.pressed.emit()
	assert(form.drain()==[{"op":"leave"}])
	form.display("guest",[])
	assert(form.user.visible and form.password.visible and form.password.secret)
	preload("res://tests/role_choices.gd").check(form)
	preload("res://tests/role_frame.gd").check(form)
	preload("res://tests/creation_skin.gd").check(form)
	preload("res://tests/creation_skin.gd").check_validation(form,preload("res://app/flow.gd").new(),preload("res://app/client_dialog.gd"))
	preload("res://tests/role_selection.gd").check(form,preload("res://infra/network/driver/roster.gd"))
	form.free()

func check_hotkeys():
	preload("res://tests/combat_run.gd").run(root,preload("res://game/field.gd"),preload("res://game/spells.gd"),
		preload("res://infra/network/driver/preferences.gd").defaults())
	preload("res://tests/skill_buttons.gd").integration(root,preload("res://game/field.gd"),preload("res://game/spells.gd"))
	preload("res://tests/skill_buttons.gd").run(root,preload("res://game/skill_buttons.gd"),preload("res://ui/hud/skill_bar.gd"))
	const Quick = preload("res://game/quickbar.gd")
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/session.gd").new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9,4:1,45:2,31:"-1_0"}
	var bar := [1,-1,-1,21,-1,-1,-1,-1,-1,-1]
	var skills := {}
	var learned := []
	for i in range(20,28):
		learned.append({2:i,3:0 if i==25 else 1})
		skills[str(i)] = {"ID":i,"Name":str(i),"Type":3 if i==26 else (4 if i==23 else 1),
			"FactionID":2 if i==27 else 1,"SubID":2,"IsArua":i==24,"TargetType":"enemy" if i==22 else "self"}
	var groups := Quick.choices(learned,skills,bar,20,{},1,2)
	assert(groups[0].size()==2 and groups[1].size()==2 and groups[2][0].id==24)
	var panel = preload("res://ui/hotkeys.gd").new()
	root.add_child(panel)
	panel.open({"slots":[{},{},{},{},{},{}],"groups":groups})
	assert(not panel.chooser.visible)
	panel.buttons[1].pressed.emit()
	panel.row.get_child(0).pressed.emit()
	assert(not panel.chooser.visible and panel.visible)
	var event:Dictionary = panel.events.pop_front()
	assert(event.id==22 and event.index==1)
	var save = driver.hotkeys
	save.change(Quick.assign(bar,"-1_0",1,22),driver.character,100)
	save.change(Quick.assign(bar,"-1_0",1,23),driver.character,900)
	save.change(Quick.assign(bar,"20_1",5,24),driver.character,1000)
	assert(not save.due(driver.character,1899))
	assert(save.due(driver.character,1900)==[[45002,"1|23|-1|21|-1|-1|-1|-1|-1|-1"]])
	assert(save.due(driver.character,2000)==[[45003,"24_1"]])
	save.change(Quick.assign(bar,"24_1",-1,-1),driver.character,2200)
	assert(driver.character[31]=="1_0" and save.pending.size()==2)
	driver.ingest(packed_frame(50003,Proto.encode("role_faction_changed",{1:9,2:5,3:1})))
	assert(not save.due(driver.character,3200) and driver.character[31]=="-1_0")
	panel.free()
	driver.free()

func check_toggle():
	var save = preload("res://infra/network/driver/hotkeys.gd").new()
	var role := {31:"-1_0"}
	assert(not save.toggle(role))
	save.change({"aura":"25_0"},role,100)
	assert(save.toggle(role)==[45003,"25_1"])
	assert(save.due(role,1100)==[[45003,"25_1"]])
	assert(save.toggle(role)==[45003,"25_0"])
	assert(not save.due(role,2100))

func check_skill_tree():
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var school:Dictionary = JSON.parse_string(archive.read_file("visuals.json").get_string_from_utf8()).factions["5"]
	var spell_data:Dictionary = JSON.parse_string(archive.read_file("spells.json").get_string_from_utf8())
	var catalog:Dictionary = spell_data.skills
	var symbols:Dictionary = JSON.parse_string(archive.read_file("symbols.json").get_string_from_utf8())
	archive.close()
	preload("res://tests/skill_tree.gd").run(root,preload("res://game/skill_tree.gd"),preload("res://ui/skill_tree.gd"),preload("res://game/spells.gd"),preload("res://ui/item_details.gd"),spell_data,symbols,school)
	var actual = preload("res://game/skill_tree.gd").new()
	actual.load_rows(school,2,12,4,[{2:107,3:1,6:0,7:true}],catalog,1)
	assert(actual.view().rows.is_empty())
	actual.choose(2)
	actual.adjust(0,1)
	assert(actual.order()=={"route":2,"changes":{107:1}})
	const Proto = preload("res://infra/network/driver/proto.gd")
	var tree = preload("res://game/skill_tree.gd").new()
	var panel = preload("res://ui/skill_tree.gd").new()
	root.add_child(panel)
	var skills := {}
	var rows := []
	for id in [1,2,98,107,106,96]:
		skills[str(id)] = {"Name":str(id),"RequireLevel":30 if id==98 else 10,"MaxSkillLevel":20}
		rows.append({2:id,3:1,6:2,7:id!=106})
	var faction := {"Subs":{"1":{"ID":1,"Name":"A","SkillIDs":[96,98]},"2":{"ID":2,"Name":"B","SkillIDs":[107,106,98]}}}
	tree.load_rows(faction,2,12,4,rows,skills,1)
	assert(tree.view().rows.size()==1 and not tree.view().rows[0].more)
	tree.choose(1)
	tree.adjust(0,1)
	assert(not tree.added)
	tree.choose(2)
	panel.display(tree.view())
	assert(panel.tabs.get_child_count()==3 and not panel.cells[0].more.disabled)
	for index in [0,0,0,1,2]:
		tree.adjust(index,1)
	var data = tree.order()
	assert(tree.remaining==2 and data=={"route":2,"changes":{107:2}})
	var encoded = Proto.encode("c2_g_distribute_skill_point",{1:data.route,2:data.changes})
	assert(Proto.decode("c2_g_distribute_skill_point",encoded)[2]=={107:2})
	for i in 3:
		tree.adjust(0,-1)
	assert(not tree.order() and tree.remaining==4)
	tree.load_rows(faction,0,30,1,rows,skills,1)
	tree.choose(1)
	tree.adjust(0,1)
	tree.adjust(1,1)
	assert(tree.order().changes=={96:1} and tree.remaining==0)
	panel.free()

func check_attachments():
	preload("res://tests/mail_attachments.gd").run(root,preload("res://ui/mail.gd"),preload("res://game/field.gd"),preload("res://infra/network/driver/mail.gd"),preload("res://infra/network/driver/proto.gd"))
	var field = preload("res://game/field.gd").new()
	root.add_child(field)
	var panel = preload("res://ui/mail.gd").new()
	root.add_child(panel)
	var row := {1:7,3:"A",4:"12:00",8:1,10:1,11:"Subject",12:"Body",13:0,14:12003,15:[{2:37,9:2}]}
	var state := {"selected":7,"open":true,"letters":[row]}
	var data:Dictionary = field.letter(state)
	assert(data.money.contains("1 Vạn 2003"))
	panel.receive(data)
	assert(panel.slots.get_child(0).tooltip_text=="#37 × 2")
	data.attachments[0].merge({"name":"Food","icon":[0,0,0,16,16]},true)
	panel.textures["items0"] = ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))
	panel.receive(data)
	assert(panel.slots.get_child(0).icon is AtlasTexture)
	assert(panel.slots.get_child(0).tooltip_text=="Food × 2")
	row[10] = 0
	panel.receive(field.letter(state))
	assert(panel.claim.disabled and not panel.attachments.visible and panel.slots.get_child_count()==0)
	panel.free()
	field.free()

func check_stalls():
	const Proto = preload("res://infra/network/driver/proto.gd")
	var driver = preload("res://infra/network/driver/stalls.gd").new()
	var panel = preload("res://ui/stalls.gd").new()
	root.add_child(panel)
	var tips := []
	assert(not driver.request({"action":1},9,true,tips))
	assert(tips.pop_front().contains("cưỡi"))
	assert(driver.request({"action":1},9,false,tips)==[175,"9:1:-1:"])
	driver.receive(175,"-9:9:1".to_utf8_buffer(),9,false,tips)
	assert(not driver.snapshot() and tips.pop_front().contains("10"))
	var goods := [{1:55,2:37,3:-1,4:0,9:1,10:0},{1:56,2:37,3:-1,4:0,9:3,10:1}]
	var tab := {1:7,2:9,4:"Test",5:[goods[0]],6:{55:88}}
	driver.receive(176,Proto.encode("stall_data",tab),9,false,tips)
	driver.receive(175,"1:9:1".to_utf8_buffer(),9,false,tips)
	panel.display(driver.snapshot())
	panel.name_input.text = "  Shop\t  1  "
	panel.accept.pressed.emit()
	assert(driver.request(panel.events.pop_front(),9,false,tips)==[175,"9:6:-1:Shop 1"])
	assert(driver.receive(175,"1:9:6".to_utf8_buffer(),9,false,tips)==[175,"9:2:-1:"])
	driver.receive(175,"1:9:2".to_utf8_buffer(),9,false,tips)
	panel.display(preload("res://game/shop.gd").stall(driver.snapshot(),goods,{"37":{"Name":"Food","Price":5,"IsEquip":false,"BindType":0}}))
	assert(panel.listed[0].price==88)
	panel.inventory.select(1)
	panel.price.value = 25
	assert(panel.post.disabled)
	panel.inventory.slots[0].pressed.emit()
	panel.review(panel.events.pop_front().actions[0].intent)
	panel.set_price.pressed.emit()
	panel.price.dialog.edit.text = "11"
	panel.price.dialog.accept.pressed.emit()
	assert(panel.quote.text.contains("Thuế 1") and panel.quote.text.contains("nhận 9"))
	panel.post.pressed.emit()
	assert(driver.request(panel.events.pop_front(),9,false,tips)==[175,"9:4:55:11"])
	assert(driver.request({"action":5,"id":55},9,false,tips)==[175,"9:5:55:"])
	panel.close()
	assert(driver.request(panel.events.pop_front(),9,false,tips)==[175,"9:3:-1:"])
	driver.receive(175,"1:9:3".to_utf8_buffer(),9,false,tips)
	assert(not driver.mine)
	panel.free()

func check_browse():
	const Proto = preload("res://infra/network/driver/proto.gd")
	const Shop = preload("res://game/shop.gd")
	var driver = preload("res://infra/network/driver/stalls.gd").new()
	var world := WalkableLoot.new()
	assert(Shop.approach(Vector2.ZERO,Vector2(50,0),world).open)
	assert(Shop.approach(Vector2.ZERO,Vector2(100,0),world).walk==Vector2(55,0))
	assert(Shop.approach(Vector2.ZERO,Vector2(300,0),world).has("warning"))
	var tips := []
	var intent := {"action":7,"id":11}
	assert(not driver.request(intent,9,false,tips))
	assert(driver.request(intent,9,false,tips,{11:{}})==[175,"9:7:11:"])
	var tab := {1:7,2:11,4:"Shop",5:[{1:55,2:37,3:-1,4:0,9:2,10:0}],6:{55:88}}
	driver.receive(176,Proto.encode("stall_data",tab),9,false,tips)
	driver.receive(175,"1:9:7".to_utf8_buffer(),9,false,tips)
	var panel = preload("res://ui/stalls.gd").new()
	root.add_child(panel)
	panel.display(Shop.stall(driver.snapshot(),[],{"37":{"Name":"Food","Price":1,"IsEquip":false,"BindType":0}}))
	assert(panel.browsing and panel.sale.visible and not panel.inventory.visible)
	panel.select_listing(0)
	assert(panel.events.is_empty())
	panel.confirm()
	assert(driver.request(panel.events.pop_front(),9,false,tips)==[175,"9:8:11:55"])
	driver.receive(175,"-13:9:8".to_utf8_buffer(),9,false,tips)
	assert(tips.pop_back().contains("không đủ"))
	panel.close()
	assert(not driver.request(panel.events.pop_front(),9,false,tips))
	panel.free()

func check_trade():
	var driver = preload("res://infra/network/driver/trade.gd").new()
	var peers := {93:{2:"Visitor"}}
	var prompts := []
	var tips := []
	for invalid in ["8:93:9","8:93:4:1","8:95:9:1","a:93:9:1"]:
		driver.receive(invalid,9,peers,prompts,tips)
	assert(prompts.is_empty())
	var box = preload("res://ui/message_box.gd").new()
	root.add_child(box)
	for ok in [false,true]:
		driver.receive("8:93:9:1",9,peers,prompts,tips)
		box.present(prompts.pop_front())
		assert(box.content.text.contains("Visitor"))
		box.reply(ok)
		assert(driver.request(box.events.pop_front(),9)==[172,"9:93:3:8" if ok else "9:93:2:8"])
		assert(driver.current_ticket()==(8 if ok else -1))
	driver.receive("-4:9:93:3",9,peers,prompts,tips)
	assert(driver.current_partner()==-1 and tips.pop_back().contains("quá xa"))
	driver.receive("8:9:93:3",9,peers,prompts,tips)
	assert(driver.current_partner()==93)
	driver.receive("8:93:9:4",9,peers,prompts,tips)
	assert(driver.current_partner()==-1 and driver.current_ticket()==-1)
	box.free()

func check_exchange():
	const Proto = preload("res://infra/network/driver/proto.gd")
	const Exchange = preload("res://game/exchange.gd")
	preload("res://tests/exchange.gd").run(root,preload("res://game/field.gd"),preload("res://ui/trade.gd"),preload("res://infra/network/driver/trade.gd"),Exchange,Proto)
	var game = preload("res://game/field.gd").new()
	root.add_child(game)
	var driver = preload("res://infra/network/driver/trade.gd").new()
	var peers := {93:{2:"Visitor"}}
	driver.request({"role":93,"ticket":7,"accepted":true},9)
	driver.receive("7:9:93:3",9,peers,[],[])
	var row := {1:55,2:37,3:-1,4:0,7:0,9:2,10:0,11:0}
	var panel = preload("res://ui/trade.gd").new()
	root.add_child(panel)
	game.items = {"37":{"Icon":"fruit","IconBundleDir":"bag","Name":"Food","Price":1,"IsEquip":false,"BindType":0}}
	var state := {1:6,2:93,3:9,4:{93:[row]},5:{93:119},6:{93:1}}
	driver.update(Proto.encode("exchange_data",state),9)
	assert(not driver.sheet)
	state[1] = 7
	driver.update(Proto.encode("exchange_data",state),9)
	game.capacity = 10
	game.inventory.load_role([row])
	var view = Exchange.screen(game,{"trade":driver.snapshot(9,peers),"money":10})
	assert(view.tax==11 and view.other and not view.ready)
	panel.display(view)
	assert(panel.state.theirs.slots.size()==1 and panel.finish.disabled)
	assert(not driver.request({"action":11},9))
	assert(not driver.request({"action":7,"amount":11},9,10))
	assert(driver.request({"action":7,"amount":10},9,10)==[172,"9:93:7:10"])
	var cell = panel.inventory.get_child(0)
	cell.pressed.emit()
	var add = panel.events.pop_front().actions[0].intent
	assert(driver.request(add,9)==[172,"9:93:5:55"])
	row[10] = 1
	cell.pressed.emit()
	assert(panel.events.pop_front().actions.is_empty())
	assert(driver.request({"action":9},9)==[172,"9:93:9:7"])
	assert(not driver.request({"action":9},9))
	state[6][9] = 1
	driver.update(Proto.encode("exchange_data",state),9)
	panel.display(Exchange.screen(game,{"trade":driver.snapshot(9,peers),"money":10}))
	assert(not panel.finish.disabled and panel.confirm.disabled)
	assert(driver.request({"action":11},9)==[172,"9:93:11:7"])
	assert(not driver.request({"action":11},9))
	var tips := []
	driver.receive("-11:9:93:11",9,peers,[],tips)
	assert(tips.pop_back().contains("của bạn"))
	panel.display(driver.snapshot(9,peers))
	assert(not panel.visible)
	panel.free()
	game.free()

func check_nearby():
	preload("res://tests/other_face.gd").run(root,preload("res://ui/nearby.gd"),preload("res://infra/network/driver/session.gd"),preload("res://infra/network/driver/proto.gd"))
	preload("res://tests/nearby.gd").run(root,preload("res://ui/nearby.gd"),preload("res://game/relations.gd"))
	var bonds = preload("res://game/relations.gd").new()
	assert(bonds.classify({10:3},{10:3},false,true,false)=="")
	assert(bonds.classify({6:3},{6:3},true,true,true)=="enemy")
	assert(bonds.classify({6:3,10:3},{6:3},true,false,false)=="")
	assert(bonds.classify({8:4},{8:4,10:3},true,false,false)=="")
	assert(bonds.classify({10:5,51:1},{10:5,51:2},true,false,true)=="danger")
	assert(bonds.classify({10:5,51:-1},{10:5,51:2},true,false,false)=="")
	assert(bonds.classify({10:6,37:1},{37:2},true,false,false)=="enemy")
	assert(bonds.classify({10:1},{10:2},true,false,false)=="danger")
	assert(bonds.classify({10:4},{11:2},true,false,false)=="enemy")
	var data := {"nearby":{},"members":{},"relation":{},"duel_id":-1,"hostile":{}}
	var players := {}
	for i in range(1,13):
		data.nearby[i] = {1:i,2:"Guest %d"%i,4:5,5:16,10:3,13:14-i,14:0,16:10,17:20}
		players[i] = {"point":Vector2(14-i,0)}
	data.relation[10] = 0
	for id in players:
		players[id].hp = 10
	assert(not bonds.candidate(data,players,Vector2.ZERO,true,false,false))
	data.duel_id = 4
	assert(bonds.candidate(data,players,Vector2.ZERO,true,false,false).id==4)
	assert(not bonds.candidate(data,players,Vector2.ZERO,false,false,false))
	data.duel_id = -1
	data.relation[10] = 3
	bonds.target = 1
	assert(bonds.candidate(data,players,Vector2.ZERO,true,true,false).id==1)
	assert(bonds.candidate(data,players,Vector2.ZERO,true,false,false).id==12)
	players[1].hp = 0
	assert(bonds.candidate(data,players,Vector2.ZERO,false,false,true).id==1)
	players[1].hp = 10
	var state:Dictionary = bonds.refresh(data,Vector2.ZERO,players,true,{"5":{"Name":"School"}},true)
	assert(state.near.size()==10 and state.enemies.size()==4)
	assert(state.enemies[0].id==12 and state.enemies[3].id==9)
	var panel = preload("res://ui/nearby.gd").new()
	root.add_child(panel)
	panel.show()
	panel.display(state)
	assert(panel.rows.get_child_count()==10 and panel.cells[0].school.text=="School")
	panel.enemies.get_child(0).pressed.emit()
	assert(panel.events.pop_front()=={"op":"select_peer","role":12,"enemy":true})
	panel.target.display(1,data.nearby,{},{"5":{"Name":"School"}},{},{},{},true,true)
	assert(panel.target.health.text=="10/20")
	panel.target.avatar.button_down.emit()
	panel.target.avatar.pressed.emit()
	assert(panel.events.pop_front()=={"op":"people","action":"browse","role":1})
	data.nearby.erase(1)
	state = bonds.refresh(data,Vector2.ZERO,players,true,{},false)
	assert(state.near.size()==10 and not state.enemies and 1 not in bonds.slots)
	panel.reset()
	assert(not panel.target.visible)
	panel.free()
