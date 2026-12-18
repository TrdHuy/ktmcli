extends RefCounted

static var bag_core := KtmBag.new()

static func make(id:int,values:Array,types:=[0,0,0]) -> Dictionary:
	return {"id":id,"values":values.duplicate(),"types":types.duplicate()}

static func copy(a:Dictionary) -> Dictionary:
	return a.duplicate(true)

static func text(a:Dictionary) -> String:
	return "{%d, %d, %d}"%a.values if a.values!=null else "{N/A}"

# ktmcore/scene: comparison and arithmetic come from ktmcore state/inventory.
static func same(a,b) -> bool:
	return bag_core.same(a,b)

static func different(a,b) -> bool:
	return bag_core.different(a,b)

static func combine(a,op:String,b):
	return bag_core.combine(a,op,b)
