extends RefCounted

static var bag_core := KtmBag.new()
var entries := []
var worn := {}
var slots := {}
# ktmcore/scene: worn and bag indexes, counts, sale and enhancement rules come
# from ktmcore state/inventory. The rows stay here.
var mirror := KtmBagIndex.new()

func load_role(goods):
	entries = goods if goods is Array else []
	if entries.has(null):
		entries = entries.filter(func(row): return row!=null)
	var index:Dictionary = mirror.load(entries)
	var placed := {}
	var bag := {}
	for position in index.worn:
		placed[position] = entries[index.worn[position]]
	for key in index.slots:
		bag[key] = entries[index.slots[key]]
	worn = placed
	slots = bag

func first(position:int) -> Dictionary:
	var index:int = mirror.first(entries,position)
	return entries[index] if index>=0 else {}

func has_item(id:int) -> bool:
	return mirror.has_item(entries,id)

func count(id:int) -> int:
	return mirror.count(entries,id)

static func can_sell(item:Dictionary,forge:int) -> bool:
	return bag_core.can_sell(item,forge)

static func weapon(record:Dictionary,items:Dictionary) -> Dictionary:
	var known := PackedInt64Array([record[16]]) if not record.is_empty() and items.has(str(record[16])) else PackedInt64Array()
	return bag_core.weapon(record,known)

static func usable(item:Dictionary) -> bool:
	return bag_core.item(item)[0]

static func coupon(item:Dictionary) -> bool:
	return bag_core.item(item)[1]

static func enhanceable(item:Dictionary) -> bool:
	return bag_core.item(item)[2]

var refined := {}

func set_recipes(recipes:Array):
	refined.clear()
	for recipe in recipes:
		refined[int(recipe.ProductEquipID)] = true
	mirror.set_refined(PackedInt64Array(refined.keys()))

func limit(item:Dictionary) -> int:
	return mirror.limit(item)
