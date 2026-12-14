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

static func choices(learned,skills:Dictionary,icons:Dictionary,weapon:Dictionary,faction:int,route:int,
		items:Dictionary,bag:Array,sheets:Dictionary) -> Dictionary:
	var result := {"skills":[],"hp":[],"mp":[]}
	if learned is Array:
		for row in learned:
			var skill:Dictionary = skills.get(str(row[2]),{})
			if row[3]>0 and skill and not skill.IsArua and Quick.usable(skill,weapon,faction,route):
				result.skills.append({"id":row[2],"title":skill.Name,"icon":icons.get(skill.Icon,[])})
	var owned := {}
	for row in bag:
		if row[9]>0:
			owned[str(row[2])] = true
	for id in owned:
		var item:Dictionary = items.get(id,{})
		if not item.get("MedicineProp") is Array:
			continue
		for pair in [["hp","lifepotion_v"],["mp","manapotion_v"]]:
			if item.MedicineProp.any(func(stat): return stat.MagicName==pair[1]):
				var icon:Array = sheets.get(item.IconBundleDir+"/"+item.Icon,[])
				result[pair[0]].append({"id":int(id),"title":item.Name,"icon":icon})
	return result
