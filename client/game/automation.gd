extends RefCounted

const Quick = preload("res://game/quickbar.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const Spells = preload("res://game/spells.gd")
const Consumables = preload("res://game/consumables.gd")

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
	return Core.route("gameplay",&"KtmAutomation","crystal level",func(core): return core.crystal_level(id),
		script_crystal_level.bind(id))

static func script_crystal_level(id:int) -> int:
	if id>=183 and id<=194:
		return id-182
	if id>=385 and id<=396:
		return id-384
	return 0

static func crystal_allowed(id:int,minimum:int) -> bool:
	return Core.route("gameplay",&"KtmAutomation","crystal allowed",func(core): return core.crystal_allowed(id,minimum),
		script_crystal_allowed.bind(id,minimum))

static func script_crystal_allowed(id:int,minimum:int) -> bool:
	var grade := script_crystal_level(id)
	return grade>0 and grade>=minimum

static func selections(ids,learned,skills:Dictionary) -> Array:
	return Core.route("gameplay",&"KtmAutomation","auto selections",func(core):
		return core.selections(ids,learned,book_for(skills)),script_selections.bind(ids,learned,skills))

static func script_selections(ids,learned,skills:Dictionary) -> Array:
	var result := []
	if not ids is Array:
		return result
	var levels := {}
	if learned is Array:
		for row in learned:
			if not levels.has(row[2]):
				levels[row[2]] = Quick.level(row)
	for id in ids:
		var skill:Dictionary = skills.get(str(id),{})
		var valid:bool = skill and levels.get(id,0)>0 and skill.Type!=3 and not skill.IsArua
		result.append(id if valid else -1)
	return result

# Applying saved slots resolves the chosen IDs against the skill table.
# The stricter checks in selections() belong to initial role loading.
static func applied(ids,skills:Dictionary) -> Array:
	return Core.route("gameplay",&"KtmAutomation","auto applied",func(core):
		return core.applied(ids,book_for(skills)),script_applied.bind(ids,skills))

static func script_applied(ids,skills:Dictionary) -> Array:
	var result := []
	if ids is Array:
		for id in ids.slice(0,5):
			result.append(id if skills.has(str(id)) else -1)
	return result

static func spell(id:int,skill:Dictionary,icons:Dictionary) -> Dictionary:
	return {"id":id,"title":skill.Name,"icon":icons.get(skill.Icon,[])}

static func medicine(id:int,item:Dictionary,sheets:Dictionary) -> Dictionary:
	var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
	return {"id":id,"title":item.Name,"icon":sheets.get(key,[])}

static func choices(learned,skills:Dictionary,icons:Dictionary,weapon:Dictionary,faction:int,route:int,
		items:Dictionary,bag:Array,sheets:Dictionary,config:Dictionary={}) -> Dictionary:
	return Core.route("gameplay",&"KtmAutomation","auto choices",func(core):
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
		var picked:Dictionary = core.choices(learned,book_for(skills),[faction,route,weapon.get("Category"),not weapon.is_empty()],
			known,directory,Consumables.stock(bag),saved)
		var result := {"skills":picked.skills.map(func(id): return spell(id,skills[str(id)],icons)),
			"hp":picked.hp.map(func(id): return medicine(id,items[str(id)],sheets)),
			"mp":picked.mp.map(func(id): return medicine(id,items[str(id)],sheets)),"saved":{"skills":{},"hp":{},"mp":{}}}
		for id in picked.saved_skills:
			result.saved.skills[id] = spell(id,skills[str(id)],icons)
		for kind in ["hp","mp"]:
			for id in picked["saved_"+kind]:
				result.saved[kind][id] = medicine(id,items[str(id)],sheets)
		return result,
		script_choices.bind(learned,skills,icons,weapon,faction,route,items,bag,sheets,config))

static func script_choices(learned,skills:Dictionary,icons:Dictionary,weapon:Dictionary,faction:int,route:int,
		items:Dictionary,bag:Array,sheets:Dictionary,config:Dictionary={}) -> Dictionary:
	var result := {"skills":[],"hp":[],"mp":[],"saved":{"skills":{},"hp":{},"mp":{}}}
	if learned is Array:
		for row in learned:
			var skill:Dictionary = skills.get(str(row[2]),{})
			if row[3]>0 and skill and not skill.IsArua and Quick.usable(skill,weapon,faction,route):
				result.skills.append(spell(row[2],skill,icons))
	var owned := {}
	for row in bag:
		if row[9]>0:
			owned[str(row[2])] = true
	# The picker follows the order of the medicine directory, not bag slots.
	for id in items:
		if not owned.has(id):
			continue
		var item:Dictionary = items[id]
		if not item.get("MedicineProp") is Array:
			continue
		for pair in [["hp","lifepotion_v"],["mp","manapotion_v"]]:
			if item.MedicineProp.any(func(stat): return stat.MagicName==pair[1]):
				result[pair[0]].append(medicine(int(id),item,sheets))
	# Previously assigned slots render even if absent from today's picker.
	if config:
		for slots in [config[1][11],config[3][4]]:
			if slots is Array:
				for id in slots.slice(0,5):
					if skills.has(str(id)):
						result.saved.skills[id] = spell(id,skills[str(id)],icons)
		for pair in [["hp",12],["mp",13]]:
			var id:int = config[1][pair[1]]
			if items.has(str(id)):
				result.saved[pair[0]][id] = medicine(id,items[str(id)],sheets)
	return result
