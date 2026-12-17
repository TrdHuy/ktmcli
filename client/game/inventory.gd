extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")
var entries := []
var worn := {}
var slots := {}
# ktmcore/scene: worn and bag indexes, counts, sale and enhancement rules come
# from ktmcore state/inventory. The rows stay here.
var mirror := Core.create("scene",&"KtmBagIndex")

func load_role(goods):
	entries = goods if goods is Array else []
	if entries.has(null):
		entries = entries.filter(func(row): return row!=null)
	if not mirror:
		return script_index()
	var index:Dictionary = mirror.load(entries)
	var placed := {}
	var bag := {}
	for position in index.worn:
		placed[position] = entries[index.worn[position]]
	for key in index.slots:
		bag[key] = entries[index.slots[key]]
	if Core.mode("scene")!="native":
		script_index()
		Core.check("scene","bag index",[placed,bag],[worn,slots])
		return
	worn = placed
	slots = bag

func script_index():
	worn.clear()
	slots.clear()
	for row in entries:
		var position := int(row[3])
		if position>=0 and position<=16:
			worn[position] = row
		elif position<0 and row[7]==0 and row[9]>0:
			slots[row[11]] = row

func first(position:int) -> Dictionary:
	if not mirror:
		return script_first(position)
	var index:int = mirror.first(entries,position)
	var found:Dictionary = entries[index] if index>=0 else {}
	if Core.mode("scene")!="native":
		Core.check("scene","bag first",found,script_first(position))
	return found

func has_item(id:int) -> bool:
	if not mirror:
		return script_has_item(id)
	var found:bool = mirror.has_item(entries,id)
	if Core.mode("scene")!="native":
		Core.check("scene","bag has",found,script_has_item(id))
	return found

func count(id:int) -> int:
	if not mirror:
		return script_count(id)
	var total:int = mirror.count(entries,id)
	if Core.mode("scene")!="native":
		Core.check("scene","bag count",total,script_count(id))
	return total

func script_first(position:int) -> Dictionary:
	for row in entries:
		if row[3]==position:
			return row
	return {}

func script_has_item(id:int) -> bool:
	for row in entries:
		if row[2]==id and row[9]>0:
			return true
	return false

static func can_sell(item:Dictionary,forge:int) -> bool:
	return Core.route("scene",&"KtmBag","can sell",func(core): return core.can_sell(item,forge),script_can_sell.bind(item,forge))

static func script_can_sell(item:Dictionary,forge:int) -> bool:
	return not item.is_empty() and item.BindType<3 and not (item.IsEquip and forge>0)

func script_count(id:int) -> int:
	var total := 0
	for row in entries:
		if row[2]==id:
			total += row[9]
	return total

static func weapon(record:Dictionary,items:Dictionary) -> Dictionary:
	return Core.route("scene",&"KtmBag","weapon",func(core):
		var known := PackedInt64Array([record[16]]) if not record.is_empty() and items.has(str(record[16])) else PackedInt64Array()
		return core.weapon(record,known),
		script_weapon.bind(record,items))

static func script_weapon(record:Dictionary,items:Dictionary) -> Dictionary:
	if record.is_empty() or not items.has(str(record[16])):
		return {}
	return {2:record[16],4:record[17],13:record[26],9:1}

static func usable(item:Dictionary) -> bool:
	return Core.route("scene",&"KtmBag","usable",func(core): return core.item(item)[0],script_usable.bind(item))

static func coupon(item:Dictionary) -> bool:
	return Core.route("scene",&"KtmBag","coupon",func(core): return core.item(item)[1],script_coupon.bind(item))

static func enhanceable(item:Dictionary) -> bool:
	return Core.route("scene",&"KtmBag","enhanceable",func(core): return core.item(item)[2],script_enhanceable.bind(item))

static func script_usable(item:Dictionary) -> bool:
	return item.get("IsMedicine",false) or item.get("IsScriptItem",false)

static func script_coupon(item:Dictionary) -> bool:
	var kind := int(item.get("ParticularType",-1))
	return kind>=1550 and kind<=1554

var refined := {}

func set_recipes(recipes:Array):
	refined.clear()
	for recipe in recipes:
		refined[int(recipe.ProductEquipID)] = true
	if mirror:
		mirror.set_refined(PackedInt64Array(refined.keys()))

func is_refined(item:Dictionary) -> bool:
	return not item.is_empty() and refined.has(int(item.ItemID))

func limit(item:Dictionary) -> int:
	if not mirror:
		return script_limit(item)
	var value:int = mirror.limit(item)
	if Core.mode("scene")!="native":
		Core.check("scene","enhance limit",value,script_limit(item))
	return value

func script_limit(item:Dictionary) -> int:
	if item.Level<=3:
		return 4
	if item.Level<=6:
		return 8
	if item.Level<=8:
		return 12
	if item.Level<=9:
		return 14
	return 16 if item.IsArtifact or is_refined(item) else 14

static func script_enhanceable(item:Dictionary) -> bool:
	return item.DetailType>=1 and item.DetailType<=11
