extends SceneTree

const MapPoints = preload("res://src/game/map_points.gd")
const Region = preload("res://src/infra/content/region.gd")

func _initialize():
	run.call_deferred()

func run():
	var game := preload("res://src/game/field.gd").new()
	var panel := preload("res://src/ui/local_map.gd").new()
	root.add_child(game)
	root.add_child(panel)
	panel.layout(Vector2(1280,720))
	# JSON numbers arrive as floats. NPCs, gathering nodes and monsters
	# can repeat a static ID in one list or share it across lists.
	var raw:Dictionary = JSON.parse_string('{"npc":[[7,"A",120,100],[7,"B",300,200]],"monster":[[7,"C",120,200],[7,"D",200,100]],"gather":[[7,"E",180,160],[7,"F",160,100]]}')
	var mask := PackedByteArray()
	mask.resize(1024)
	mask.fill(1)
	game.tables = {"maps":{"1":{"Name":"Test","Width":640,"Height":640,"ShowMiniMap":true,"HorizontalCount":1,"VerticalCount":1}}}
	game.change_region({"id":1,"bounds":[640,640,32,32],"side":32,"mask":mask,"zones":mask,"markers":raw})
	assert(not raw.has("positions_by_id"))
	game.online = true
	game.alive = true
	game.hero = Vector2(100,100)
	var positions := {"npc":Vector2(300,200),"monster":Vector2(200,100),"gather":Vector2(160,100)}
	for kind in positions:
		game.objective = {"type":kind}
		assert(game.approach_objective(7).target==Vector2i(positions[kind]))
		game.motion.cancel()
	panel.present(game.local_map())
	panel.sync_quests([{1:7,2:1}],{})
	assert(panel.quick.section.npc.get_child_count()==2)
	assert(panel.labels.filter(func(row):return row.tag=="NPC").size()==2)
	assert(panel.npc_positions=={7:Vector2(300,200)} and panel.states=={7:1})
	panel.dismiss()
	assert(panel.npc_positions.is_empty() and panel.states.is_empty())
	assert(MapPoints.positions(game.markers,"npc").size()==1)
	game.change_region({"markers":{"npc":[[8,"G",140,180]]}})
	panel.present(game.local_map())
	assert(panel.npc_positions=={8:Vector2(140,180)})
	assert(game.approach_objective(7).has("warning"))
	panel.dismiss()
	# Bản đồ Thái Hành Cổ Kính có tên bãi train kèm thẻ màu.
	game.change_region({"markers":{"monster":[[9,"<color=green>Tiêu Tất</color>",140,180],[10,"Tào An Phủ",200,180]]}})
	panel.present(game.local_map())
	var places:Array = panel.quick.section.monster.get_children()
	assert(places.map(func(button): return button.text)==["Tiêu Tất","Tào An Phủ"],str(places.map(func(button): return button.text)))
	assert(places.map(func(button): return button.tooltip_text)==["Tiêu Tất","Tào An Phủ"])
	assert(places[0].get_theme_color("font_color")==Color(0,1,0) and places[1].get_theme_color("font_color")!=Color(0,1,0))
	panel.dismiss()
	game.free()
	panel.free()
	var args := OS.get_cmdline_user_args()
	if args:
		assert(verify_regions(args[0])>0)
	print("PASS ordered map labels, task destinations, unique NPC icons and map changes")
	quit()

func verify_regions(folder:String) -> int:
	var count := 0
	var repeated := 0
	var terrain := preload("res://src/game/world/terrain.gd").new()
	for file in DirAccess.get_files_at(folder):
		if file.get_extension()!="json" or not file.get_basename().is_valid_int():
			continue
		var doc:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(file)))
		var file_path := folder.path_join(doc.grid.url.get_file())
		var data := Region.unpack(doc,file_path)
		assert(data.has("markers"))
		# The obstruction grid is padded to powers of two. Its searchable
		# rectangle and the original walkable extent are separate values.
		terrain.configure(data,{"HorizontalCount":1,"VerticalCount":1})
		var bounds:Array = doc.bounds
		var size := Vector2i((int(bounds[0])-1)/20+1,(int(bounds[1])-1)/20+1)
		assert(terrain.search_area==size and terrain.extent==Vector2i(bounds[2],bounds[3]))
		assert(terrain.side==nearest_po2(size.x) and terrain.side==nearest_po2(size.y))
		assert(not terrain.can_move(terrain.extent))
		assert(terrain.mask.size()==terrain.side*terrain.side and terrain.zones.size()==terrain.mask.size())
		var indexed := MapPoints.indexed(data.markers)
		for kind in ["npc","monster","gather"]:
			var seen := {}
			var rows:Array = data.markers[kind]
			var points := MapPoints.positions(indexed,kind)
			for index in range(rows.size()-1,-1,-1):
				var marker:Array = rows[index]
				var id := int(marker[0])
				if seen.has(id):
					repeated += 1
					continue
				seen[id] = true
				assert(points[id]==Vector2(marker[2],marker[3]))
			assert(points.size()==seen.size())
		count += 1
	terrain.free()
	print("Map indexes checked ", count, " repeated IDs ", repeated)
	return count
