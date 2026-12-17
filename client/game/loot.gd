extends RefCounted

const Coordinates = preload("res://game/world/coordinates.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")

const Pickup = preload("res://game/pickup.gd")
var pickup = Pickup.new()
var approach := -1
var target_row:Dictionary = {}
var blocked_until := 0
var labels := []
var selling := false
var headers := {}
const WorldClick = preload("res://game/input/world_click.gd")
var touches := {}

class Toss:
	const RISE := Vector2(0.5/3.0,0).x
	const FALL := Vector2(0.5-RISE,0).x
	var height := 70.0
	var rising := true
	var finished := false
	var elapsed := 0.0
	var wait := 0.0
	var turns := 5

	func reset():
		height = 70.0
		rising = true
		finished = false
		elapsed = 0.0
		wait = 0.0
		turns = 5

	static func single(value:float) -> float:
		return Vector2(value,0).x

	func advance(dt:float):
		if turns:
			wait += dt
			if wait+0.0000001>=0.1:
				turns -= 1
				wait = 0.0
		if finished:
			return
		# Frame accumulation uses floats. At the end of the fall the coroutine
		# exits without writing another position, even after a stalled frame.
		elapsed = single(elapsed+single(dt))
		if rising:
			if elapsed<RISE:
				height = single(70.0+single(30.0*single(elapsed/RISE)))
			else:
				rising = false
				height = 100.0
				elapsed = 0.0
		elif elapsed>=FALL:
			finished = true
		else:
			height = single(100.0-single(100.0*single(elapsed/FALL)))

const HEADER_DELAY := 100
const OFFSET := Vector2(0,40)

static func accepts(row:Dictionary,item:Dictionary,options:Dictionary) -> bool:
	return Pickup.accepts(row,item,options)

func nearest(now:int,hero:Vector2,drops:Dictionary,items:Dictionary,goods,options:Dictionary,fighting:=true,idle:=true,order:Variant=null) -> int:
	var selected:int = pickup.choose(now,hero,drops,items,goods,options,fighting,idle and not selling,order)
	if selected>=0:
		# ktmcore/scene: the pause after a choice comes from ktmcore state/camp.
		blocked_until = Core.route("scene",&"KtmLoot","loot pause",func(core): return core.blocked_until(selected,now),
			func(): return now+Pickup.PAUSE_MS)
	return selected

func select(row:Dictionary):
	approach = row.get(2,-1)
	target_row = row

func cancel():
	approach = -1
	target_row = {}

func current(drops:Dictionary) -> bool:
	return approach>=0 and is_same(drops.get(approach),target_row)

# ktmcore/scene: whether to take, walk to or reject a drop comes from ktmcore.
func order(row:Dictionary,hero:Vector2,terrain) -> Dictionary:
	var core = Core.stateless("scene",&"KtmLoot")
	if not core:
		return script_order(row,hero,terrain)
	# Only a take reads the goods field, as in the script order.
	var plan:Dictionary = core.order([row[2],row.get(5,0),row[3],row[4]] if row else [],hero,
		terrain.walkable if terrain else Callable())
	var decided := {}
	if plan.has("take"):
		decided = {"take":plan.take,"goods":plan.goods}
	elif plan.has("walk"):
		decided = {"walk":plan.walk}
	elif plan.has("warning"):
		decided = {"warning":"Vị trí này không đến được!"}
	if Core.mode("scene")!="native":
		var original := script_order(row,hero,terrain)
		Core.check("scene","loot order",decided,original)
		return original
	cancel()
	if decided.has("walk"):
		select(row)
	return decided

func script_order(row:Dictionary,hero:Vector2,terrain) -> Dictionary:
	cancel()
	if not row:
		return {}
	var target := Vector2(row[3],row[4])
	if hero.distance_to(target)<=50:
		return {"take":row[2],"goods":row[5]}
	var goal := Coordinates.approach(hero,target)
	if not terrain.walkable(goal):
		goal = target
	if not terrain.walkable(goal):
		return {"warning":"Vị trí này không đến được!"}
	select(row)
	return {"walk":goal}

const DEFAULT_ART := "Resources/Item/MapSprite.unity3d/MapSprite/hoicham_nho"

# The pack loader indexes the complete ground atlas once per content set.
static func ground_key(item:Dictionary,icons:Dictionary) -> String:
	var bundle:String = item.get("MapSpriteBundleDir","")
	var atlas:String = item.get("MapSpriteAtlasName","")
	var sprite:String = item.get("View","")
	if bundle.is_empty() or atlas.is_empty() or sprite.is_empty():
		return DEFAULT_ART
	var key := bundle+"/"+atlas+"/"+sprite
	return key if icons.has(key) else DEFAULT_ART

const INITIAL := 20
const LIMIT := 100
var idle:Array[Dictionary] = []

func _init():
	for i in INITIAL:
		idle.append({"clock":Toss.new()})

