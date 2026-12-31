extends SceneTree

# Khung nhìn không ra ngoài map ở mọi mép, và những thứ tính theo chỗ nhân vật đứng vẫn khớp khi camera bị giữ lại.
const Scene = preload("parts/client_scene.gd")
const Layers = preload("res://src/game/world/map_layers.gd")
const Radar = preload("res://src/game/radar.gd")
const MAP := Vector2(7080,4920)
const FLIP := Vector2(1,-1)

func _initialize():
	verify.call_deferred()

func definition(size:Vector2) -> Dictionary:
	return {"Name":"Thử","Width":int(size.x),"Height":int(size.y),"PartWidth":2048,"PartHeight":2048,
		"HorizontalCount":ceili(size.x/2048),"VerticalCount":ceili(size.y/2048),"ShowMiniMap":true}

# Map toàn ô đi được.
func enter(game,size:Vector2):
	var side := 512
	var cells := PackedByteArray()
	cells.resize(side*side)
	cells.fill(1)
	game.map_id = 5
	game.tables = {"maps":{"5":definition(size)}}
	game.terrain.configure({"side":side,"bounds":[int(size.x),int(size.y),int(size.x/20),int(size.y/20)],"mask":cells,"zones":cells},
		definition(size))

func stand(game,point:Vector2,distance:int) -> Array:
	game.display[2] = distance
	game.hero = point
	game.camera.reset()
	return game.advance(0.0,{"actors":0},0.0)

func to_screen(game,point:Vector2) -> Vector2:
	return game.to_global(game.state.origin+point*FLIP)

func to_map(game,screen:Vector2) -> Vector2:
	return (game.to_local(screen)-game.state.origin)*FLIP

func verify():
	var scene := Scene.new()
	root.add_child(scene)
	var game = scene.field
	game.online = true
	game.alive = true
	game.local_actor = 1
	game.clips = {"MeleeWNormalStand":{"period":100,"count":8}}
	enter(game,MAP)
	# 16:10, 21:9, Fold mở. Cỡ sau khi kéo giãn như project.godot.
	for view in [Vector2i(1280,800),Vector2i(1680,720),Vector2i(1280,1153)]:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.size = view
		assert(game.get_viewport_rect().size==Vector2(view))
		for distance in [150,300,450]:
			edges(game,Vector2(view),distance)
	root.size = Vector2i(1680,720)
	still(game)
	tap(game)
	shake(game)
	attached(game)
	small(game)
	padding()
	scene.free()
	print("PASS camera stays inside the map, taps, targets, headers, tiles and radar follow the shifted hero")
	quit()

func edges(game,view:Vector2,distance:int):
	var zoom := 300.0/distance
	for point in [Vector2(5,5),Vector2(5,2400),Vector2(805,1095),Vector2(3000,5),Vector2(7075,4915),Vector2(6270,3025),
			Vector2(2150,4545),Vector2(7075,5),Vector2(5,4915),Vector2(3500,2500)]:
		var ids := stand(game,point,distance)
		var low := to_map(game,Vector2(0,view.y))
		var high := to_map(game,Vector2(view.x,0))
		assert(low.x>=-0.01 and low.y>=-0.01 and high.x<=MAP.x+0.01 and high.y<=MAP.y+0.01,"%s %s %s: %s %s"%[view,distance,point,low,high])
		assert(((high-low)-view/zoom).length()<0.01)
		# Nhân vật vẽ ở focus, đúng chỗ của nó trên map và còn trong màn hình.
		assert(game.to_global(game.state.focus).distance_to(to_screen(game,point))<0.01)
		assert(Rect2(Vector2.ZERO,view).has_point(to_screen(game,point)))
		# Đủ ô nền cho cả khung nhìn, và lúc sắp vào map đã xin đúng các ô đó.
		for corner in [low,high,Vector2(low.x,high.y),Vector2(high.x,low.y)]:
			var cell := Vector2i((corner.clamp(Vector2.ONE,MAP-Vector2.ONE)/2048).floor())
			assert(ids.has(cell.y*4+cell.x+1))
		var plan := Layers.entrance(definition(MAP),point,view,distance)
		var needed := ids.duplicate()
		needed.sort()
		plan.visible.sort()
		assert(plan.visible==needed,"%s %s %s"%[plan.visible,needed,point])
	# Xa mép thì nhân vật vẫn ở chỗ cũ.
	stand(game,Vector2(3500,2500),distance)
	assert(game.state.focus==(view/2+Vector2(0,44)).round())

# Đi dọc mép: map đứng yên, chỉ nhân vật di chuyển.
func still(game):
	stand(game,Vector2(40,2400),450)
	var corner := to_screen(game,Vector2.ZERO)
	for i in 20:
		game.hero += Vector2(7,0)
		game.advance(0.016,{"actors":0},0.0)
		assert(absf(to_screen(game,Vector2.ZERO).x-corner.x)<0.01)
	assert(absf(corner.x)<0.01)

