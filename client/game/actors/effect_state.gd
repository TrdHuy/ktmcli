extends RefCounted

const PERIOD := 0.2

static func due(job:Dictionary,dt:float) -> bool:
	var elapsed:float = job.get("sample_age",0.0)+dt
	if elapsed<PERIOD and not is_equal_approx(elapsed,PERIOD):
		job.sample_age = elapsed
		return false
	job.sample_age = 0.0
	return true

# Flying and exploding effects use their own location, even when following a target.
static func terrain(job:Dictionary,dt:float,zones:PackedByteArray,side:int):
	if not due(job,dt) or side<=0 or zones.size()!=side*side:
		return
	var cell := Vector2i(job.point/20.0)
	if Rect2i(0,0,side,side).has_point(cell):
		job.alpha = 0.5 if zones[cell.x*side+cell.y]&1 else 1.0

# Attached effects copy opacity only. Status colors belong to the owner's model.
static func attached(job:Dictionary,dt:float,hide:bool,owner_alpha:float) -> bool:
	if not job.has("hidden"):
		job.hidden = hide
	if due(job,dt):
		job.alpha = owner_alpha
		if job.hidden and not hide:
			job.age = 0.0
			job.erase("slot")
		job.hidden = hide
	return not job.hidden

# Each sprite waits a full interval. A slow update never skips a sprite.
# On repeat, hold the last sprite through the extra yield before frame zero.
static func sample(job:Dictionary,count:int,looping:bool,dt:float,duration:=1.0) -> int:
	if count<=0:
		return -1
	var slot:int = job.get("slot",-1)
	if slot<0 or job.age+0.000001>=job.next_frame:
		slot += 1
		if slot>=count:
			if not looping:
				return -1
			slot = -1
		job.slot = slot
		job.next_frame = job.age+duration/count
	job.age += dt
	return count-1 if slot<0 else slot

static func frame(job:Dictionary,point:Vector2,clip:Dictionary,index:int,ground:=false) -> Dictionary:
	return {"effect":true,"point":point,"ground":ground,"rect":clip.frames[index],
		"image":clip.image,"tint":Color(1,1,1,job.get("alpha",1.0))}

static func enqueue(units:Array,effects:Array,origin:Vector2):
	for effect in effects:
		var point:Vector2 = origin+effect.point*Vector2(1,-1)
		# Resolve the body layer relative to an actor at the same Y without moving the art.
		point.y += -0.09 if effect.ground else 0.09
		units.append([point,effect])
