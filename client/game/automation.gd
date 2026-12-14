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
