extends RefCounted

const Attributes = preload("res://game/attributes.gd")
var data:Dictionary
var support_mode := str(ProjectSettings.get_setting("ktmcore/skill_support","script"))
var resolver:RefCounted
var reported := false
var native_book:RefCounted

func _init(source:Dictionary):
	data = source

# The same data loaded once into ktmcore, for gameplay bindings; null when the
# extension is missing or the data cannot be read.
func core_book() -> RefCounted:
	if not native_book and ClassDB.class_exists(&"KtmSpellBook"):
		native_book = ClassDB.instantiate(&"KtmSpellBook") as RefCounted
		if not native_book.configure(data):
			push_error("KTM_SPELLBOOK invalid data")
			native_book = null
	return native_book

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

# Resolve once for a tooltip, including its next-level preview and chained skills.
# A learned skill contributes at its effective byte level, never pending allocation.
func support(learned,faction:int,route:int) -> Dictionary:
	if support_mode=="script" or not learned is Array or learned.is_empty():
		return script_support(learned,faction,route)
	if not resolver:
		if ClassDB.class_exists(&"KtmSkillSupport"):
			resolver = ClassDB.instantiate(&"KtmSkillSupport") as RefCounted
		if not resolver or not resolver.configure(data.skills,data.curves,data.get("enchant",{})):
			push_error("KTM_SKILLS invalid configuration")
			resolver = null
			return script_support(learned,faction,route)
	var result:Dictionary = resolver.resolve(learned,faction,route)
	if support_mode=="compare":
		var reference := script_support(learned,faction,route)
		if reference!=result:
			push_error("KTM_SKILLS mismatch")
		result = reference
	if not result.is_empty() and not reported:
		print("KTM_SKILLS ",support_mode," bonus")
		reported = true
	return result

func script_support(learned,faction:int,route:int) -> Dictionary:
	var result := {}
	if not learned is Array:
		return result
	for row in learned:
		if row.get(3,0)<=0:
			continue
		var level := (int(row[3])+int(row.get(6,0))) & 255
		var definition := skill(row[2])
		if level<1 or not definition:
			continue
		if int(definition.get("FactionID",0)) not in [0,faction] or int(definition.get("SubID",0)) not in [0,route]:
			continue
		var curve:Dictionary = data.curves.get(definition.get("RawPropertiesConfig",""),{})
		for key in ["221","1793","1794","1795","1796","1797","1798"]:
			if not curve.has(key):
				continue
			var attrib := at_level({key:curve[key]},level)
			if not attrib:
				continue
			var values:Array = attrib[int(key)].values
			if key=="221":
				if values[1]>0:
					for target in data.get("enchant",{}).get(str(values[0]),{}).get("related",{}):
						var bonus:Dictionary = result.get_or_add(int(target),{"damage":0,"props":{}})
						merge_values(bonus.props,enchant(values[0],int(target),values[1]))
			else:
				var bonus:Dictionary = result.get_or_add(values[0],{"damage":0,"props":{}})
				bonus.damage = add_int32(bonus.damage,values[1])
	return result

static func add_int32(a:int,b:int) -> int:
	return ((a+b)<<32)>>32

# PropertyDictionary adds the three values in-place without replacing the
# original type metadata, unlike the binary attribute operator.
static func merge_values(base:Dictionary,extra:Dictionary):
	for key in extra:
		if base.has(key):
			# A tooltip can share a modifier with the book or a sibling preview.
			# Replace only this entry. Neither input's value array may be edited.
			var combined := Attributes.copy(base[key])
			for i in 3:
				combined.values[i] = add_int32(combined.values[i],extra[key].values[i])
			base[key] = combined
		else:
			base[key] = extra[key].duplicate(true)
