extends RefCounted

const Attributes = preload("res://game/attributes.gd")
var data:Dictionary

func _init(source:Dictionary):
	data = source

func skill(id:int) -> Dictionary:
	return data.skills.get(str(id),{})

func properties(id:int,level:int) -> Dictionary:
	var row := skill(id)
	if row.is_empty():
		return {}
	return at_level(data.curves.get(row.RawPropertiesConfig,{}),level)

func enchant(id:int,related:int,level:int) -> Dictionary:
	var effects:Dictionary = data.enchant.get(str(id),{}).get("related",{})
	return at_level(effects.get(str(related),{}),level)

func automatic(id:int,level:int) -> Dictionary:
	var entry:Dictionary = data.auto.get(str(id),{})
	if entry.is_empty() or level<1 or level>100:
		return {}
	var result := {}
	for key in ["CastPercent","CastSkillLevel","DelayPerCast","MaxCastCount"]:
		result[key] = int(entry[key+"ByLevel"][level-1])
	return result

func at_level(effects:Dictionary,level:int) -> Dictionary:
	var result := {}
	if level<1 or level>100:
		return result
	for key in effects:
		var values := [0,0,0]
		var types := [0,0,0]
		for field in effects[key]:
			var column:Array = effects[key][field]
			if level>=column[1]:
				values[int(field)-1] = int(column[2][level-1])
				types[int(field)-1] = int(column[0])
		result[int(key)] = Attributes.make(int(key),values,types)
	return result
