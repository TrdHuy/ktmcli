extends SceneTree

const Registry = preload("res://src/game/actors/scene_objects.gd")
const Index = preload("res://src/game/actors/sprite_index.gd")
const Kind = Registry.Kind

func _initialize():
	verify.call_deferred()

func verify():
	check_queries()
	check_picks()
	check_packet_order()
	check_npc_tie()
	check_identity()
	check_bound()
	check_frames()
	print("PASS scene object groups and frame schedule")
	quit()

func check_identity():
	var manager := Registry.new()
	var player := {"name":"actor","point":Vector2.ONE}
	var monster := {"name":"actor"}
	var players := {2:player}
	var monsters := {2:monster}
	manager.bind_sprites(players,monsters,{})
	manager.add(Kind.BOT,2,{"name":"bot"})
	manager.add(Kind.DROP,2,{"name":"drop"})
	assert(is_same(manager.find(2),player))
	players.erase(2)
	assert(is_same(manager.find(2),monster))
	manager.remove(Kind.MONSTER,2)
	assert(manager.find(2).name=="drop" and manager.find(2,true).is_empty())
	assert(manager.entries(Kind.DROP).size()==1 and manager.entries(41).is_empty())
	assert(manager.entries()==[{"name":"drop"},{"name":"bot"}])
	manager.clear()
	assert(manager.entries().is_empty() and manager.find(2).is_empty())
	var index := Index.new()
	index.residents[3] = monster
	assert(is_same(index.find(3,{3:player},{}),player))
	assert(is_same(index.find(3,{},{}),monster))
	index.clear()
	assert(index.find(3,{},{}).is_empty())

func check_frames():
	var manager := Registry.new()
	for group in Kind.values():
		for i in 9:
			manager.add(group,i,{"id":i})
		var expected := [2,6,6,6,6,0,0,0,2,6]
		assert(manager.frame(group).size()==expected[group])
	manager.remove(Kind.MONSTER,6)
	manager.add(Kind.MONSTER,7,{"id":17})
	manager.add(Kind.MONSTER,9,{"id":9})
	assert(manager.frame(Kind.MONSTER)==[{"id":17},{"id":8}])
	assert(manager.frame(Kind.MONSTER).size()==4)
	# An in-flight pass skips the removed ID. The next pass uses its
	# vacated dictionary slot, even though the replacement key is new.
	assert(manager.frame(Kind.MONSTER)==[{"id":4},{"id":5},{"id":9},{"id":17},{"id":8}])
	manager.remove(Kind.MONSTER,1)
	manager.remove(Kind.MONSTER,3)
	manager.add(Kind.MONSTER,23,{"id":23})
	manager.add(Kind.MONSTER,21,{"id":21})
	var ids := manager.entries(Kind.MONSTER).map(func(row):return row.id)
	assert(ids==[0,21,2,23,4,5,9,17,8])
	for batch in [[0],[21,2,23,4,5,9],[17,8]]:
		assert(manager.frame(Kind.MONSTER).map(func(row):return row.id)==batch)
	assert(manager.frame(Kind.DROP)==[{"id":2},{"id":3}])
	manager.clear()
	assert(manager.frame(Kind.DROP).is_empty())
	# A singleton group yields before the next pass after two renders.
	var solo := Registry.new()
	solo.add(Kind.LEADER,3,{"id":3})
	for count in [1,1,0,1,1,0]:
		assert(solo.frame(Kind.LEADER).size()==count)

func check_bound():
	var rows := {2:{"id":2},3:{"id":3},4:{"id":4}}
	var manager := Registry.new()
	manager.bind_sprites(rows,{},{})
	var before := manager.entries(Kind.PLAYER)
	rows.erase(3)
	rows[9] = {"id":9}
	assert(manager.frame(Kind.PLAYER)==[rows[2],rows[9],rows[4]])
	assert(before[1].id==3)
	manager.remove(Kind.PLAYER,4)
	manager.remove(Kind.PLAYER,2)
	manager.add(Kind.PLAYER,10,{"id":10})
	assert(manager.entries()==[rows[10],rows[9]])
	manager.clear()
	assert(not rows and not manager.entries())
	rows[5] = {"id":5}
	assert(manager.entries()==[rows[5]])

