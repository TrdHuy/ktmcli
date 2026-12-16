extends SceneTree

const Travel = preload("res://game/world/travel.gd")
const Gates = preload("res://game/gates.gd")
const Itinerary = preload("res://game/world/itinerary.gd")
const Inventory = preload("res://game/inventory.gd")

func _initialize():
	await process_frame
	var mode := str(ProjectSettings.get_setting("ktmcore/travel","script"))
	assert(mode in ["native","compare","script"])
	check_gates(mode)
	check_route(mode)
	if "--catalog" in OS.get_cmdline_user_args():
		check_catalog()
	print("PASS travel ",mode)
	quit()

func check_gates(mode:String):
	var gates := Gates.new()
	assert((gates.core!=null)==(mode!="script"))
	var maps := {"2":{"Level":"20"},"3":{"Level":1}}
	var rows := [[11,"unknown",0,0,4,91,0,0,100],[12,"entry",100,100,2,92,45,90,50]]
	var point := Vector2(149.9,100)
	assert(gates.poll(1.99,point,19,rows,maps).is_empty())
	assert(gates.poll(0.02,point,19,rows,maps).has("warning"))
	assert(gates.poll(2,point,19,rows,maps).is_empty())
	rows.append([13,"other",100,100,3,93,21,42,50])
	assert(gates.poll(2,point,19,rows,maps).key==93)
	assert(gates.poll(2,Vector2(150,100),19,rows,maps).is_empty())
	assert(gates.poll(2,point,19,rows,maps).has("warning"))
	assert(gates.poll(2,point,20,rows,maps)=={"key":92,"map":2,"x":45,"y":90,"distance":49.0,"radius":50.0})
	assert(gates.mismatches==0)

func check_route(mode:String):
	var data:Dictionary = JSON.parse_string('{"items":{},"common":[[1,2,60,80,0,0,100]]}')
	var decoded := Travel.new(data)
	var raw := decoded.edge(1,2,Vector2.ZERO)
	assert(is_same(raw,data.common[0]) and typeof(raw[0])==TYPE_FLOAT)
	var graph := Travel.new({"items":{"22":[0],"23":[0]},
		"sets":[[[1,3,-1,-1,0,0,1]]],"common":[[1,2,120,80,0,0,100],
		[1,2,60,80,0,0,100],[1,2,60,80,7,9,100],[2,3,60,80,0,0,10]]})
	assert((graph.core!=null)==(mode!="script"))
	var hero := Vector2(60,80)
	assert(graph.edge(1,2,hero)==[1,2,60,80,0,0,100])
	assert(graph.edge(1,2,Vector2(90,80))[2]==120)
	assert(graph.edge(1,4,hero).is_empty())
	assert(graph.find(22,1,[3])==[1,3] and graph.selected==22)
	assert(graph.find(23,1,[3])==[1,3] and graph.selected==23)
	assert(graph.find(31,1,[4])==null and graph.current==null and graph.selected==-1)
	var route := Itinerary.new()
	var bag := Inventory.new()
	assert(route.start(graph,[],1,[3],700).is_empty())
	assert(route.tick(graph,bag,1,Vector2.ZERO,false,0).walk==hero)
	assert(route.tick(graph,bag,1,hero,false,1).is_empty())
	var first := route.request_id(1,2)
	route.rejected(1,{"id":first+1,"goal":2},2)
	assert(route.deadline==7)
	assert(route.tick(graph,bag,1,hero,false,7).step==hero)
	assert(route.tick(graph,bag,1,hero,false,13).has("warning") and route.path.is_empty())
	bag.entries = [{2:22,9:1}]
	route.start(graph,bag.entries,1,[3],700)
	assert(route.tick(graph,bag,1,hero,false,14)=={"goal":3,"item":22,"use_npc":false})
	route.start(graph,bag.entries,1,[3],700)
	bag.entries.clear()
	assert(route.tick(graph,bag,1,hero,false,15).has("warning") and route.path==[1,2,3])
	route.entering(16)
	route.entered(17)
	assert(route.tick(graph,bag,2,Vector2(20,80),false,18)=={"goal":3,"item":-1,"use_npc":true})
	assert(graph.mismatches==0)
	if mode=="native":
		assert(graph.prepared.is_empty() and graph.network==null)

func check_catalog():
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var data:Dictionary = JSON.parse_string(archive.read_file("travel.json").get_string_from_utf8())
	archive.close()
	var graph := Travel.new(data)
	var count := 0
	for item in ["-1"]+data.items.keys():
		var links:Array = data.common.duplicate() if item=="-1" else []
		for index in data.items.get(item,[]):
			links.append_array(data.sets[int(index)])
		graph.prepare(int(item))
		for row in links:
			var hero := Vector2(row[2],row[3])
			var edge := graph.edge(row[0],row[1],hero)
			assert(not edge.is_empty() and edge[6]<=row[6])
			for offset in [10,11,40,41]:
				var point:Vector2 = hero+Vector2.RIGHT*offset
				assert(graph.next_action(edge,point)==Travel.action(edge,point))
			count += 1
		for group in data.groups.values():
			graph.find(int(item),1,group.maps)
	assert(count>0 and graph.mismatches==0)
	print("PASS travel catalog links=",count)
