extends RefCounted

const Spells = preload("res://game/spells.gd")
const Consumables = preload("res://game/consumables.gd")
static var automation_core := KtmAutomation.new()

# ktmcore/gameplay: crystal grades, saved skill checks and the pickers come
# from ktmcore gameplay/spells. These take the skill table alone, so the
# core book for the last table seen is kept here, rebuilt when it changes.
static var table_hash := 0
static var table_book:RefCounted

static func book_for(skills:Dictionary) -> RefCounted:
	var current := skills.hash()
	if current!=table_hash or not table_book:
		table_hash = current
		table_book = Spells.new({"skills":skills,"curves":{}}).core_book()
	return table_book

static func crystal_level(id:int) -> int:
	return automation_core.crystal_level(id)

static func crystal_allowed(id:int,minimum:int) -> bool:
	return automation_core.crystal_allowed(id,minimum)

static func selections(ids,learned,skills:Dictionary) -> Array:
	return automation_core.selections(ids,learned,book_for(skills))

# Applying saved slots resolves the chosen IDs against the skill table.
# The stricter checks in selections() belong to initial role loading.
static func applied(ids,skills:Dictionary) -> Array:
	return automation_core.applied(ids,book_for(skills))

static func spell(id:int,skill:Dictionary,icons:Dictionary) -> Dictionary:
	return {"id":id,"title":skill.Name,"icon":icons.get(skill.Icon,[])}

static func medicine(id:int,item:Dictionary,sheets:Dictionary) -> Dictionary:
	var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
	return {"id":id,"title":item.Name,"icon":sheets.get(key,[])}

static func choices(learned,skills:Dictionary,icons:Dictionary,weapon:Dictionary,faction:int,route:int,
		items:Dictionary,bag:Array,sheets:Dictionary,config:Dictionary={}) -> Dictionary:
	var directory := []
	var known := []
	for id in items:
		var item:Dictionary = items[id]
		if item.get("MedicineProp") is Array:
			var hp:bool = item.MedicineProp.any(func(stat): return stat.MagicName=="lifepotion_v")
			var mp:bool = item.MedicineProp.any(func(stat): return stat.MagicName=="manapotion_v")
			if hp or mp:
				directory.append([int(id),hp,mp])
				known.append(int(id))
	var saved = null
	if config:
		saved = [config[1][11],config[3][4],config[1][12],config[1][13]]
		for id in saved.slice(2):
			if items.has(str(id)):
				known.append(id)
	var picked:Dictionary = automation_core.choices(learned,book_for(skills),[faction,route,weapon.get("Category"),not weapon.is_empty()],
		known,directory,Consumables.stock(bag),saved)
	var result := {"skills":picked.skills.map(func(id): return spell(id,skills[str(id)],icons)),
		"hp":picked.hp.map(func(id): return medicine(id,items[str(id)],sheets)),
		"mp":picked.mp.map(func(id): return medicine(id,items[str(id)],sheets)),"saved":{"skills":{},"hp":{},"mp":{}}}
	for id in picked.saved_skills:
		result.saved.skills[id] = spell(id,skills[str(id)],icons)
	for kind in ["hp","mp"]:
		for id in picked["saved_"+kind]:
			result.saved[kind][id] = medicine(id,items[str(id)],sheets)
	return result
