extends RefCounted

const COLORS := {"green":"78ff1f","blue":"14a9ff","purple":"d82efa","orange":"ff8e3d","yellow":"fffb29"}
var modifiers := {}
var prices := {}
var levels := {}
var sources := {}
var destinations := {}
var positions := {}
var by_type := {}
var by_level := {}
var stars := {}
var enhancements := {}
var gear_core := KtmRating.new()

func index(rows:Array,key:String) -> Dictionary:
	var result := {}
	for row in rows:
		if not result.has(row[key]):
			result[row[key]] = row
	return result

func setup(data:Dictionary):
	modifiers.clear()
	levels = data.levels
	prices = data.values
	for row in data.modifiers:
		modifiers.get_or_add(row.MagicName,{}).get_or_add(int(row.Level),row)
	sources = index(prices.Magic_Combine_Def.MagicSourceDef,"MagicName")
	destinations = index(prices.Magic_Combine_Def.MagicDescDef,"MagicName")
	positions = index(prices.List_Equip_Random_Pos,"MAGIC_POS")
	by_type = index(prices.List_Equip_Type_Rate,"EquipType")
	by_level = index(prices.List_Equip_Level,"Level")
	stars = index(prices.List_StarLevelStruct,"StarLevel")
	enhancements = index(prices.List_Enhance_Value,"EnhanceTimes")
	gear_core.configure(data)

func modifier(prop:Dictionary) -> Dictionary:
	return modifiers.get(prop.MagicName,{}).get(int(prop.MagicLevel),{})

func suffix(rows:Array) -> String:
	var order := -1
	var result := ""
	for prop in rows:
		if prop.MagicName!="" and prop.Index>order:
			var rule := modifier(prop)
			if not rule.is_empty():
				order = int(prop.Index)
				result = rule.Suffix
	return result

func label(item:Dictionary,forge:int,enhance:=true) -> String:
	if item.is_empty():
		return ""
	return gear_core.label(item,forge,enhance)

func adjusted(item:Dictionary,forge:int) -> float:
	return gear_core.adjusted(item,forge)

# The tooltip keeps the first value when the second int.Parse throws.
# Rating and enhancement both require a complete pair.
static func signet_fields(params:Dictionary,track:int) -> PackedInt32Array:
	const Numbers = preload("res://game/math/values.gd")
	var values := PackedInt32Array()
	var parts := str(params.get(track,"")).split("|",true,2)
	for i in mini(parts.size(),2):
		var raw := parts[i].lstrip(Numbers.NUMERIC_SPACES).rstrip(Numbers.NUMERIC_SPACES)
		if not raw.is_valid_int():
			break
		var number := Numbers.whole(raw,32,false)
		if number==0 and not raw.trim_prefix("-").trim_prefix("+").lstrip("0").is_empty():
			break
		values.append(number)
	return values

func calculate(item:Dictionary,forge:int,params:Dictionary) -> Dictionary:
	return gear_core.calculate(item,forge,params)

# Convert to single precision before dividing. The tooltip pads the shortest
# decimal representation that round-trips to that float to four places.
static func wealth_text(points:int) -> String:
	return ClassDB.class_call_static(&"KtmRating",&"wealth_text",points)

func color(item:Dictionary,forge:int,params:Dictionary) -> Color:
	if not item.IsEquip:
		return Color.WHITE
	return score_color(calculate(item,forge,params))

func score_color(score:Dictionary) -> Color:
	if score.is_empty():
		return Color("78ff1f")
	return Color(COLORS.get(score.NameColor,"ffffff"))
