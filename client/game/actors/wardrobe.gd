extends RefCounted

var cache := {}
var pending := ""
var request := {}
var failed := {}
var generation := 0

func reset():
	generation += 1
	cache.clear()
	pending = ""
	request = {}
	failed.clear()

func select(skin:Dictionary,male:bool,direction:int,action:String) -> String:
	var key := str([male,skin.Armor,skin.Weapon,skin.Head,skin.Mantle,skin.Rider,direction,action])
	if cache.has(key):
		return key
	if not pending and Time.get_ticks_msec()>=failed.get(key,0):
		pending = key
		request = {"key":key,"generation":generation,"skin":skin,"sex":"Male" if male else "Female",
			"direction":direction,"action":action}
	return ""

func take() -> Dictionary:
	var next := request
	request = {}
	return next

func complete(job:Dictionary,data:Dictionary):
	if job.generation!=generation or job.key!=pending:
		return
	pending = ""
	var frames := assemble(data,job.direction)
	if not frames:
		failed[job.key] = Time.get_ticks_msec()+5000
		return
	failed.erase(job.key)
	if cache.size()>=24:
		cache.erase(cache.keys()[0])
	cache[job.key] = frames

static func assemble(data:Dictionary,direction:int) -> Array:
	if not data or not data.parts.has("Armor"):
		return []
	var order:Dictionary = data.order
	var defaults = order.DEFAULT.get("Dirs",{})
	var action = order.get(data.action,{})
	if not defaults is Dictionary or not action is Dictionary or not defaults.get(str(direction)) is Array:
		return []
	var fallback:Array = defaults[str(direction)]
	var layers = action.get("Layers",{})
	var dirs = action.get("Dirs",{})
	if not layers is Dictionary or not dirs is Dictionary:
		return []
	var frames := []
	var ids:Array = data.parts.Armor.frames.keys()
	ids.sort()
	for id in ids:
		var rule = layers.get(str(id&255),dirs.get(str(direction),fallback))
		if not rule is Array:
			return []
		var frame := []
		for part in data.parts.values():
			var pieces:Dictionary = part.frames.get(id,{})
			for idx in pieces:
				var rank:int = rule.find(float(idx))
				if rank<0:
					rank = fallback.find(float(idx))
				frame.append([rank,part.image,pieces[idx],int(idx)])
		frame.sort_custom(func(a,b): return a[0]<b[0])
		frames.append(frame)
	return frames
