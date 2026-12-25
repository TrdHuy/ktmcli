extends RefCounted

static var effect_state_core := KtmEffectState.new()

static func due(job:Dictionary,dt:float) -> bool:
	return effect_state_core.due(job,dt)

# Flying and exploding effects use their own location, even when following a target.
static func terrain(job:Dictionary,dt:float,zones:PackedByteArray,side:int):
	effect_state_core.terrain(job,dt,zones,side)

# Attached effects copy opacity only. Status colors belong to the owner's model.
static func attached(job:Dictionary,dt:float,hide:bool,owner_alpha:float) -> bool:
	return effect_state_core.attached(job,dt,hide,owner_alpha)

# Each sprite waits a full interval. A slow update never skips a sprite.
# On repeat, hold the last sprite through the extra yield before frame zero.
static func sample(job:Dictionary,count:int,looping:bool,dt:float,duration:=1.0) -> int:
	return effect_state_core.sample(job,count,looping,dt,duration)

static func frame(job:Dictionary,point:Vector2,clip:Dictionary,index:int,ground:=false) -> Dictionary:
	return {"effect":true,"point":point,"ground":ground,"rect":clip.frames[index],
		"image":clip.image,"tint":Color(1,1,1,job.get("alpha",1.0))}

static func enqueue(units:Array,effects:Array,origin:Vector2):
	for effect in effects:
		var point:Vector2 = origin+effect.point*Vector2(1,-1)
		# Resolve the body layer relative to an actor at the same Y without moving the art.
		point.y += -0.09 if effect.ground else 0.09
		units.append([point,effect])
