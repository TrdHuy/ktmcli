extends RefCounted

static func run(root,transport,wire,crowd_type,header_type,looks):
	var driver = transport.new()
	driver.active = true
	driver.map_id = 55
	driver.character = {1:9}
	driver.role_id = 9
	var pop = driver.population
	var point = wire.frame(50039,driver.Proto.encode("grow_point_object",{1:7,2:31,3:"Tea",4:10,5:20}))
	var area = wire.frame(50050,driver.Proto.encode("dynamic_area",{1:7,2:30,3:40,4:31,5:"Fire"}))
	var npc = wire.frame(408,driver.Proto.encode("npcrole",{1:7,2:31,3:"A",4:"B",5:50,6:60}))
	var remove_point = wire.frame(50040,"7:55")
	var remove_area = wire.frame(50051,"7:55")
	driver.ingest(point+area+point+area+npc)
	for frame in range(1,5):
		pop.advance_objects(frame)
	assert(not pop.points and not pop.zones and pop.drain().units.size()==1)
	pop.advance_objects(5)
	pop.advance_objects(5)
	assert(pop.points[7][4]==10 and pop.zones[7][2]==30)
	assert(pop.plants.pending.size()==1 and pop.areas.pending.size()==1)
	var crowd = crowd_type.new()
	crowd.reset(true,{})
	fill(crowd,looks,pop.drain())
	var plant := 0x7F400007
	var effect := 0x7F410007
	assert(looks.active.size()==3 and looks.active.has(7))
	var old_plant = looks.active[plant].opacity
	var old_effect = looks.active[effect].opacity
	var old_point = pop.points[7]
	var old_area = pop.zones[7]
	var entries = crowd.visible(Rect2(0,0,100,100),Vector2(0,100))
	assert(entries.size()==3 and entries[1].pos==Vector2(10,80) and entries[2].pos==Vector2(30,60))
	assert(entries[1].key=="31/0/normalstand1" and entries[2].key==entries[1].key)
	var header = header_type.new()
	root.add_child(header)
	var state := {"trial":{"actors":0},"focus":Vector2(40,20),"zoom":1.0,"display":[0,0,0,0,0,0,0,1]}
	for now in [0,100]:
		header.update_rows(state,entries,{},{},pop.residents,{},{},1,now,pop.zones)
	assert(header.rows.size()==3 and header.rows[0].title=="B")
	assert(header.rows[1].name=="Tea" and header.rows[1].color==Color("8fff2e"))
	assert(header.rows[2].name=="Fire" and header.rows[2].color==Color("1aff05"))
	for row in header.rows.slice(1):
		assert(row.title=="" and not row.bar and not row.icon)
	header.free()
	print("PASS independent gathering and area slots, same-ID NPC, headers, distinct scene identities")
	driver.ingest(wire.frame(50040,"7:56")+wire.frame(50051,"7:56"))
	assert(not pop.drain() and pop.plants.pending.size()==1 and pop.areas.pending.size()==1)
	pop.advance_objects(10)
	fill(crowd,looks,pop.drain())
	assert(not is_same(pop.points[7],old_point) and not is_same(pop.zones[7],old_area))
	assert(not is_same(old_plant,looks.active[plant].opacity))
	assert(not is_same(old_effect,looks.active[effect].opacity))
	assert(not pop.plants.pending and not pop.areas.pending)
	pop.advance_objects(20000000)
	assert(pop.points.has(7) and pop.zones.has(7) and not pop.drain())
	driver.ingest(point+point+area+area+remove_point)
	assert(not pop.points and not pop.plants.pending and pop.areas.pending.size()==2)
	driver.ingest(remove_area)
	pop.advance_objects(20000005)
	fill(crowd,looks,pop.drain())
	assert(not pop.zones and not pop.areas.pending and looks.active.keys()==[7])
	driver.ingest(point+area+remove_point+remove_area)
	pop.advance_objects(20000010)
	assert(not pop.drain() and not pop.points and not pop.zones)
	driver.ingest(point+area)
	pop.clear()
	pop.advance_objects(20000015)
	assert(not pop.drain() and not pop.points and not pop.zones)
	driver.free()
	print("PASS replacement, scoped removal, queued duplicates, no client expiry, transfer reset")

# Như field.gd: mỗi danh sách mới đi vào cả đám đông và bảng ẩn hiện.
static func fill(crowd,looks,population:Dictionary):
	crowd.replace(population)
	if population.has("units"):
		looks.replace(population.units,Time.get_ticks_msec())
	crowd.looks = looks.looks()
