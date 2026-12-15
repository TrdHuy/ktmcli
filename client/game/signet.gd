extends RefCounted

const STONE := 506
const MAX_SLOTS := 15
var opened := false
var target := -1
var kind := 0
var slots := {}
var stock := {}

func clear():
	opened = false
	target = -1
	kind = 0
	slots.clear()
	stock.clear()

func sync(goods,items:Dictionary):
	stock.clear()
	if goods is Array:
		for row in goods:
			if row[3]<0 and row[7]==0 and row[9]>0 and items.has(str(row[2])):
				stock[row[1]] = row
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
	if target==-1:
		return {"warning":"Hãy đặt vào Ngũ Hành Ấn!"}
	if quantity()<=0:
		return {"warning":"Hãy đặt vào Ngũ Hành Hồn Thạch!"}
	var ids := []
	for i in MAX_SLOTS:
		if slots.has(i):
			ids.append(slots[i])
	return {"order":{"command":50075,"item":target,"stones":ids,"kind":kind}}

func preview(levels:Dictionary) -> String:
	if target==-1 or not stock[target].get(14) is Dictionary:
		return ""
	var parts := str(stock[target][14].get(kind,"")).split("|")
	if parts.size()<2 or not parts[0].strip_edges().is_valid_int() or not parts[1].strip_edges().is_valid_int():
		return ""
	var level := parts[0].to_int()
	var xp := parts[1].to_int()
	if not levels.has(str(level)):
		return ""
	var current := "+%d (%d/%d)"%[level,xp,int(levels[str(level)].UpgardeExp)]
	xp += quantity()*10
	while levels.has(str(level)):
		var cost := int(levels[str(level)].UpgardeExp)
		# The last row has zero cost and no following level.
		if cost<=0:
			return current
		if xp<cost:
			return "%s => +%d (%d/%d)"%[current,level,xp,cost]
		xp -= cost
		level += 1
	return current

static func entry(row:Dictionary,items:Dictionary) -> Dictionary:
	var item:Dictionary = items[str(row[2])]
	return {"db":row[1],"name":item.Name,"count":row[9],"index":row[11],
		"icon":item.get("IconBundleDir","")+"/"+item.get("Icon",""),"enabled":row[2]==STONE or equipment(item)}

func view(items:Dictionary,levels:Dictionary) -> Dictionary:
	var data := {"kind":kind,"preview":preview(levels),"target":{},"stones":{},"bag":[]}
	var chosen := slots.values()
	for id in stock:
		if id==target:
			data.target = entry(stock[id],items)
		elif not chosen.has(id):
			data.bag.append(entry(stock[id],items))
	for i in slots:
		data.stones[i] = entry(stock[slots[i]],items)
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
			dirty = true
			result.erase("close")
	if not opened:
		return result
	if dirty or session.bag_events:
		sync(session.goods,items)
		dirty = true
	for reply in session.forge_results:
		if reply.command==50075 and reply.get("clear",false):
			slots.clear()
			result.flash = reply.get("effect",false)
			dirty = true
	for event in events:
		match event.action:
			"close":
				clear()
				return {"close":true}
			"kind":
				kind = event.kind
			"add":
				var warning := add(event.id,items)
				if warning:
					result.warning = warning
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
