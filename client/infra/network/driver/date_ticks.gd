extends RefCounted

# protobuf-net stores UTC-independent DateTime ticks as a signed span since 1970.
const EPOCH := 621355968000000000
const LAST := 3155378975999999999
const STEPS := [864000000000,36000000000,600000000,10000000,10000,1]

static func from_fields(fields:Dictionary):
	var scale = fields.get(2,0)
	var raw = fields.get(1,0)
	if not scale is int or not raw is int or raw<0:
		return null
	var value:int = (raw>>1)^(-(raw&1))
	if scale==15:
		return LAST if value==1 else (0 if value==-1 else null)
	if scale<0 or scale>=STEPS.size():
		return null
	var unit:int = STEPS[scale]
	@warning_ignore("integer_division")
	if value< -EPOCH/unit or value>(LAST-EPOCH)/unit:
		return null
	return EPOCH+value*unit

static func to_fields(ticks:int) -> Array:
	if ticks==0 or ticks==LAST:
		return [1 if ticks==0 else 2,15]
	var delta := ticks-EPOCH
	for i in STEPS.size():
		if delta%STEPS[i]==0:
			@warning_ignore("integer_division")
			var count:int = delta/int(STEPS[i])
			return [(count<<1)^(count>>63),i]
	return []