# Chạm thật xuống đất, qua đúng đường nhận chạm của game.
func tap(game):
	for row in [[Vector2(105,105),Vector2(505,405)],[Vector2(6975,4815),Vector2(6575,4315)]]:
		for distance in [300,450]:
			stand(game,row[0],distance)
			var screen := to_screen(game,row[1])
			# Nếu camera không bị giữ thì điểm này nằm chỗ khác trên màn hình.
			var centred:Vector2 = game.state.anchor+(row[1]-row[0])*FLIP*game.state.zoom
			assert(screen.distance_to(centred)>100)
			game.ground.reset()
			game.ground.last = -100000
			var event := InputEventScreenTouch.new()
			event.position = screen
			event.pressed = true
			game.ground.observe(event)
			game.press_ground(event,1000)
			assert(game.ground.pending.size()==1)
			var move:Dictionary = game.check_ground(game.ground.pending[0].due,false)
			assert(Vector2i(move.target)/20==Vector2i(row[1])/20,"%s %s"%[move,row[1]])
			game.motion.cancel()
			game.motion.packet = {}

# Bị bạo kích (KiemTheMobile#430): cả phép chiếu lệch vài px, không gọi thêm ô map, chạm xuống đất vẫn ra đúng tọa độ, hết rung thì về y như cũ.
func shake(game):
	for point in [Vector2(3500,2500),Vector2(2048,2048),Vector2(2800,2470),Vector2(105,105)]:
		for distance in [300,450]:
			var ids := stand(game,point,distance)
			ids.sort()
			var before := [game.position,game.state.origin,game.state.focus,game.state.viewport,game.state.area]
			var spare:Array = game.state.margin_tiles
			var finger := Vector2(700,300)
			var aim:Vector2 = touched(game,finger)
			var moved := 0.0
			for age in [0,30,60,100]:
				game.own_hits.struck_kind = game.own_hits.CRIT
				game.own_hits.struck_at = Time.get_ticks_msec()-age
				var shaken := stand(game,point,distance)
				shaken.sort()
				assert(shaken==ids and game.state.margin_tiles==spare,"rung không gọi thêm ô map")
				moved = maxf(moved,(game.state.focus-before[2]).length())
				assert((game.state.focus-before[2]).length()<=0.006*game.get_viewport_rect().size.x)
				assert(game.to_global(game.state.focus).distance_to(to_screen(game,point))<0.01,"cảnh, người và nhãn lệch như nhau")
				assert(touched(game,finger).distance_to(aim)<0.01,"chạm lúc rung: %s %s"%[touched(game,finger),aim])
			assert(moved>4 or point==Vector2(105,105))
			game.own_hits.struck_at = Time.get_ticks_msec()-200
			stand(game,point,distance)
			assert(before==[game.position,game.state.origin,game.state.focus,game.state.viewport,game.state.area] and game.sway==Vector2.ZERO)
			game.own_hits.clear()

func touched(game,screen:Vector2) -> Vector2:
	game.ground.reset()
	game.ground.last = -100000
	var event := InputEventScreenTouch.new()
	event.position = screen
	event.pressed = true
	game.ground.observe(event)
	game.press_ground(event,1000)
	assert(not game.check_ground(game.ground.pending[0].due,false).has("warning"))
	var target:Vector2 = game.motion.marker
	game.motion.cancel()
	game.motion.packet = {}
	return target

# Người khác, tên trên đầu, chữ sát thương và bản đồ nhỏ.
func attached(game):
	var here := Vector2(105,105)
	var other := Vector2(305,205)
	stand(game,here,450)
	game.players[9] = {"point":other,"hp":1}
	game.state.players = [{"id":9,"pos":game.state.origin+other*FLIP}]
	var at := to_screen(game,other)
	assert(game.role_at(at-Vector2(0,30))==9)
	var labels = preload("res://src/ui/hit_labels.gd").new()
	labels.anchor = game.state.focus
	labels.zoom = game.state.zoom
	assert(labels.project(game.state.origin+other*FLIP).distance_to(at)<0.01)
	labels.free()
	var radar := Radar.project({"trial":{"actors":0},"focus":game.state.focus,"hero":here,"players":game.state.players},
		{"phase":"playing","npc_states":null,"residents":{},"gather_points":{},"monsters":{},"nearby":{},"bot_headers":{}},
		[[1,"Cổng",other.x,other.y]],true,false)
	# Bản đồ nhỏ lấy nhân vật làm tâm: ô nền quanh focus là đúng chỗ nhân vật đứng.
	var gate = radar.rows.filter(func(row): return row.key=="p1")[0]
	assert(gate.offset==(other-here)*FLIP)
	assert((radar.focus-game.state.origin).distance_to(here*FLIP)<0.01)
	game.players.clear()
	game.state.players = []

# Map nhỏ hơn khung nhìn thì nằm giữa, mỗi chiều tính riêng.
func small(game):
	enter(game,Vector2(1800,1200))
	for point in [Vector2(5,5),Vector2(1795,1195)]:
		stand(game,point,450)
		var low := to_screen(game,Vector2.ZERO)
		var high := to_screen(game,Vector2(1800,1200))
		assert(absf(low.x+high.x-1680)<0.02 and low.x>0)
		assert(low.y>=719.99 and high.y<=0.01)
	# Chưa có cỡ map thì camera như cũ.
	game.tables.maps["5"].erase("Width")
	stand(game,Vector2(5,5),300)
	assert(game.state.focus==game.state.anchor)

func padding():
	var layers := Layers.new()
	layers.configure(definition(MAP))
	assert(layers.share(1)==Vector2.ONE)
	assert(layers.share(4).is_equal_approx(Vector2(936.0/2048,1)))
	assert(layers.share(12).is_equal_approx(Vector2(936.0/2048,824.0/2048)))
