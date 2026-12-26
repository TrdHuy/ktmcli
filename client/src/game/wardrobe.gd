extends RefCounted

const SLOW_MS := 5000
var cache := {}
var poses := {}
var pending := ""
var request := {}
var failed := {}
var generation := 0

func reset():
	cancel()
	cache.clear()
	poses.clear()

# A map change drops the loads of the old scene. Decoded poses stay, so the
# character arrives in the clothes it left with (#282).
func cancel():
	generation += 1
	pending = ""
	request = {}
	failed.clear()

static func pose_key(skin:Dictionary,male:bool,direction:int,action:String) -> String:
	var riding:bool = skin.get("IsRiding",not skin.Rider.is_empty())
	return str([male,skin.Armor,skin.Weapon,skin.Head,skin.Mantle,skin.Rider,riding,direction,action])

# The last load of this pose failed and it is not time to retry.
func unavailable(skin:Dictionary,male:bool,direction:int,action:String) -> bool:
	return Time.get_ticks_msec()<failed.get(pose_key(skin,male,direction,action),0)

func select(skin:Dictionary,male:bool,direction:int,action:String) -> String:
	# Empty action and unassigned facing are not a load attempt. Leave
	# the current playback and any pending request untouched.
	if direction<0 or direction>=8 or action.is_empty() or action=="None":
		return ""
	var key := pose_key(skin,male,direction,action)
	if cache.has(key):
		return key
	if not pending and Time.get_ticks_msec()>=failed.get(key,0):
		pending = key
		request = {"key":key,"generation":generation,"skin":skin.duplicate(),"sex":"Male" if male else "Female",
			"direction":direction,"action":action,"asked":Time.get_ticks_msec()}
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
	# The actor holds its last pose meanwhile. Name the pose for the console (#245).
	var waited:int = Time.get_ticks_msec()-job.get("asked",Time.get_ticks_msec())
	if waited>=SLOW_MS:
		print("OUTFIT_SLOW ",job.key," ms=",waited)
	if not frames:
		if not failed.has(job.key):
			print("OUTFIT_FAILED ",job.key)
		failed[job.key] = Time.get_ticks_msec()+5000
		return
	failed.erase(job.key)
	if cache.size()>=24:
		var oldest:String = cache.keys()[0]
		cache.erase(oldest)
		poses.erase(oldest)
	poses[job.key] = data.action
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
	# Each sprite track advances by ordinal. Its own frame ID selects the
	# sorting rule, not the frame ID of the body in a different bundle.
	var frames := []
	for pieces in data.parts.Armor.frames.values():
		if pieces.has(5):
			frames.append([])
	for part in data.parts.values():
		var offsets := {}
		var ids:Array = part.frames.keys()
		ids.sort()
		for id in ids:
			var rule = layers.get(str(id&255),dirs.get(str(direction),fallback))
			if not rule is Array:
				return []
			var pieces:Dictionary = part.frames[id]
			for idx in pieces:
				var position:int = offsets.get(idx,0)
				if position>=frames.size():
					continue
				offsets[idx] = position+1
				var rank:int = rule.find(float(idx))
				if rank<0:
					rank = fallback.find(float(idx))
				frames[position].append([rank,part.image,pieces[idx],int(idx)])
	for frame in frames:
		frame.sort_custom(func(a,b): return a[0]<b[0])
	return frames