func retire(id:int):
	var body:Dictionary = headers[id]
	headers.erase(id)
	if idle.size()>=LIMIT:
		return
	var clock:Toss = body.clock
	clock.reset()
	body.clear()
	body.clock = clock
	idle.append(body)

func create_body(item:Dictionary,icons:Dictionary,row:Dictionary,rating,now:int,pivots:Dictionary={}) -> Dictionary:
	var key := ground_key(item,icons)
	var box:Array = icons.get(key,[])
	var size := Vector2.ZERO
	var region := Rect2()
	var sheet := ""
	var pivot := Vector2.ZERO
	# Older content packs contain only inventory artwork.
	var ground := not box.is_empty()
	if not ground:
		box = icons.get(item.IconBundleDir+"/"+item.Icon,[])
	if box.size()==5:
		sheet = "items%d"%int(box[0])
		region = Rect2(box[1],box[2],box[3],box[4])
		size = region.size if ground else Vector2(32,32)
		pivot = size*0.5
		if ground and pivots.has(key) and icons.has(key):
			pivot = pivots[key]
	# The click path requires a live header. A burst above the reusable
	# capacity still uses a temporary record so pickup targets stay valid.
	var body:Dictionary = idle.pop_front() if idle else {"clock":Toss.new()}
	body.row = row
	body.lift = 0.0
	body.ready = now+HEADER_DELAY
	body.last = now
	body.next = now+200
	body.depth = 0.0
	body.title = rating.label(item,row.get(11,0)) if rating!=null else item.Name
	body.color = Color.from_string(row[8] if row.get(8) is String else "",Color.WHITE)
	body.icon = box
	body.sheet = sheet
	body.bounds = Rect2(-pivot,size)
	body.region = region
	body.toss = body.clock if ground or item.has("View") else null
	body.tint = Color.WHITE
	body.volume = 1.0
	return body

func project(drops:Dictionary,items:Dictionary,icons:Dictionary,origin:Vector2,area:Rect2,focus:Vector2,zoom:float,rating=null,now:int=Time.get_ticks_msec(),zones:=PackedByteArray(),side:=0,volume:=100,pivots:Dictionary={},frame_dt:=-1.0):
	labels = []
	if drops.is_empty():
		if headers:
			for id in headers.keys():
				retire(id)
			touches.clear()
		return
	for id in headers.keys():
		if not drops.has(id) or not is_same(headers[id].row,drops[id]):
			retire(id)
	for id in drops:
		var row:Dictionary = drops[id]
		if not headers.has(id):
			var item:Dictionary = items.get(str(row[5]),{})
			if item.is_empty():
				continue
			headers[id] = create_body(item,icons,row,rating,now,pivots)
		var entry:Dictionary = headers[id]
		var toss:Toss = entry.toss
		var position := Vector2(row[3],row[4])
		if toss:
			if entry.last!=now:
				toss.advance(frame_dt if frame_dt>=0 else maxf(0,(now-entry.last)/1000.0))
				entry.last = now
			entry.lift = toss.height
			if toss.finished and not toss.turns:
				entry.toss = null
		position.y += entry.lift
		if now>=entry.next:
			entry.next = now+200
			entry.depth = position.y
			entry.volume = volume/100.0
			var cell := Vector2i(position/20.0)
			if zones.size()==side*side and Rect2i(0,0,side,side).has_point(cell):
				# Unlike portals, only the exact terrain value 1 dims a drop.
				entry.tint = Color(1,1,1,0.5) if zones[cell.x*side+cell.y]==1 else Color.WHITE
		var point := origin+position*Vector2(1,-1)
		if not area.has_point(point):
			continue
		var screen := focus+(point-focus)*zoom
		labels.append({"id":id,"point":screen,"radius":25.0*zoom,"header":screen-OFFSET*zoom,"world":point,
			"sort_at":Vector2(point.x,origin.y-entry.depth),"rotation":deg_to_rad(-27.0*toss.turns) if toss else 0.0,"tint":entry.tint,
			"sheet":entry.sheet,"bounds":entry.bounds,"region":entry.region,
			"title":entry.title if now>=entry.ready else "","color":entry.color,"icon":entry.icon})

func press(event:InputEventScreenTouch) -> bool:
	var id := hit(event.position)
	return WorldClick.press(touches,event,id,headers[id].row if headers.has(id) else null)

func release(event:InputEventScreenTouch) -> bool:
	if not touches.has(event.index):
		return false
	var id := hit(event.position)
	return WorldClick.release(touches,event,id,headers[id].row if headers.has(id) else null)

func hit(point:Vector2) -> int:
	var front := -INF
	var selected := -1
	for data:Dictionary in labels:
		var centre:Vector2 = data.point
		var radius:float = data.get("radius",25.0)
		var offset := (centre-point).abs()
		var depth:float = data.get("sort_at",centre).y
		if depth>=front and offset.x<=radius and offset.y<=radius:
			front = depth
			selected = data.id
	return selected
