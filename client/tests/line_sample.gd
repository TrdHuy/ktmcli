extends RefCounted

static func bits(number):
	if number==null or is_nan(number):
		return null
	return PackedFloat32Array([number]).to_byte_array().decode_s32(0)

static func single(number:float) -> float:
	return Vector2(number,0).x

static func slope(a:Vector2,b:Vector2) -> float:
	return single((b.y-a.y)/(b.x-a.x))

static func value(a:Vector2,b:Vector2,axis:int,sample:float):
	if axis not in [0,1]:
		return null
	if a.x==b.x:
		return a.x if axis==1 else null
	if a.y==b.y:
		return a.y if axis==0 else null
	var rate := slope(a,b)
	var intercept := single(a.y-single(rate*a.x))
	if axis==0:
		return single(single(rate*sample)+intercept)
	return single(single(sample-intercept)/rate)
