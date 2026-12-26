extends SceneTree

const Terrain = preload("res://src/game/world/terrain.gd")
const LocalMap = preload("res://src/ui/local_map.gd")
const Field = preload("res://src/game/field.gd")

func _init():
	call_deferred("verify")

func verify():
	var terrain = Terrain.new()
	root.add_child(terrain)
	var definition := {"PartWidth":101,"PartHeight":51,"HorizontalCount":18,"VerticalCount":12}
	var region := {"side":4,"bounds":[1800,600,90,30],"mask":PackedByteArray(),"zones":PackedByteArray()}
	terrain.configure(region,definition)
	var origin := Vector2(15,700)
	var area := Rect2(origin-Vector2(0,612),Vector2(1818,612))
	var ids:Array = terrain.plan(origin,area)
	assert(ids.size()==216 and ids.back()==216)
	assert(terrain.positions[1]==Rect2(15,649,101,51))
	assert(terrain.positions[216].end.x==area.end.x)
	# A large viewport exposes the full dynamic layer window.
	var first := Vector2(910,310)
	ids = terrain.plan(origin,area,first)
	assert(terrain.layers.window==Rect2i(4,3,10,6) and ids.size()==60)
	assert(ids.front()==59 and ids.back()==158)
	assert(terrain.plan(origin,area,Vector2(1213,310),0.49)==ids)
	assert(terrain.plan(origin,area,Vector2(1213,310),0.01).front()==62)
	# Same layer, past the half-tile, must not slide the window again.
	assert(terrain.plan(origin,area,Vector2(1280,310),0.5).front()==62)
	assert(terrain.plan(origin,area,Vector2.ZERO,0.5).size()==24)
	assert(terrain.layers.window==Rect2i(0,0,6,4))
	assert(terrain.layers.layer(Vector2i(-1,0))==-1)
	assert(terrain.layers.layer(Vector2i(18,11))==-1)
	assert(terrain.plan(origin,Rect2(15,649,101,51),Vector2.ZERO,0.01)==[1])
	# A position correction outside the old window cannot expose a blank frame.
	var corrected := Vector2(1718,562)
	assert(terrain.plan(origin,Rect2(1732,88,101,51),corrected,0.01)==[216])
	assert(terrain.layers.slots.has(216) and terrain.layers.slots.size()==60)
	terrain.configure(region,{"HorizontalCount":9,"VerticalCount":6,"PartWidth":2048,"PartHeight":2048})
	assert(terrain.positions.is_empty() and terrain.layers.previous==0)
	assert(terrain.plan(Vector2.ZERO,Rect2(0,-2048,2048,2048),Vector2.ZERO)==[1])
	var view := Rect2(1024,-1024,1023,512)
	assert(terrain.plan(Vector2.ZERO,view.grow(120),Vector2.ZERO)==[1,2])
	assert(terrain.margin_tiles(view,view)==[2])
	assert(terrain.margin_tiles(view,view.grow(1)).is_empty())
	assert(terrain.margin_tiles(view.grow(1),view).is_empty())
	terrain.free()
	var game = Field.new()
	root.add_child(game)
	game.map_id = 7
	game.tables = {"maps":{"7":{"Width":1800,"Height":600,"Name":"A","ShowMiniMap":false}}}
	game.online = true
	assert(game.local_map().has("warning"))
	game.tables.maps["7"].ShowMiniMap = true
	game.hero = Vector2(450,150)
	var panel = LocalMap.new()
	root.add_child(panel)
	panel.present(game.local_map())
	panel.bounds = Rect2(10,70,600,200)
	assert(panel.project(panel.hero)==Vector2(160,220))
	assert(panel.project(Vector2(1800,600))==Vector2(610,70))
	assert(panel.unproject(panel.project(Vector2(102,502))).distance_to(Vector2(102,502))<0.001)
	panel.follow(7,Vector2.ZERO,false)
	panel.follow(8,Vector2.ZERO,true)
	assert(panel.hero==game.hero)
	panel.follow(7,Vector2(900,300),true)
	assert(panel.project(panel.hero)==panel.bounds.get_center())
	panel.free()
	game.free()
	print("PASS map layers and navigation")
	quit()
