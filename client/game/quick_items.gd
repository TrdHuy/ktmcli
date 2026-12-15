extends RefCounted

const Inventory = preload("res://game/inventory.gd")
const REFRESH_MS := 1000
const SAVE_MS := 5000
var refresh_at := 0
var save_at := -1
var previous := []
var displayed := [{},{}]
var role := -1

func clear():
	role = -1
	refresh_at = 0
	save_at = -1
	previous = []
	displayed = [{},{}]

static func describe(id:int,items:Dictionary,icons:Dictionary) -> Dictionary:
	var item:Dictionary = items.get(str(id),{})
	var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
	return {"id":id,"name":item.get("Name",""),"icon":icons.get(key,[])}

static func choices(goods:Array,items:Dictionary,icons:Dictionary) -> Array:
	var seen := {}
	var list := []
	for row in goods:
		var id:int = row[2]
		if seen.has(id) or not Inventory.usable(items.get(str(id),{})):
			continue
		seen[id] = true
		var item := describe(id,items,icons)
		item.binding = row.get(10,0)
		list.append(item)
	return list

static func use(id:int,goods:Array,items:Dictionary,allowed:bool) -> Dictionary:
	for row in goods:
		if row[2]!=id:
			continue
		if not allowed:
			return {"warning":"Trong trạng thái bị khống chế không thể sử dụng vật phẩm!"}
		if not items.has(str(id)):
			return {"warning":"Vật phẩm bị lỗi, hãy thông báo với hỗ trợ để được xử lý!"}
		if not Inventory.usable(items[str(id)]):
			return {"warning":"Vật phẩm này không thể sử dụng được!"}
		return {"use":row[1]}
	return {"warning":"Đã hết thuốc!"}

static func entry(id:int,count:int,binding:int,items:Dictionary,icons:Dictionary) -> Dictionary:
	var item := describe(id,items,icons)
	item.unbound = id>0 and binding!=1
	item.count = count
	item.flash = false
	item.usable = id>0
	return item

func refresh(slots:Dictionary,goods,items:Dictionary,icons:Dictionary,now:int) -> Array:
	var totals := {}
	if goods is Array:
		for row in goods:
			var id:int = row[2]
			if id==slots[1] or id==slots[2]:
				totals[id] = totals.get(id,0)+row[9]
	var entries := []
	for slot in [1,2]:
		var id:int = slots[slot]
		var shown:Dictionary = displayed[slot-1]
		var same:bool = shown.get("id")==id
		var count:int = totals.get(id,0) if goods is Array else (shown.count if same else 0)
		if id!=-1 and goods is Array and count<=0:
			slots[slot] = -1
			id = -1
			save_at = now+SAVE_MS
		var binding := 1 if same and not shown.unbound else 0
		var item := entry(id,count,binding,items,icons)
		var old:Dictionary = previous[slot-1] if previous else {}
		item.flash = goods is Array and id>0 and old.get("id")==id and old.count>count
		entries.append(item)
	if goods is Array:
		previous = entries.duplicate()
	displayed = entries
	refresh_at = now+REFRESH_MS
	return entries

func tick(session:Dictionary,items:Dictionary,icons:Dictionary,allowed:bool,events:Array,now:int=-1) -> Dictionary:
	if now<0:
		now = Time.get_ticks_msec()
	if role!=session.local_id:
		clear()
		role = session.local_id
	var result := {}
	if not session.auto_config.get(4) is Dictionary:
		return result
	var slots:Dictionary = session.auto_config[4]
	if displayed[0].is_empty():
		result.entries = refresh(slots,session.goods,items,icons,now)
	for event in events:
		if not session.goods is Array or event.slot not in [1,2]:
			continue
		var id:int = displayed[event.slot-1].get("id",slots[event.slot])
		if event.has("select"):
			if items.has(str(event.select)):
				slots[event.slot] = event.select
				save_at = now+SAVE_MS
				# Selection updates only this box. The one-second inventory timer
				# and the last sampled counts for the use effect are independent.
				var count := 0
				for row in session.goods:
					if row[2]==event.select:
						count += row[9]
				displayed[event.slot-1] = entry(event.select,count,event.get("binding",0),items,icons)
				result.entries = displayed.duplicate()
		elif event.hold or id<=0:
			result.options = choices(session.goods,items,icons)
			result.slot = event.slot
		else:
			result.merge(use(id,session.goods,items,allowed))
	if now>=refresh_at:
		result.entries = refresh(slots,session.goods,items,icons,now)
	if save_at>=0 and now>=save_at:
		result.save = session.auto_config
		save_at = -1
	return result
