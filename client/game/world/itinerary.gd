extends RefCounted

const Travel = preload("res://game/world/travel.gd")
var path := []
var npc := 0
var target := Vector2.INF
var attempt := 0
var portal := []
var retried := false
var deadline := 0.0
var poll := 0.0
var waiting_map := -1
var loading := false

func stop():
	path = []
	npc = 0
	target = Vector2.INF
	portal = []
	waiting_map = -1
	loading = false
	poll = 0.0

func fail(message:String) -> Dictionary:
	stop()
	return {"warning":message}

func start(graph:RefCounted,goods:Array,here:int,goals:Array,wanted:int) -> Dictionary:
	stop()
	var item := -1
	for row in goods:
		if graph.definitions.items.has(str(row[2])):
			item = row[2]
			break
	var route = graph.find(item,here,goals)
	if route==null or route.is_empty():
		return fail("Không tìm thấy đường đi tương ứng!")
	path = route
	npc = wanted
	return {}

# Look ahead without advancing the route, starting a timer or sending a move.
func entry_path(graph:RefCounted,terrain,here:int,hero:Vector2) -> Array:
	var index := path.find(here)
	if index<0 or index==path.size()-1:
		return []
	var link:Array = graph.edge(here,path[index+1],hero)
	if not link or Travel.action(link,hero)!=Travel.Action.WALK or not terrain.walkable(hero):
		return []
	var route:Dictionary = terrain.journey(hero,Vector2(link[2],link[3]),hero)
	return route.path if route.path else []

func entering(now:float):
	if path.is_empty():
		return
	portal = []
	loading = true
	deadline = now+12

func entered(now:float):
	if not loading:
		return
	loading = false
	waiting_map = -1
	poll = now+1

func request_id(here:int,goal:int) -> int:
	if not portal.is_empty() and portal[0]==here and portal[1]==goal:
		return attempt
	return 0

func rejected(here:int,data:Dictionary,now:float):
	if not data.is_empty() and data.id!=0 and data.id==request_id(here,data.goal) and not retried:
		deadline = minf(deadline,now+2)

func tick(graph:RefCounted,inventory:RefCounted,here:int,hero:Vector2,busy:bool,now:float) -> Dictionary:
	if path.is_empty():
		return {}
	if loading:
		return {} if now<deadline else fail("Máy chủ chưa xác nhận vào bản đồ. Hãy thử lại!")
	if waiting_map==here:
		return {} if now<deadline else fail("Không thể chuyển bản đồ khi tự tìm đường. Hãy thử lại!")
	if busy or now<poll:
		return {}
	poll = now+1
	var index := path.find(here)
	if index<0:
		return fail("Tuyến tự tìm đường không còn phù hợp. Hãy thử lại!")
	if index==path.size()-1:
		var result := {"npc":npc} if target==Vector2.INF else {"destination":target}
		stop()
		return result
	if graph.selected!=-1 and inventory.count(graph.selected)<=0:
		var route = graph.find(-1,here,[path.back()])
		if route==null:
			return fail("Không tìm thấy đường đi, hãy thử lại!")
		path = route
		portal = []
		return {"warning":"Không có truyền tống phù hoặc đã hết hạn sử dụng, chuyển qua tìm đường thường!"}
	var link:Array = graph.edge(here,path[index+1],hero)
	if link.is_empty():
		return fail("Không tìm thấy đường đi, hãy thử lại!")
	var target := Vector2(link[2],link[3])
	if portal==link and Travel.wait_action(now,deadline,retried)!=Travel.Action.WAIT:
		if retried:
			return fail("Chưa qua được cổng dịch chuyển. Hãy thử lại!")
		retried = true
		deadline = now+6
		if hero.distance_to(target)<=10:
			return {"step":target}
		return {"walk":target}
	match Travel.action(link,hero):
		Travel.Action.WALK:
			return {"walk":target}
		Travel.Action.WAIT:
			if portal!=link:
				portal = link
				attempt = (attempt+1)&0xffffffff
				if not attempt:
					attempt = 1
				retried = false
				deadline = now+6
			return {}
		_:
			waiting_map = here
			deadline = now+12
			return {"goal":int(link[1]),"item":-1 if link[6]==10 else graph.selected,"use_npc":link[6]==10}