func check_npc_tie():
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	var dialog = preload("res://src/game/npc_shortcut.gd").new()
	game.online = true
	game.alive = true
	game.frozen = false
	game.hero = Vector2(100,100)
	var residents := {10:{1:10,2:100,3:"Old",5:50,6:100},20:{1:20,2:200,3:"Other",5:50,6:100}}
	game.display_queue.sync_npcs(residents,{})
	residents.erase(10)
	residents[30] = {1:30,2:300,3:"New",5:150,6:100}
	game.display_queue.sync_npcs(residents,{Index.NPC_BASE+10:100})
	game.sprites.crowd.units = [[20,200,"Other",50,100,0,false],[30,300,"New",150,100,0,false]]
	dialog.step(game,0,0,true)
	assert(dialog.target=={"id":30,"name":"New"})
	game.free()

func check_queries():
	const Family = Registry.Family
	var scene := Registry.new()
	scene.add(Kind.DROP,5,{"name":"same","id":5})
	scene.add(Kind.BOT,5,{"name":"same","id":6})
	scene.add(Kind.PORTAL,7,{"name":"same","id":7})
	scene.add(Kind.NPC,2,{"name":"old","id":2})
	scene.add(Kind.NPC,3,{"name":"same","id":3})
	scene.remove(Kind.NPC,2)
	scene.add(Kind.NPC,4,{"name":"same","id":4})
	var rows := scene.find_objects(Family.OBJECT).filter(func(row):return row.name=="same")
	assert(rows.map(func(row):return row.id)==[4,3,7,5,6])
	assert(scene.find_objects(Family.SPRITE).map(func(row):return row.id)==[4,3,6])
	assert(scene.find_objects(Family.GOODS)==[scene.find(5)])
	assert(scene.find_objects(Family.TELEPORT)==[scene.find(7)])
	scene.remove(Kind.NPC,4)
	assert(rows.front().id==4)
	# Generic queries skip a whole group whose first live slot is null.
	scene.bind_sprites({8:null,9:{"id":9}},{},{})
	assert(scene.find_objects().front().id==9)
	assert(scene.find_objects(Family.OBJECT).front().id==7)
	assert(not scene.find(8))

func check_picks():
	var packs := preload("res://src/infra/network/driver/drop_queue.gd").new()
	var loot := preload("res://src/game/loot.gd").new()
	var points := {}
	var slots := Registry.Slots.new()
	for i in [1,2,3]:
		if i==3:
			packs.remove(1)
			points.erase(1)
		points[i] = {1:i,2:20016,4:10,5:0}
		slots.sync(points)
		packs.enqueue({2:i,3:10,4:0,5:106})
		packs.advance(i*5,100,0)
	assert(packs.live.keys()==[2,3] and packs.slots==[3,2])
	var options := {1:true,2:20,10:true}
	assert(loot.nearest(0,Vector2.ZERO,packs.live,{},[],options,true,true,packs.slots)==3)
	var camp := preload("res://src/game/camp.gd").new()
	assert(camp.choose(0,Vector2.ZERO,points,slots.ids)==3)
	var quest := preload("res://src/game/gathering.gd").new()
	quest.begin_quest(0)
	assert(quest.tick(500,20016,Vector2.ZERO,points,false,null,slots.ids)=={"collect":3})
	var session := {"nearby":{2:{34:-1},3:{34:-1},4:{34:-1}},"auto_config":{1:{14:true},3:{8:false}},"group_id":1,"group_size":2}
	assert(camp.support(0,session,{},slots.ids).invite==[3,2])

func check_packet_order():
	const Pop = preload("res://src/infra/network/driver/population.gd")
	const Codec = preload("res://src/infra/network/driver/proto.gd")
	var pop := Pop.new()
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	for id in [10,20,30]:
		pop.receive(408,Codec.encode("npcrole",{1:id,2:1}),1)
		pop.receive(50039,Codec.encode("grow_point_object",{1:id,2:20016}),1)
		pop.advance_objects(id)
	game.apply_motion([],{"population":pop.drain(),"gather_points":pop.points})
	game.display_queue.sync_npcs(pop.residents,{})
	for id in [30,10]:
		for cmd in [409,50040]:
			pop.receive(cmd,(str(id)+":1").to_utf8_buffer(),1)
	pop.receive(408,Codec.encode("npcrole",{1:40,2:1}),1)
	pop.receive(50039,Codec.encode("grow_point_object",{1:40,2:20016}),1)
	pop.advance_objects(40)
	game.apply_motion([],{"population":pop.drain(),"gather_points":pop.points})
	game.display_queue.sync_npcs(pop.residents,{})
	assert(game.display_queue.npcs.ids==[40,20,null])
	assert(game.display_queue.gathering.ids==[40,20,null])
	assert(not pop.drain())
	game.free()
