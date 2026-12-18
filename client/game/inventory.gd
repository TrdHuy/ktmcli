extends RefCounted

var entries := []
var worn := {}
var slots := {}

func load_role(goods):
	entries = goods if goods is Array else []
	if entries.has(null):
		entries = entries.filter(func(row): return row!=null)
	worn.clear()
	slots.clear()
	for row in entries:
		var position := int(row[3])
		if position>=0 and position<=16:
			worn[position] = row
		elif position<0 and row[7]==0 and row[9]>0:
			slots[row[11]] = row

func first(position:int) -> Dictionary:
	for row in entries:
		if row[3]==position:
			return row
	return {}

func has_item(id:int) -> bool:
	for row in entries:
		if row[2]==id and row[9]>0:
			return true
	return false

static func can_sell(item:Dictionary,forge:int) -> bool:
	return not item.is_empty() and item.BindType<3 and not (item.IsEquip and forge>0)

func count(id:int) -> int:
	var total := 0
	for row in entries:
		if row[2]==id:
			total += row[9]
	return total

static func weapon(record:Dictionary,items:Dictionary) -> Dictionary:
	if record.is_empty() or not items.has(str(record[16])):
		return {}
	return {2:record[16],4:record[17],13:record[26],9:1}

static func usable(item:Dictionary) -> bool:
	return item.get("IsMedicine",false) or item.get("IsScriptItem",false)

static func coupon(item:Dictionary) -> bool:
	var kind := int(item.get("ParticularType",-1))
	return kind>=1550 and kind<=1554

var refined := {}

func set_recipes(recipes:Array):
	refined.clear()
	for recipe in recipes:
		refined[int(recipe.ProductEquipID)] = true

func is_refined(item:Dictionary) -> bool:
	return not item.is_empty() and refined.has(int(item.ItemID))

func limit(item:Dictionary) -> int:
	if item.Level<=3:
		return 4
	if item.Level<=6:
		return 8
	if item.Level<=8:
		return 12
	if item.Level<=9:
		return 14
	return 16 if item.IsArtifact or is_refined(item) else 14

static func enhanceable(item:Dictionary) -> bool:
	return item.DetailType>=1 and item.DetailType<=11
