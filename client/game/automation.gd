extends RefCounted

const Quick = preload("res://game/quickbar.gd")

static func crystal_level(id:int) -> int:
	if id>=183 and id<=194:
		return id-182
	if id>=385 and id<=396:
		return id-384
	return 0

static func crystal_allowed(id:int,minimum:int) -> bool:
	var grade := crystal_level(id)
	return grade>0 and grade>=minimum

static func selections(ids,learned,skills:Dictionary) -> Array:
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
