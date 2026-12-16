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
var gear_mode := str(ProjectSettings.get_setting("ktmcore/gear","script"))
var gear_core:RefCounted
var gear_mismatches := 0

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
	gear_core = null
	if gear_mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmRating"):
			gear_core = ClassDB.instantiate(&"KtmRating") as RefCounted
		if gear_core:
			gear_core.configure(data)
		else:
			push_error("KTM_GEAR missing extension")

func mismatch(stage:String):
	gear_mismatches += 1
	push_error("KTM_GEAR mismatch "+stage)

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
	if gear_core and not item.is_empty():
		var candidate:String = gear_core.label(item,forge,enhance)
		if gear_mode=="native":
			return candidate
		var reference := script_label(item,forge,enhance)
		if candidate!=reference:
			mismatch("label")
		return reference
	return script_label(item,forge,enhance)

func script_label(item:Dictionary,forge:int,enhance:=true) -> String:
	if item.is_empty():
		return ""
	var name:String = item.Name
	var last := suffix(item.get("HiddenProp",[]))
	if last.is_empty():
		last = suffix(item.get("GreenProp",[]))
	if not last.is_empty():
		name += " - "+last
	if item.IsEquip and enhance and item.DetailType<=11:
		name += " +%d"%forge if forge>0 else " - Chưa cường hóa"
	return name

func adjusted(item:Dictionary,forge:int) -> float:
	if gear_core:
		var candidate:float = gear_core.adjusted(item,forge)
		if gear_mode=="native":
			return candidate
		var reference := script_adjusted(item,forge)
		if candidate!=reference:
			mismatch("adjusted")
		return reference
	return script_adjusted(item,forge)

func script_adjusted(item:Dictionary,forge:int) -> float:
	var total:float = item.ItemValue
	var props:Array = item.get("GreenProp",[])+item.get("HiddenProp",[])
	var amounts := {}
	for i in props.size():
		var rule := modifier(props[i])
		if not rule.is_empty():
			var rate:float = positions.get(float(i+1),{}).get("Value",10000)/100.0
			amounts[i] = floorf(rate*rule.ItemValue)
			total += amounts[i]
	for i in amounts:
		var source:Dictionary = sources.get(props[i].MagicName,{})
		if source.is_empty():
			continue
		var k := int(source.Index)
		for j in amounts:
			var values:Array = destinations.get(props[j].MagicName,{}).get("ListValue",[])
			if k<0 or k>=values.size():
				continue
			var rate:float = (sqrt(values[k])/10.0-1)*props[i].MagicLevel*props[j].MagicLevel/400.0
			total += floorf((amounts[i]+amounts[j])*rate)
	var type_rate:float = by_type.get(item.DetailType,{}).get("Value",0)
	var level_rate:float = by_level.get(item.Level,{}).get("Value",0)
	var addition := 0.0
	for times in enhancements:
		if times>=0 and times<=forge:
			addition += enhancements[times].Value
	total = floorf(total/100.0*level_rate)
	return floorf(total/100.0*type_rate)+floorf(addition/100.0*type_rate)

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
	if gear_core:
		var candidate:Dictionary = gear_core.calculate(item,forge,params)
		if gear_mode=="native":
			return candidate
		var reference := script_calculate(item,forge,params)
		if candidate!=reference:
			mismatch("calculate")
		return reference
	return script_calculate(item,forge,params)

func script_calculate(item:Dictionary,forge:int,params:Dictionary) -> Dictionary:
	var total:float = item.ItemValue
	if item.DetailType<=11:
		total = script_adjusted(item,forge)
	elif item.DetailType==16:
		for key in [0,1]:
			var pair := signet_fields(params,key)
			if pair.size()<2:
				break
			var level:Dictionary = levels.get(str(pair[0]-1),{})
			if level.is_empty():
				break
			total += level.Value
	var star := 0.0
	var column := "EQUIP_LEVEL_%d"%item.Level
	for row in prices.List_Equip_StarLevel:
		if row.EQUIP_DETAIL_TYPE==item.DetailType and row.has(column) and total>=row[column]:
			star = row.STAR_LEVEL
	var result:Dictionary = stars.get(star,{}).duplicate()
	if not result.is_empty():
		result.Value = total
	return result

# Convert to single precision before dividing. The tooltip pads the shortest
# decimal representation that round-trips to that float to four places.
static func wealth_text(points:int) -> String:
	var mode := str(ProjectSettings.get_setting("ktmcore/gear","script"))
	if mode in ["native","compare"] and ClassDB.class_exists(&"KtmRating"):
		var candidate:String = ClassDB.class_call_static(&"KtmRating",&"wealth_text",points)
		if mode=="native":
			return candidate
		var reference := script_wealth_text(points)
		if candidate!=reference:
			push_error("KTM_GEAR mismatch wealth")
		return reference
	return script_wealth_text(points)

static func script_wealth_text(points:int) -> String:
	var scaled := Vector2(points,0).x/10000.0
	var single := Vector2(scaled,0).x
	for place in [1.0,10.0,100.0,1000.0]:
		var exact:float = single*place
		# Equal-distance decimal strings use the one with an even last digit.
		var nearest := roundf(exact)
		if absf(exact-nearest)==0.5 and int(nearest)%2!=0:
			nearest = 2*exact-nearest
		var candidate:float = nearest/place
		if Vector2(candidate,0).x==single:
			return "%.4f"%candidate
	return "%.4f"%single

func color(item:Dictionary,forge:int,params:Dictionary) -> Color:
	if not item.IsEquip:
		return Color.WHITE
	return score_color(calculate(item,forge,params))

func score_color(score:Dictionary) -> Color:
	if score.is_empty():
		return Color("78ff1f")
	return Color(COLORS.get(score.NameColor,"ffffff"))
