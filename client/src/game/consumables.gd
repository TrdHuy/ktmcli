extends RefCounted

const Intervals = preload("combat_intervals.gd")
const Inventory = preload("inventory.gd")

var next := 0
# ktmcore/gameplay: food and medicine choices come from ktmcore
# gameplay/consumables. Item facts are read here.
var mirror := KtmConsumables.new()

# [id, name, usable, life growth or null, mana growth or null] for each id.
static func products(items:Dictionary,ids:Array) -> Array:
	var rows := []
	var seen := {}
	for id in ids:
		if seen.has(id) or not items.has(str(id)):
			continue
		seen[id] = true
		var item:Dictionary = items[str(id)]
		var life = null
		var mana = null
		if item.get("MedicineProp") is Array:
			for stat in item.MedicineProp:
				if stat.MagicName=="lifegrow_v":
					life = int(stat.Value)
				elif stat.MagicName=="managrow_v":
					mana = int(stat.Value)
		rows.append([id,item.get("Name",""),Inventory.usable(item),life,mana])
	return rows

# [db id, item id, count, binding] for each goods row, or null.
static func stock(goods) -> Variant:
	if not goods is Array:
		return null
	# Fixtures and partial updates may leave out the db id or the count.
	return goods.map(func(row): return [row.get(1,0),row.get(2,0),row.get(9,0),row.get(10,0)])

# Nhân vật đang ở trong chuỗi tân thủ (KiemTheMobile#517).
static func novice(session:Dictionary) -> bool:
	return session.get("dojo")!=null and session.dojo.stage>0

# Chuỗi tân thủ không phát thức ăn: tới khi hết thời gian mượn chiêu, tự ăn chỉ bật khi trong túi có.
static func unfed(session:Dictionary) -> bool:
	return novice(session) or (session.get("dojo")!=null and session.dojo.fade>0)

static func has_food(goods,items:Dictionary) -> bool:
	return goods is Array and products(items,goods.map(func(row): return row[2])).any(func(row): return row[3]!=null or row[4]!=null)

# Bình hồi sinh lực dùng được, không tính thức ăn.
static func potion(item:Dictionary) -> bool:
	return Inventory.usable(item) and item.get("MedicineProp") is Array and item.MedicineProp.any(func(stat): return stat.MagicName=="lifepotion_v")

func tick(now:int,session:Dictionary,items:Dictionary) -> Dictionary:
	var config = null
	var ids := []
	if session.get("auto_config"):
		var auto:Dictionary = session.auto_config[1]
		config = [bool(auto[4]) and (not unfed(session) or has_food(session.goods,items)),bool(auto[1]),auto[12],auto[13],auto[2],auto[3]]
		ids = [auto[12],auto[13]]
	if session.goods is Array:
		for row in session.goods:
			ids.append(row[2])
	var vitals:Dictionary = session.get("vitals",{})
	var body = null if vitals.is_empty() else [vitals.values[0],vitals.values[1],vitals.limits[0],vitals.limits[1]]
	var buffed:bool = session.get("effects") is Array and session.effects.any(func(buff): return buff[1]==100020)
	return mirror.tick(now,config,stock(session.goods),products(items,ids),buffed,body)
