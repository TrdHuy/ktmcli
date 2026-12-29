extends RefCounted

# Bản giả: một map trống và một chuyến đi hai map.
const World = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

class FakeGround extends World.Ground:
	var width := 0
	var drawn := {}
	func configure(data: Dictionary, _definition: Dictionary) -> void: width = data.side
	func walkable(point: Vector2) -> bool: return point.x>=0 and point.x<width*20
	func journey(origin: Vector2, target: Vector2, _actor: Vector2) -> Dictionary:
		return {"origin":origin,"target":target,"path":[origin,target] if walkable(target) else null}
	func joystick_route(origin: Vector2, target: Vector2) -> Dictionary: return journey(origin,target,origin)
	func approach(_hero: Vector2, target: Vector2) -> Vector2: return target
	func cells() -> Array: return [PackedByteArray(),width,Vector2i.ONE*width]
	func zones() -> PackedByteArray: return PackedByteArray()
	func side() -> int: return width
	func plan(_origin: Vector2, _area: Rect2, _hero: Vector2, _dt: float) -> Array: return [1,2]
	func margin_tiles(_viewport: Rect2, _radar: Rect2) -> Array: return [2]
	func slots() -> Array: return [1,2,-1]
	func entrance(_definition: Dictionary, _spawn: Vector2, _view: Vector2, _distance: float) -> Dictionary: return {}
	func reset_window() -> void: pass
	func render(sheets: Dictionary) -> void: drawn = sheets
	func tiles() -> Dictionary: return drawn
	func positions() -> Dictionary: return {1:Rect2(),2:Rect2()}

class FakeTrip extends World.Trip:
	var links := {}
	var route := []
	var wanted := 0
	var moving := false
	func configure(table: Dictionary) -> void: links = table
	func ready() -> bool: return not links.is_empty()
	func group(name: String) -> Array: return links.get(name,[])
	func start(_goods: Array, here: int, goals: Array, npc: int) -> Dictionary:
		stop()
		if goals.is_empty():
			return {"warning":"Không tìm thấy đường đi tương ứng!"}
		route = [here,goals[0]]
		wanted = npc
		return {}
	func stop() -> void:
		route = []
		moving = false
	func active() -> bool: return not route.is_empty()
	func path() -> Array: return route
	func set_target(_point: Vector2) -> void: pass
	func transferring() -> bool: return moving
	func tick(_goods: Array, here: int, _hero: Vector2, busy: bool, _now: float) -> Dictionary:
		if busy or not active() or moving:
			return {}
		if here==route[-1]:
			var npc := wanted
			stop()
			return {"npc":npc}
		moving = true
		return {"goal":route[-1],"item":-1,"use_npc":false}
	func advanced() -> bool: return active()
	func entering(_role: int, _now: float) -> void: pass
	func entered(_here: int, _role: int, _now: float) -> void: moving = false
	func request_id(_here: int, _goal: int) -> int: return 0
	func rejected(_here: int, _reply: Dictionary, _now: float) -> void: pass
	func first_steps(_ground: World.Ground, _here: int, _hero: Vector2) -> Array: return []
	func trace() -> void: pass

class FakeWater extends World.Water:
	var data := {}
	var drawn := 0
	func open(water: Dictionary) -> void: data = water
	func close() -> void: data = {}
	func render(tiles: Dictionary, positions: Dictionary, origin: Vector2, area: Rect2, _seconds: float) -> void:
		drawn = 0
		for cell:Rect2 in data.get("cells",[]):
			var box := Rect2(origin+Vector2(cell.position.x,-cell.end.y),cell.size)
			if box.intersects(area) and tiles.keys().any(func(id): return positions[id].intersects(box)):
				drawn += 1

func run():
	var ground := FakeGround.new()
	ground.configure({"side":10},{})
	check(ground.walkable(Vector2(10,10)) and ground.journey(Vector2.ZERO,Vector2(900,0),Vector2.ZERO).path==null,"ra ngoài map thì không có đường")
	check(ground.margin_tiles(Rect2(),Rect2()).all(func(id): return id in ground.plan(Vector2.ZERO,Rect2(),Vector2.ZERO,0.0)),"ô sát màn nằm trong số ô cần có")
	ground.free()
	var trip := FakeTrip.new()
	trip.configure({"-1":[6]})
	check(trip.ready() and trip.start([],35,trip.group("khong-co"),0).has("warning") and not trip.active(),"không có nơi đến thì báo, không mở chuyến")
	check(trip.start([],35,trip.group("-1"),7).is_empty() and trip.path()==[35,6],"có đường thì mở chuyến")
	check(trip.tick([],35,Vector2.ZERO,true,0.0).is_empty(),"nhân vật đang bận thì chờ")
	check(trip.tick([],35,Vector2.ZERO,false,0.0).goal==6 and trip.transferring(),"qua cổng thì chờ server")
	trip.entered(6,1,1.0)
	check(trip.tick([],6,Vector2.ZERO,false,1.0).npc==7 and not trip.active(),"tới nơi thì gặp NPC và hết chuyến")
	var water := FakeWater.new()
	var tiles := {1:null}
	var positions := {1:Rect2(0,-100,100,100)}
	var area := Rect2(0,-100,200,100)
	water.render(tiles,positions,Vector2.ZERO,area,0.0)
	check(water.drawn==0,"chưa có dữ liệu nước thì không vẽ")
	water.open({"area":Rect2(0,0,200,100),"mask":null,"flow":null,"flow_area":Rect2(0,0,200,100),
		"cells":[Rect2(0,0,50,50),Rect2(150,0,50,50),Rect2(0,900,50,50)]})
	check(water.data.keys()==World.Water.KEYS,"bảng nước có đủ khóa")
	water.render(tiles,positions,Vector2.ZERO,area,0.0)
	check(water.drawn==1,"chỉ vẽ ô nước trong màn hình và trên ô nền đã có ảnh")
	water.close()
	water.render(tiles,positions,Vector2.ZERO,area,0.0)
	check(water.drawn==0,"rời map thì hết nước")
	water.free()
	return problems
