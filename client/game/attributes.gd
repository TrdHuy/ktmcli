extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

static func make(id:int,values:Array,types:=[0,0,0]) -> Dictionary:
	return {"id":id,"values":values.duplicate(),"types":types.duplicate()}

static func copy(a:Dictionary) -> Dictionary:
	return a.duplicate(true)

static func text(a:Dictionary) -> String:
	return "{%d, %d, %d}"%a.values if a.values!=null else "{N/A}"

# ktmcore/scene: comparison and arithmetic come from ktmcore state/inventory.
static func same(a,b) -> bool:
	return Core.route("scene",&"KtmBag","attribute same",func(core): return core.same(a,b),script_same.bind(a,b))

static func different(a,b) -> bool:
	return Core.route("scene",&"KtmBag","attribute different",func(core): return core.different(a,b),script_different.bind(a,b))

static func combine(a,op:String,b):
	return Core.route("scene",&"KtmBag","attribute combine",func(core): return core.combine(a,op,b),script_combine.bind(a,op,b))

static func script_same(a,b) -> bool:
	if a==null or b==null:
		return a==null and b==null
	return a.id==b.id and a.values==b.values

# Unity defines inequality independently. Different attribute IDs satisfy neither comparison.
static func script_different(a,b) -> bool:
	if a==null or b==null:
		return (a==null)!=(b==null)
	return a.id==b.id and a.values!=b.values

static func script_combine(a,op:String,b):
	if a==null or b==null:
		return null
	if b is Dictionary and b.id!=a.id:
		return null
	var result := []
	for i in 3:
		var x := int(a.values[i])
		var y := int(b.values[i]) if b is Dictionary else int(b)
		var value:int
		match op:
			"+": value = x+y
			"-": value = x-y
			"*": value = x*y
			"/":
				if y==0 or (x==-2147483648 and y==-1):
					return null
				@warning_ignore("integer_division")
				value = x/y
			_: return null
		result.append((value<<32)>>32)
	return make(a.id,result)
