extends RefCounted

const ELEMENTS := {1:"Metal",2:"Wood",3:"Water",4:"Fire",5:"Earth"}

static func elements(table:Dictionary) -> Dictionary:
	var result := {}
	for id in ELEMENTS:
		var row:Dictionary = table[ELEMENTS[id]]
		result[id] = {"type":id,"name":row.Name,"icons":[row.SmallImage,row.NormalImage,row.BigImage]}
	return result

static func style(table:Dictionary,category:int,series:int,level:int) -> Dictionary:
	var groups:Dictionary = table.get(str(category),table["-1"]).EffectsBySeries
	var levels:Dictionary = groups.get(str(series),groups["0"]).EffectsByLevel
	var detail:Dictionary = levels[str(clampi(level,0,16))]
	return {"threshold":int(detail.BodyGlowThreshold),
		"from":Color(Color.html(detail.BodyGlowColorFrom),detail.BodyAlpha),
		"to":Color(Color.html(detail.BodyGlowColorTo),detail.BodyAlpha),
		"star":Color(Color.html(detail.StarColor),detail.StarAlpha)}

static func voice(cues:Dictionary,female:bool,pose:String) -> String:
	var by_pose:Dictionary = cues.female if female else cues.male
	return by_pose.get(pose.trim_prefix("Female-"),{}).get("SoundName","")
