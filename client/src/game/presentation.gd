extends RefCounted

# Loại vũ khí phát sáng ở cả hai tay, giống BOTH trong stage/equipment_glow.gd.
const BOTH_HANDS := [11,16,22,23]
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
	# The default color table is also used by hammers. It must not
	# replace the category used to decide which hand gets the effect.
	var both := category in BOTH_HANDS
	return {"category":category if both or table.has(str(category)) else -1,"threshold":int(detail.BodyGlowThreshold),
		"from":Color(Color.html(detail.BodyGlowColorFrom),detail.BodyAlpha),
		"to":Color(Color.html(detail.BodyGlowColorTo),detail.BodyAlpha),
		"star":Color(Color.html(detail.StarColor),detail.StarAlpha)}

static func glowing(look:Dictionary) -> bool:
	return not look.is_empty() and look.star.a>0

static func voice(cues:Dictionary,female:bool,pose:String) -> String:
	var by_pose:Dictionary = cues.female if female else cues.male
	return by_pose.get(pose.trim_prefix("Female-"),{}).get("SoundName","")

static func wardrobe(parts:Dictionary,items:Dictionary,male:bool,ids:Array,mounted:bool) -> Dictionary:
	var sex := "Male" if male else "Female"
	var result := {}
	for i in 5:
		var slot:String = ["Armor","Weapon","Head","Mantle","Rider"][i]
		var table:Dictionary = parts.get(slot if i==4 else sex+slot,{})
		var item:Dictionary = items.get(str(ids[i]),{}) if i<ids.size() else {}
		var code:int = item.get("ResMale" if male or i==4 else "ResFemale",-1)
		var base:String = table.get("0","") if i<3 else ""
		result[slot] = table.get(str(code),base) if i<4 or mounted else ""
	# Mount state arrives independently of the horse item or its sprite table.
	if mounted:
		result.IsRiding = true
	return result
