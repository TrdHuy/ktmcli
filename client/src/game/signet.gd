extends RefCounted

const STONE := 506
const MAX_SLOTS := 15
const Selection = preload("res://game/forge_selection.gd")
static var forge_core := KtmForge.new()
var owner := 0
var hidden := {}
var opened := false
var target := -1
var kind := 0
var slots := {}
var stock := {}

func selection() -> Dictionary:
	return {"target":target,"kind":kind,"slots":slots,"stock":stock}

func clear():
	opened = false
	target = -1
	kind = 0
	slots.clear()
	stock.clear()
	hidden.clear()

func sync(goods,items:Dictionary):
	stock = preload("res://game/bag_grid.gd").stock(goods,items)
	if not stock.has(target) or not eligible(items[str(stock[target][2])]):
		target = -1
	for index in slots.keys():
		if not stock.has(slots[index]) or stock[slots[index]][2]!=STONE:
			slots.erase(index)

static func equipment(item:Dictionary) -> bool:
	return int(item.Genre)>=1 and int(item.Genre)<=4

static func eligible(item:Dictionary) -> bool:
	return equipment(item) and int(item.DetailType)==16

func add(id:int,items:Dictionary) -> String:
	if not stock.has(id):
		return "Vật phẩm không tồn tại!"
	var row:Dictionary = stock[id]
	if row[2]==STONE:
		if slots.values().has(id):
			return ""
		for i in MAX_SLOTS:
			if not slots.has(i):
				slots[i] = id
				return ""
		hidden[id] = true
		return "Danh sách Ngũ Hành Hồn Thạch đặt vào đã đầy, không thể đặt thêm vào!"
	if target!=-1:
		return "Hãy gỡ Ngũ Hành Ấn hiện tại xuống trước!"
	if not eligible(items[str(row[2])]):
		return "Chỉ có thể cường hóa Ngũ Hành Ấn!"
	target = id
	return ""

func quantity() -> int:
	var count := 0
	for id in slots.values():
		count += int(stock[id][9])
	return count

func order() -> Dictionary:
	return forge_core.submit(50075,selection(),{},{},{})

func preview(levels:Dictionary) -> String:
	return forge_core.preview(selection(),levels)

static func entry(row:Dictionary,items:Dictionary) -> Dictionary:
	var item:Dictionary = items[str(row[2])]
	return {"row":row,"key":Selection.key(row).duplicate(true),"db":row[1],"name":item.Name,"count":row[9],"index":row[11],
		"icon":item.get("IconBundleDir","")+"/"+item.get("Icon",""),"enabled":row[2]==STONE or equipment(item)}

func view(items:Dictionary,levels:Dictionary) -> Dictionary:
	var data := {"kind":kind,"preview":preview(levels),"target":{},"stones":{},"bag":[]}
	var chosen := slots.values()
	for id in stock:
		if id==target:
			data.target = entry(stock[id],items)
		elif not chosen.has(id) and not hidden.has(id):
			data.bag.append(entry(stock[id],items))
	for i in slots:
		data.stones[i] = entry(stock[slots[i]],items)
	data.owner = owner
	data.selection = Selection.snapshot(target,slots,stock,kind)
	data.bag.sort_custom(func(a,b):return a.index<b.index)
	return data

func tick(session:Dictionary,items:Dictionary,levels:Dictionary,events:Array) -> Dictionary:
	var result := {}
	var dirty := false
	for window in session.windows:
		if window.name!="UISignetEnhance":
			continue
		if not window.open:
			clear()
			result.close = true
		elif not opened:
			opened = true
			owner = session.get("local_id",0)
			result.opening = true
			dirty = true
			result.erase("close")
	if not opened:
		return result
	if owner!=session.get("local_id",0):
		clear()
		return {"close":true}
	if dirty or session.bag_events:
		sync(session.goods,items)
		dirty = true
	for reply in session.forge_results:
		if reply.command==50075 and reply.get("clear",false):
			slots.clear()
			if reply.get("refresh",false):
				sync(session.goods,items)
			result.flash = reply.get("effect",false)
			dirty = true
	for event in events:
		if event.action in ["add","remove"]:
			result.dismiss_item = true
		if not Selection.check(event,session,items,target,slots,kind):
			sync(session.goods,items)
			dirty = true
			continue
		match event.action:
			"close":
				clear()
				return {"close":true}
			"kind":
				kind = event.kind
			"add":
				var warning := add(event.id,items)
				if warning:
					result.dismiss_item = false
					result.warning = warning
					dirty = true
					continue
			"remove":
				if event.index==-1:
					target = -1
				else:
					slots.erase(event.index)
			"submit":
				result.merge(order())
				continue
		dirty = true
	if dirty:
		result.view = view(items,levels)
	return result
