extends RefCounted

const Travel = preload("travel.gd")
var path := []
var bag := KtmBagIndex.new()
var npc := 0
var target := Vector2.INF
var attempt := 0
var portal := []
var retried := false
var deadline := 0.0
var poll := 0.0
var waiting_map := -1
var loading := false
var entry_role := 0
var entry_deadline := 0.0
var transfer_deadline := 0.0
var advancing := false
var diagnostics := false
var route_id := 0
var sequence := 0
var region := -1
var leader := Vector2.ZERO

func trace(event:String,now:float):
	if not diagnostics:
		return
	sequence += 1
	var pending := "%d->%d"%[portal[0],portal[1]] if portal else "none"
	print("[KTM119] map=%d portal seq=%d t=%.3f auto=%s route=%d destination=%d pending=%s attempt=%d retried=%s deadline=%.3f entering=%s waiting=%s leader=%d,%d"%[
		region,sequence,now,event,route_id,path.back() if path else -1,pending,attempt if portal else 0,retried,deadline,loading,waiting_map>=0,leader.x,leader.y])

func clear_portal(now:float):
	if portal:
		trace("wait_cleared",now)
	portal = []
	retried = false
	deadline = 0.0

func stop():
	var now := Time.get_ticks_msec()/1000.0 if diagnostics else 0.0
	if diagnostics and path:
		trace("route_stop",now)
	clear_portal(now)
	path = []
	npc = 0
	target = Vector2.INF
	entry_role = 0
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
	route_id += 1
	region = here
	path = route
	npc = wanted
	return {}

# Look ahead without advancing the route, starting a timer or sending a move.
func entry_path(graph:RefCounted,terrain,here:int,hero:Vector2) -> Array:
	var index := path.find(here)
	if index<0 or index==path.size()-1:
		return []
	var link:Array = graph.edge(here,path[index+1],hero)
	if not link or graph.next_action(link,hero)!=Travel.Action.WALK or not terrain.walkable(hero):
		return []
	var route:Dictionary = terrain.journey(hero,Vector2(link[2],link[3]),hero)
	return route.path if route.path else []

func entering(now:float,role:=0):
	if path.is_empty():
		return
	trace("entry_begin",now)
	clear_portal(now)
	loading = true
	entry_role = role
	entry_deadline = now+12

func entered(now:float,role:=0):
	if not loading or entry_role!=role:
		return
	loading = false
	poll = now+1
	trace("entry_confirm",now)

func request_id(here:int,goal:int) -> int:
	if not portal.is_empty() and portal[0]==here and portal[1]==goal:
		return attempt
	return 0

func rejected(here:int,data:Dictionary,now:float):
	if not data.is_empty() and data.id!=0 and data.id==request_id(here,data.goal) and not retried:
		deadline = minf(deadline,now+2)
		trace("rejection_applied",now)

func tick(graph:RefCounted,goods:Array,here:int,hero:Vector2,busy:bool,now:float) -> Dictionary:
	advancing = false
	if path.is_empty():
		return {}
	region = here
	leader = hero
	if loading:
		if now<entry_deadline:
			return {}
		trace("entry_timeout",now)
		return fail("Máy chủ chưa xác nhận vào bản đồ. Hãy thử lại!")
	if now<poll:
		return {}
	if waiting_map==here:
		if now<transfer_deadline:
			return {}
		trace("transfer_timeout",now)
		return fail("Không thể chuyển bản đồ khi tự tìm đường. Hãy thử lại!")
	waiting_map = -1
	if busy:
		return {}
	poll = now+1
	advancing = true
	var index := path.find(here)
	if index<0:
		return fail("Tuyến tự tìm đường không còn phù hợp. Hãy thử lại!")
	if index==path.size()-1:
		var result := {"npc":npc} if target==Vector2.INF else {"destination":target}
		stop()
		return result
	if graph.selected!=-1 and not bag.has_item(goods,graph.selected):
		var route = graph.find(-1,here,[path.back()])
		if route==null:
			return fail("Không tìm thấy đường đi, hãy thử lại!")
		clear_portal(now)
		route_id += 1
		path = route
		return {"warning":"Không có truyền tống phù hoặc đã hết hạn sử dụng, chuyển qua tìm đường thường!"}
	var link:Array = graph.edge(here,path[index+1],hero)
	if link.is_empty():
		return fail("Không tìm thấy đường đi, hãy thử lại!")
	var target := Vector2(link[2],link[3])
	if portal==link and graph.retry_action(now,deadline,retried)!=Travel.Action.WAIT:
		if retried:
			trace("wait_timeout",now)
			return fail("Chưa qua được cổng dịch chuyển. Hãy thử lại!")
		retried = true
		deadline = now+6
		trace("wait_retry",now)
		if hero.distance_to(target)<=10:
			return {"step":target}
		return {"walk":target}
	match graph.next_action(link,hero):
		Travel.Action.WALK:
			if diagnostics:
				trace("follow_edge from=%d to=%d target=%d,%d"%[here,link[1],target.x,target.y],now)
			return {"walk":target}
		Travel.Action.WAIT:
			if portal!=link:
				portal = link
				attempt = (attempt+1)&0xffffffff
				if not attempt:
					attempt = 1
				retried = false
				deadline = now+6
				trace("wait_begin",now)
			return {}
		_:
			waiting_map = here
			transfer_deadline = now+12
			return {"goal":int(link[1]),"item":-1 if link[6]==10 else graph.selected,"use_npc":link[6]==10}
