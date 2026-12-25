extends RefCounted

const Attributes = preload("res://game/attributes.gd")
var data:Dictionary
var resolver:RefCounted
var reported := false
var native_book:RefCounted

func _init(source:Dictionary):
	data = source

# The same data loaded once into ktmcore, for gameplay bindings; null when the
# data cannot be read.
func core_book() -> RefCounted:
	if not native_book:
		native_book = KtmSpellBook.new()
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
	if not learned is Array or learned.is_empty():
		return {}
	if not resolver:
		resolver = KtmSkillSupport.new()
		if not resolver or not resolver.configure(data.skills,data.curves,data.get("enchant",{})):
			push_error("KTM_SKILLS invalid configuration")
			resolver = null
			return {}
	var result:Dictionary = resolver.resolve(learned,faction,route)
	if not result.is_empty() and not reported:
		print("KTM_SKILLS native bonus")
		reported = true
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
