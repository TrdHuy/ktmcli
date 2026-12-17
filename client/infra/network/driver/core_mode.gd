extends RefCounted

# Per-area switch for the optional ktmcore bridge, set in project.godot by
# native/runtime.py. script: GDScript only. compare: run both, report any
# difference and keep the GDScript result. native: use the C++ result.
static var shared := {}

static func mode(area:String) -> String:
	return str(ProjectSettings.get_setting("ktmcore/"+area,"script"))

# A new bridge instance for a stateful driver.
static func create(area:String,type:StringName) -> RefCounted:
	if mode(area)=="script":
		return null
	if not ClassDB.class_exists(type):
		push_error("KTM_%s missing extension"%area.to_upper())
		return null
	return ClassDB.instantiate(type)

# One stateless bridge per area and class for static helpers.
static func stateless(area:String,type:StringName) -> RefCounted:
	var key := "%s/%s"%[area,type]
	if not shared.has(key):
		shared[key] = create(area,type)
	return shared[key]

static func check(area:String,part:String,actual,expected):
	if actual!=expected:
		push_error("KTM_%s mismatch %s"%[area.to_upper(),part])

# Stateless calls: GDScript, the C++ core, or both with a mismatch report.
static func route(area:String,type:StringName,part:String,native:Callable,script:Callable):
	var bridge := stateless(area,type)
	if bridge and mode(area)=="native":
		return native.call(bridge)
	var original = script.call()
	if bridge:
		check(area,part,native.call(bridge),original)
	return original
