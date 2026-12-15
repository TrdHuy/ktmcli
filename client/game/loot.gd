extends RefCounted

const Auto = preload("res://game/automation.gd")
var approach := -1
var check_at := 0
var blocked_until := 0
var labels := []
var selling := false
var headers := {}
var touches := {}
const HEADER_DELAY := 100
const OFFSET := Vector2(0,40)

static func accepts(row:Dictionary,item:Dictionary,options:Dictionary) -> bool:
	if Auto.crystal_level(row[5])>0:
		return options[3] and Auto.crystal_allowed(row[5],options[4])
	if item.IsEquip:
		return options[5] and row[10]>options[6]
	return options[10]

func nearest(now:int,hero:Vector2,drops:Dictionary,items:Dictionary,goods,options:Dictionary) -> int:
	if not options[1] or now<check_at:
		return -1
	check_at = now+500
	if goods is Array and goods.filter(func(g): return g[3]<0).size()>=100:
		return -1
	var selected := -1
	var best := INF
	for row in drops.values():
		var item:Dictionary = items.get(str(row[5]),{})
		var distance := hero.distance_to(Vector2(row[3],row[4]))
		if distance<=options[2] and distance<best and item and accepts(row,item,options):
			selected = row[2]
			best = distance
	return selected

func order(row:Dictionary,hero:Vector2,terrain) -> Dictionary:
	approach = -1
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
	approach = row[2]
	return {"walk":goal}

const DEFAULT_ART := "Resources/Item/MapSprite.unity3d/MapSprite/hoicham_nho"

static func create_body(item:Dictionary,icons:Dictionary,row:Dictionary,rating,now:int) -> Dictionary:
	var key := "%s/%s/%s"%[item.get("MapSpriteBundleDir",""),item.get("MapSpriteAtlasName",""),item.get("View","")]
	var box:Array = icons.get(key,icons.get(DEFAULT_ART,[]))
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
		if ground and item.has("GroundPivot") and icons.has(key):
			pivot = Vector2(item.GroundPivot[0],item.GroundPivot[1])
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

func project(drops:Dictionary,items:Dictionary,icons:Dictionary,origin:Vector2,area:Rect2,focus:Vector2,zoom:float,rating=null,now:int=Time.get_ticks_msec(),zones:=PackedByteArray(),side:=0,volume:=100):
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
			headers[id] = create_body(item,icons,row,rating,now)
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
		labels.append({"id":id,"point":screen,"header":screen-OFFSET*zoom,"world":point,
			"rotation":deg_to_rad(-27.0*(5-mini(5,floori(age/100.0)))),"tint":entry.tint,
			"sheet":entry.sheet,"bounds":entry.bounds,"region":entry.region,
			"title":entry.title if now>=entry.ready else "","color":entry.color,"icon":entry.icon})

func press(event:InputEventScreenTouch) -> bool:
	touches.erase(event.index)
	var id := hit(event.position)
	if event.canceled or id<0:
		return false
	touches[event.index] = {"id":id,"row":headers[id].row}
	return true

func release(event:InputEventScreenTouch) -> bool:
	var touch:Dictionary = touches.get(event.index,{})
	touches.erase(event.index)
	if touch.is_empty() or event.canceled or hit(event.position)!=touch.id:
		return false
	return headers.has(touch.id) and is_same(headers[touch.id].row,touch.row)

func hit(point:Vector2) -> int:
	for i in range(labels.size()-1,-1,-1):
		var data:Dictionary = labels[i]
		if Rect2(data.point-Vector2(34,47),Vector2(68,71)).has_point(point):
			return data.id
	return -1
