# Bản đồ, đường đi, vùng, thu thập, nhặt đồ và lửa trại.
extends "parts/suite.gd"

func cases() -> Array[Callable]:
	return [check_gathering,
		check_local_map,
		check_drops,
		check_zones,
		check_camp,
		check_loot,
		check_itinerary]

func pack_cases() -> Array[Callable]:
	return [check_world_map]

func check_itinerary():
	var route = preload("res://src/game/world/itinerary.gd").new()
	var graph = preload("res://src/game/world/travel.gd").new({"items":{"22":[0]},
		"sets":[[[1,3,-1,-1,0,0,1]]],"common":[[1,2,60,80,0,0,100],[2,3,60,80,0,0,10]]})
	var bag = preload("res://src/game/inventory.gd").new()
	var point := Vector2(60,80)
	assert(route.start(graph,[],1,[3],700).is_empty())
	assert(route.tick(graph,bag.entries,1,Vector2.ZERO,false,0).walk==point)
	assert(route.tick(graph,bag.entries,1,point,false,1).is_empty())
	var first:int = route.request_id(1,2)
	assert(first>0 and route.request_id(1,3)==0)
	route.start(graph,[],1,[3],700)
	route.tick(graph,bag.entries,1,point,false,2)
	route.rejected(1,{"id":first,"goal":2},2)
	assert(route.deadline==8)
	route.rejected(1,{"id":route.request_id(1,2),"goal":2},2)
	assert(route.tick(graph,bag.entries,1,point,false,4).step==point)
	assert(route.tick(graph,bag.entries,1,point,false,10).has("warning") and route.path.is_empty())
	route.start(graph,[],1,[3],700)
	route.entering(11)
	route.entered(12)
	assert(route.tick(graph,bag.entries,2,point,false,12.8).is_empty())
	assert(route.tick(graph,bag.entries,2,point,false,13)=={"goal":3,"item":-1,"use_npc":true})
	assert(route.tick(graph,bag.entries,2,point,false,24).is_empty())
	assert(route.tick(graph,bag.entries,2,point,false,25).has("warning"))
	bag.entries = [{2:22,9:1}]
	route.start(graph,bag.entries,1,[3],700)
	assert(route.tick(graph,bag.entries,1,point,false,26)=={"goal":3,"item":22,"use_npc":false})
	route.entering(27)
	route.entered(28)
	assert(route.tick(graph,bag.entries,3,point,false,29)=={"npc":700})
	assert(route.tick(graph,bag.entries,3,point,false,30).is_empty())
	route.start(graph,bag.entries,1,[3],700)
	bag.entries.clear()
	assert(route.tick(graph,bag.entries,1,point,false,31).has("warning") and route.path==[1,2,3])
	route.entering(32)
	assert(route.tick(graph,bag.entries,1,point,false,44).has("warning"))
	route.start(graph,[],1,[3],0)
	route.target = Vector2(188,299)
	assert(route.tick(graph,bag.entries,3,point,false,45)=={"destination":Vector2(188,299)})
	assert(route.target==Vector2.INF)
	route.start(graph,[],1,[3],0)
	route.target = point
	route.stop()
	assert(route.target==Vector2.INF)
	print("PASS travel timeouts, stale and matching portal responses, item loss and entry")

func check_local_map():
	var panel = preload("res://src/ui/local_map.gd").new()
	root.add_child(panel)
	panel.layout(Vector2(1280,720))
	var token:int = panel.present({"id":55,"name":"Field","points":{},"world":Vector2(8300,6800),"hero":Vector2(2881,2288)})
	panel.receive(token,ImageTexture.create_from_image(Image.create(1800,1475,false,Image.FORMAT_RGBA8)))
	var point:Vector2 = panel.unproject(Vector2(615,659)/1.5)
	assert(point.distance_to(Vector2(3000,2290))<10)
	assert(panel.project(point).distance_to(Vector2(615,659)/1.5)<0.01)
	var net = preload("res://src/infra/network/driver.gd").new()
	const Codec = preload("res://src/infra/network/proto.gd")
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

func check_world_map():
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var tables:Dictionary = JSON.parse_string(archive.read_file("tables.json").get_string_from_utf8())
	archive.close()
	var ui = preload("res://src/ui/world_map.gd").new()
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
	var net = preload("res://src/infra/network/driver.gd").new()
	const Codec = preload("res://src/infra/network/proto.gd")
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

func check_zones():
	const Codec = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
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

func check_gathering():
	preload("res://tests/field_objects.gd").run(root,AidTransport,preload("res://tests/social_wire.gd"),preload("res://src/game/stage/crowd.gd"),preload("res://src/ui/monster_headers.gd"),
		preload("res://src/game/resident_opacity.gd").new())
	var driver = preload("res://src/infra/network/driver.gd").new()
	var proto = preload("res://src/infra/network/proto.gd")
	var gather = preload("res://src/game/gathering.gd").new()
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

func check_loot():
	preload("res://tests/drop_queue.gd").run(preload("res://src/infra/network/session.gd"),preload("res://tests/social_wire.gd"),preload("res://src/game/loot.gd"))
	const Codec = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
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
	var loot = preload("res://src/game/loot.gd").new()
	var land := WalkableLoot.new()
	var hero := Vector2(100,100)
	var options:Dictionary = preload("res://src/infra/network/preferences.gd").defaults()[2]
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

func check_camp():
	var camp = preload("res://src/game/camp.gd").new()
	var conf := preload("res://src/infra/network/preferences.gd").defaults()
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
	preload("res://tests/fire_camp.gd").run(root,preload("res://src/game/field.gd"),conf,AidTransport,
		preload("res://src/infra/network/proto.gd"),preload("res://src/infra/network/session.gd"))
	print("PASS invitation cap, wine buff, nearby wood and exclusion until restart")

func check_drops():
	preload("res://tests/pickup.gd").run(preload("res://src/game/loot.gd").new())
	preload("res://tests/drop_motion.gd").run(preload("res://src/game/loot.gd").new())
	preload("res://tests/drop_labels.gd").run(preload("res://src/game/loot.gd").new(),preload("res://src/game/rating.gd").new())
