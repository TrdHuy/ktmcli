extends RefCounted

static func step(driver,game,dt:=0.0):
	var pop = driver.population
	var snapshot := {"population":driver.drain_population(),"residents":pop.residents,"npc_states":[{1:81,2:1}],
		"monsters":pop.stage.live,"steering":driver.take_motion(),"rate":23,"pending_monsters":pop.stage.pending}
	game.creature_step(snapshot,dt)
	return snapshot.population

static func run(root,transport,wire,field):
	var driver = transport.new()
	driver.character = driver.Proto.initial("role_data")
	driver.role_id = 9
	driver.character[1] = 9
	driver.active = true
	driver.map_id = 55
	var pop = driver.population
	var game = field.new()
	root.add_child(game)
	var npc := {1:15,2:81,3:"A",5:60,6:90,8:3,9:true}
	var unit := {1:15,2:"Lynx",6:30,7:90,8:1,9:100,10:100,11:22,13:10}
	var first = wire.frame(122,driver.Proto.encode("monster_data",unit))
	var second = wire.frame(122,driver.Proto.encode("monster_data",unit.merged({1:18},true)))
	driver.ingest(first+second+wire.frame(408,driver.Proto.encode("npcrole",npc)))
	for frame in range(1,5):
		driver.advance_monsters(frame)
	assert(pop.monsters.size()==2 and pop.stage.pending.size()==2 and not driver.frames)
	assert(step(driver,game).units==[[15,81,"A",60,90,3,false]])
	var idx = game.sprite_index
	var key:int = idx.NPC_BASE+15
	assert(idx.by_resource(81)==[key] and idx.marks[key]==11)
	assert(not game.creatures and game.magic.auras.has(Vector2i(key,11)))
	driver.advance_monsters(5)
	driver.advance_monsters(5)
	assert(driver.frames.size()==1 and wire.sent(driver)==[211,"9:15"])
	assert(step(driver,game).units[1]==[15,22,"Lynx",30,90,1,true])
	assert(game.creatures.keys()==[15] and pop.stage.pending.size()==1)
	driver.ingest(wire.frame(409,"15:56")+wire.frame(127,"18:55"))
	driver.advance_monsters(10)
	step(driver,game)
	assert(not driver.frames and not pop.stage.pending and idx.marks.has(key))
	driver.ingest(wire.frame(409,"15:55"))
	step(driver,game)
	assert(not idx.marks and not idx.residents and not game.magic.auras.has(Vector2i(key,11)))
	assert(game.creatures.has(15))
	print("PASS NPC immediate spawn, quest mark, map-scoped removal, FIFO and cancelled monster")
	var ready := {1:15,2:60,3:90,4:4,5:3,6:"60_90|160_90",7:200,8:210,9:42}
	driver.ingest(wire.frame(211,driver.Proto.encode("load_already_data",ready)))
	step(driver,game,0.2)
	assert(game.creatures[15].point==Vector2(60,90) and game.creatures[15].motion.path==[Vector2(160,90)])
	assert(pop.monsters[15][12]!=42)
	ready[5] = 1
	driver.ingest(wire.frame(211,driver.Proto.encode("load_already_data",ready)))
	step(driver,game)
	assert(not game.creatures[15].motion.path and game.creatures[15].motion.facing==4)
	var original = game.creatures[15]
	driver.ingest(first)
	driver.advance_monsters(15)
	assert(wire.sent(driver)==[211,"9:15"])
	step(driver,game)
	assert(not is_same(original,game.creatures[15]) and game.creatures[15].point==Vector2(30,90))
	ready[5] = 2
	ready.erase(6)
	driver.ingest(wire.frame(211,driver.Proto.encode("load_already_data",ready)))
	var move:Dictionary = driver.take_motion()[0]
	assert(move.walk and move.to==Vector2(200,210) and not move.nodes)
	ready[5] = 10
	var death = wire.frame(211,driver.Proto.encode("load_already_data",ready))
	driver.ingest(death)
	step(driver,game)
	assert(game.fallen[15].point==Vector2(60,90) and not game.creatures and pop.monsters[15][9]==100)
	driver.ingest(wire.frame(127,"15:55")+death+second)
	step(driver,game)
	assert(not pop.stage.live and not game.fallen and pop.stage.pending.size()==1)
	pop.clear()
	driver.advance_monsters(20)
	assert(not pop.stage.pending and not driver.frames)
	print("PASS 211 position, path, heading, refresh, death, departure and map reset")
	driver.ingest(first+wire.frame(127,"15:55")+first)
	driver.advance_monsters(25)
	assert(not driver.frames and not pop.stage.live)
	driver.advance_monsters(30)
	assert(wire.sent(driver)==[211,"9:15"] and pop.stage.live.keys()==[15])
	driver.ingest(second+wire.frame(166,driver.Proto.encode("sprite_life_change_data",{1:18,2:0,5:100})))
	driver.advance_monsters(35)
	assert(not driver.frames and not pop.stage.live.has(18))
	print("PASS reused monster ID, cancelled slot and zero HP before presentation")
	game.free()
	driver.free()
