extends RefCounted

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
const HEADER_DELAY := 100
const OFFSET := Vector2(0,40)

static func accepts(row:Dictionary,item:Dictionary,options:Dictionary) -> bool:
	return Pickup.accepts(row,item,options)

func nearest(now:int,hero:Vector2,drops:Dictionary,items:Dictionary,goods,options:Dictionary,fighting:=true,idle:=true) -> int:
	var selected:int = pickup.choose(now,hero,drops,items,goods,options,fighting,idle and not selling)
	if selected>=0:
		blocked_until = now+Pickup.PAUSE_MS
	return selected

func select(row:Dictionary):
	approach = row.get(2,-1)
	target_row = row

func cancel():
	approach = -1
	target_row = {}

func current(drops:Dictionary) -> bool:
	return approach>=0 and is_same(drops.get(approach),target_row)

func order(row:Dictionary,hero:Vector2,terrain) -> Dictionary:
	cancel()
	if not row:
		return {}
	var target := Vector2(row[3],row[4])
	if hero.distance_to(target)<=50:
		return {"take":row[2],"goods":row[5]}
	var goal := Vector2(Vector2i(target.move_toward(hero,45)))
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

static func create_body(item:Dictionary,icons:Dictionary,row:Dictionary,rating,now:int,pivots:Dictionary={}) -> Dictionary:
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
	return {"row":row,"ready":now+HEADER_DELAY,"start":now,"next":now+200,
		"title":rating.label(item,row.get(11,0)) if rating!=null else item.Name,
		"color":Color.from_string(row[8] if row.get(8) is String else "",Color.WHITE),
		"icon":box,"sheet":sheet,"bounds":Rect2(-pivot,size),"region":region,
		"animated":ground or item.has("View"),"tint":Color.WHITE,"volume":1.0}

static func height(ms:int) -> float:
	if ms>=500:
		return 0.0
	if ms*3<500:
		return 70.0+30.0*(ms*3/500.0)
	return (500-ms)*0.3

func project(drops:Dictionary,items:Dictionary,icons:Dictionary,origin:Vector2,area:Rect2,focus:Vector2,zoom:float,rating=null,now:int=Time.get_ticks_msec(),zones:=PackedByteArray(),side:=0,volume:=100,pivots:Dictionary={}):
	labels = []
	if drops.is_empty():
		if headers:
			headers.clear()
			touches.clear()
		return
	for id in headers.keys():
		if not drops.has(id) or not is_same(headers[id].row,drops[id]):
			headers.erase(id)
	for id in drops:
		var row:Dictionary = drops[id]
		if not headers.has(id):
			var item:Dictionary = items.get(str(row[5]),{})
			if item.is_empty():
				continue
			headers[id] = create_body(item,icons,row,rating,now,pivots)
		var entry:Dictionary = headers[id]
		var age := maxi(now-entry.start,0) if entry.animated else 500
		var position := Vector2(row[3],row[4]+height(age))
		if now>=entry.next:
			entry.next = now+200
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
			"rotation":deg_to_rad(-27.0*(5-mini(5,floori(age/100.0)))),"tint":entry.tint,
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
		if centre.y>=front and offset.x<=radius and offset.y<=radius:
			front = centre.y
			selected = data.id
	return selected
