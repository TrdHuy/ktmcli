extends RefCounted

static func run(light,residents):
	var zones := PackedByteArray()
	zones.resize(16)
	zones[6] = 3
	zones[9] = 2
	var shade := Vector2(39.9,40)
	var clear := Vector2(40,39.9)
	var poison := Color("149900")
	var body = light.new(100)
	body.sample(299,shade,zones,4)
	assert(body.tint(poison)==poison)
	body.sample(300,shade,zones,4)
	assert(body.tint(poison)==Color(poison,0.5))
	assert(body.tint(Color(poison,0.2))==Color(poison,0.5))
	body.concealed = true
	body.sample(499,shade,zones,4)
	assert(body.alpha==0.5)
	body.sample(500,shade,zones,4)
	assert(body.tint(poison)==Color(poison,0.25))
	body.sample(700,clear,zones,4)
	assert(body.alpha==0.5)
	body.concealed = false
	body.sample(900,clear,zones,4)
	assert(body.alpha==1.0)
	body.sample(1100,shade,zones,4)
	body.sample(1300,shade,PackedByteArray(),4)
	body.sample(1500,Vector2(80,0),zones,4)
	assert(body.alpha==0.5)
	var npc := [4,13,"Guide",39,40,2,false]
	var node := [5,14,"Herb",40,39,0,false,true]
	var area := [6,15,"Area",39,40,0,false,true]
	var monster := [7,16,"Tiger",39,40,0,true]
	residents.replace([npc,node,monster],0)
	residents.sample(150,zones,4)
	residents.replace([npc,node,area,monster],190)
	residents.sample(200,zones,4)
	assert(residents.tint(4).a==0.5 and residents.tint(5)==Color.WHITE and residents.tint(6)==Color.WHITE)
	assert(not residents.active.has(7))
	residents.sample(390,zones,4)
	assert(residents.tint(6).a==0.5)
	residents.replace([[4,22,"Other",39,40,0,false]],410)
	assert(residents.tint(4)==Color.WHITE and not residents.active.has(6))
	residents.replace([],500)
	assert(residents.active.is_empty())
	print("PASS actor concealment, odd terrain cells, 200 ms cadence, tint composition and reuse")

static func packets(root,driver,codec,field):
	root.add_child(field)
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9}
	driver.peers[10] = {}
	driver.population.monsters[11] = {1:11,6:39,7:40,8:0,9:100,11:70,13:10}
	driver.population.residents[12] = {1:12}
	field.terrain.grid.side = 4
	field.terrain.grid.zones.resize(16)
	field.terrain.grid.zones[6] = 3
	field.update_player({"peer":10,"spawn":Vector2(20,20),"direction":0,"name":"Guest","sex":0,"hp":100,"speed":10})
	for enabled in [true,false]:
		for id in [9,10,11,12,999]:
			var message:Dictionary = {1:id,2:1} if enabled else {1:id}
			var payload:PackedByteArray = codec.encode("g2_c_sprite_invisible_state_changed",message)
			var packet := PackedByteArray()
			packet.resize(6)
			packet.encode_u32(0,payload.size()+2)
			packet.encode_u16(4,45023)
			packet.append_array(payload)
			driver.ingest(packet)
		var events:Array = driver.take_motion()
		assert(events.size()==4)
		field.apply_motion(events)
		field.creature_step({"monsters":driver.population.monsters,"steering":events},0.0)
		assert(field.conditions.opacity.concealed==enabled)
		assert(field.players[10].conditions.opacity.concealed==enabled)
		var unit:Dictionary = field.creatures[11]
		assert(unit.conditions.opacity.concealed==enabled)
		unit.conditions.opacity.next_sample = 0
		field.creature_step({"monsters":driver.population.monsters,"steering":[]},0.0)
		assert(unit.tint.a==(0.25 if enabled else 0.5))
		field.resident_opacity.replace([[12,103,"NPC",39,40,0,false]],Time.get_ticks_msec())
		field.resident_opacity.sample(Time.get_ticks_msec()+250,field.terrain.grid.zones,4)
		assert(field.resident_opacity.active[12].opacity.concealed==enabled)
	driver.free()
	field.free()
	print("PASS 45023 dispatch, unknown target, omitted zero and terrain blend")
