extends RefCounted

const SLOW_MS := 5000
# Dáng không ai hỏi trong IDLE_MS là không còn được vẽ, chỉ dáng đó mới được bỏ, lâu nhất không dùng bỏ trước (KiemTheMobile#364).
# Dáng thôi vẽ còn được giữ SPARE_MS để đổi qua lại giữa đứng, chạy, đánh không phải nạp lại; SPARE dáng cuối giữ lâu hơn nữa.
const IDLE_MS := 1000
const SPARE_MS := 10000
const SPARE := 24
# Trần bộ nhớ tính bằng byte hình đã giải nén, cộng POSE_COST cho bảng khung hình của mỗi dáng.
const POSE_COST := 128<<10
const LIMIT := 128<<20
const SMALL_LIMIT := 64<<20
const SMALL_DEVICE := 3500<<20
var limit := memory_limit(physical_memory())
var bytes := 0
# Dáng -> lần cuối có người vẽ, xếp từ lâu nhất tới mới nhất.
var used := {}
# Dáng nhân vật của mình từng mặc: không bị chặn bởi trần và được giữ khi sang bản đồ.
var own := {}
# Mã hình -> [số dáng đang giữ, byte]. Nhiều dáng dùng chung một hình thì chỉ tính một lần.
var sheets := {}
var contents := {}
var trimmed := 0
var cache := {}
var poses := {}
var pending := ""
var request := {}
var failed := {}
var generation := 0

# Số byte RAM của máy, -1 khi không biết. OS.get_memory_info() trả -1 trên Android nên phải hỏi hệ thống.
static func physical_memory() -> int:
	if OS.get_name()=="Android" and Engine.has_singleton("JavaClassWrapper"):
		var classes = Engine.get_singleton("JavaClassWrapper")
		var system = classes.wrap("android.system.Os")
		var names = classes.wrap("android.system.OsConstants")
		if system!=null and names!=null:
			return int(system.sysconf(names._SC_PHYS_PAGES))*int(system.sysconf(names._SC_PAGESIZE))
	return OS.get_memory_info().get("physical",-1)

# Máy ít RAM và trình duyệt (không báo số RAM) dùng trần nhỏ.
static func memory_limit(physical:int) -> int:
	return LIMIT if physical>=SMALL_DEVICE else SMALL_LIMIT

func reset():
	own.clear()
	cancel()
	cache.clear()
	poses.clear()
	used.clear()

# A map change drops the loads of the old scene and the poses of its crowd.
# The leader's decoded poses stay, so the character arrives in the clothes it
# left with (#282).
func cancel():
	for key in cache.keys():
		if not own.has(key):
			drop(key)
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

# Dùng lại dáng cũ trong lúc chờ dáng mới. Đã chạm trần thì không giữ chỗ cho dáng cũ, để dáng mới có chỗ nạp.
func held(key:String) -> Array:
	if cache.has(key) and bytes<limit:
		touch(key)
	return cache.get(key,[])

func touch(key:String):
	used.erase(key)
	used[key] = Time.get_ticks_msec()

# Mọi dáng đang giữ đều đang được vẽ và đã chạm trần: không nhận thêm dáng của người khác.
func crowded() -> bool:
	return bytes>=limit and not idlest(Time.get_ticks_msec())

# Dáng lâu nhất không dùng, "" khi dáng nào cũng đang được vẽ.
func idlest(now:int) -> String:
	for key in used:
		return key if used[key]<now-IDLE_MS else ""
	return ""

func drop(key:String):
	for id in contents.get(key,[]):
		sheets[id][0] -= 1
		if not sheets[id][0]:
			bytes -= sheets[id][1]
			sheets.erase(id)
	if contents.erase(key):
		bytes -= POSE_COST
	for table in [cache,poses,used,own]:
		table.erase(key)

func trim(now:int):
	trimmed = now
	while bytes>limit or cache.size()>SPARE:
		var key := idlest(now)
		if not key or (bytes<=limit and now-used[key]<SPARE_MS):
			return
		drop(key)

func keep(key:String,parts:Dictionary):
	var ids := {}
	for part in parts.values():
		var image = part.image
		if not image is Texture2D or ids.has(image.get_instance_id()):
			continue
		var id:int = image.get_instance_id()
		ids[id] = true
		if not sheets.has(id):
			var size:int = image.get_width()*image.get_height()
			if not (image is ImageTexture and image.get_format()==Image.FORMAT_ASTC_4x4):
				size *= 4
			sheets[id] = [0,size]
			bytes += size
		sheets[id][0] += 1
	contents[key] = ids.keys()
	bytes += POSE_COST

# other là hình của người khác, chịu trần bộ nhớ.
func select(skin:Dictionary,male:bool,direction:int,action:String,other:=false) -> String:
	# Empty action and unassigned facing are not a load attempt. Leave
	# the current playback and any pending request untouched.
	if direction<0 or direction>=8 or action.is_empty() or action=="None":
		return ""
	var key := pose_key(skin,male,direction,action)
	if cache.has(key):
		touch(key)
		if not other:
			own[key] = true
		return key
	if other and crowded():
		return ""
	if not pending and Time.get_ticks_msec()>=failed.get(key,0):
		pending = key
		request = {"key":key,"generation":generation,"skin":skin.duplicate(),"sex":"Male" if male else "Female",
			"direction":direction,"action":action,"asked":Time.get_ticks_msec()}
	return ""

func take() -> Dictionary:
	var now := Time.get_ticks_msec()
	if now-trimmed>=IDLE_MS:
		trim(now)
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
	poses[job.key] = data.action
	cache[job.key] = frames
	touch(job.key)
	keep(job.key,data.parts)
	trim(used[job.key])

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
