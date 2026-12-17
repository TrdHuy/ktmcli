extends RefCounted

const Intervals = preload("res://game/combat_intervals.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const Inventory = preload("res://game/inventory.gd")

var next := 0
var food_at := 0
var warn_food := 0
var warn_medicine := 0
# ktmcore/gameplay: food and medicine choices come from ktmcore
# gameplay/consumables. Item facts are read here.
var mirror := Core.create("gameplay",&"KtmConsumables")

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

func tick(now:int,session:Dictionary,items:Dictionary) -> Dictionary:
	if not mirror:
		return script_tick(now,session,items)
	var config = null
	var ids := []
	if session.get("auto_config"):
		var auto:Dictionary = session.auto_config[1]
		config = [bool(auto[4]),bool(auto[1]),auto[12],auto[13],auto[2],auto[3]]
		ids = [auto[12],auto[13]]
	if session.goods is Array:
		for row in session.goods:
			ids.append(row[2])
	var vitals:Dictionary = session.get("vitals",{})
	var body = null if vitals.is_empty() else [vitals.values[0],vitals.values[1],vitals.limits[0],vitals.limits[1]]
	var buffed:bool = session.get("effects") is Array and session.effects.any(func(buff): return buff[1]==100020)
	var decided:Dictionary = mirror.tick(now,config,stock(session.goods),products(items,ids),buffed,body)
	if Core.mode("gameplay")=="native":
		return decided
	var original := script_tick(now,session,items)
	Core.check("gameplay","consumables",decided,original)
	return original

func script_tick(now:int,session:Dictionary,items:Dictionary) -> Dictionary:
	if now<next or not session.get("auto_config") or not session.goods is Array:
		return {}
	next = now+Intervals.MEDICINE
	var config:Dictionary = session.auto_config[1]
	var result := {"uses":[],"messages":[]}
	if config[4] and now>=food_at:
		food_at = now+Intervals.FOOD
		if not session.effects is Array or not session.effects.any(func(buff): return buff[1]==100020):
			food(now,session.goods,items,result)
	if config[1] and not session.vitals.is_empty():
		medicine(now,session.goods,items,config,session.vitals,result)
	return result

func food(now:int,goods:Array,items:Dictionary,result:Dictionary):
	var selected := -1
	var title := ""
	var best := Vector2i.ZERO
	for entry in goods:
		if entry[9]<=0:
			continue
		var item:Dictionary = items.get(str(entry[2]),{})
		if not item.get("MedicineProp") is Array:
			continue
		var value := Vector2i.ZERO
		var is_food := false
		for stat in item.MedicineProp:
			if stat.MagicName=="lifegrow_v":
				value.x = int(stat.Value)
				is_food = true
			elif stat.MagicName=="managrow_v":
				value.y = int(stat.Value)
				is_food = true
		if is_food and (selected<0 or (value.x>best.x and value.y>best.y)):
			selected = entry[1]
			title = item.Name
			best = value
	if selected>=0:
		result.uses.append([selected])
		result.messages.append("Tự dùng thức ăn - "+title)
	elif now>=warn_food:
		result.messages.append("Không tìm thấy thức ăn!")
		warn_food = now+Intervals.MISSING

func medicine(now:int,goods:Array,items:Dictionary,config:Dictionary,vitals:Dictionary,result:Dictionary):
	var ids := []
	var missing := PackedStringArray()
	for i in 2:
		var id:int = config[12+i]
		if not items.has(str(id)) or vitals.limits[i]<=0:
			continue
		if int(vitals.values[i]*100.0/vitals.limits[i])>config[2+i]:
			continue
		var index := goods.find_custom(func(row): return row[2]==id and row[9]>0)
		if index<0:
			missing.append(items[str(id)].Name)
		else:
			ids.append(goods[index][1])
	if ids:
		result.uses.append(ids)
	if not missing.is_empty() and now>=warn_medicine:
		result.messages.append("Không tìm thấy "+", ".join(missing)+"!")
		warn_medicine = now+Intervals.MISSING
