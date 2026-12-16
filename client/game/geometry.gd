extends RefCounted

const Core = preload("res://game/world/core_spatial.gd")

# World coordinates use positive Y upwards. Numbered directions start at
# south and increase towards west, unlike the pad's east-first array.
const Motion = preload("res://game/motion.gd")

static func octant(degrees:float) -> int:
	var native := Core.bridge()
	if not native:
		return script_octant(degrees)
	var actual = native.octant(degrees)
	if Core.mode=="native":
		return actual
	var expected = script_octant(degrees)
	Core.check("octant",actual,expected)
	return expected

static func script_octant(degrees:float) -> int:
	return posmod(6-floori((degrees+22.5)/45.0),8) if degrees>=22.5 and degrees<337.5 else 6

static func sector(degrees:float) -> int:
	var native := Core.bridge()
	if not native:
		return script_sector(degrees)
	var actual = native.sector(degrees)
	if Core.mode=="native":
		return actual
	var expected = script_sector(degrees)
	Core.check("sector",actual,expected)
	return expected

static func script_sector(degrees:float) -> int:
	return posmod(12-Motion.sector(degrees),16) if degrees>=11.25 and degrees<348.75 else 12

static func axis(direction:int,steps:=8) -> Vector2:
	var native := Core.bridge()
	if not native:
		return script_axis(direction,steps)
	var actual = native.axis(direction,steps)
	if Core.mode=="native":
		return actual
	var expected = script_axis(direction,steps)
	Core.check("axis",actual,expected)
	return expected

static func script_axis(direction:int,steps:=8) -> Vector2:
	if direction<0 or direction>=steps:
		return Vector2.ZERO
	return Motion.DIRECTIONS[posmod(12-direction*(16/steps),16)]

static func turn_steps(start:int,finish:int) -> Array:
	var native := Core.bridge()
	if not native:
		return script_turn_steps(start,finish)
	var actual = native.turn_steps(start,finish)
	if Core.mode=="native":
		return actual
	var expected = script_turn_steps(start,finish)
	Core.check("turn_steps",actual,expected)
	return expected

static func script_turn_steps(start:int,finish:int) -> Array:
	if mini(start,finish)<0 or maxi(start,finish)>=8:
		return []
	var gap := posmod(finish-start,8)
	# Facing north is the only half-turn that passes through west.
	var step := -1 if gap>4 or (gap==4 and start==4) else 1
	var result := []
	for i in mini(gap,8-gap):
		result.append(posmod(start+step*(i+1),8))
	return result

static func unit(vector:Vector2) -> Vector2:
	return vector.normalized() if vector.length()>0.00001 else Vector2.ZERO

static func offset(point:Vector2,vector:Vector2,distance:float) -> Vector2:
	return point+unit(vector)*distance

static func move(point:Vector2,direction:int,distance:float) -> Vector2:
	return offset(point,axis(direction),distance)

static func from_end(start:Vector2,finish:Vector2,distance:float) -> Vector2:
	var span := start.distance_to(finish)
	return start.lerp(finish,(span-distance)/span) if span>0 else Vector2(NAN,NAN)

static func rotate(vector:Vector2,degrees:float) -> Vector2:
	return vector.rotated(deg_to_rad(degrees))

static func bearing(vector:Vector2) -> float:
	return fposmod(rad_to_deg(vector.angle()),360.0)

static func angle_from(start:Vector2,finish:Vector2) -> float:
	var ray := finish-start
	return absf(rad_to_deg(ray.angle()))*(-1.0 if ray.y<0 else 1.0)

static func sweep(start:Vector2,finish:Vector2,center:=Vector2.ZERO) -> float:
	var u := unit(start-center)
	var v := unit(finish-center)
	var scale := Vector2(sqrt(u.length_squared()*v.length_squared()),0).x
	if scale==0:
		return 0.0
	var cosine := Vector2(u.dot(v)/scale,0).x
	var angle := rad_to_deg(acos(clampf(cosine,-1,1)))
	return fposmod(360-angle,360) if u.cross(v)<0 else angle

static func in_circle(point:Vector2,center:Vector2,radius:float) -> bool:
	return point.distance_to(center)<=radius

static func in_half(point:Vector2,center:Vector2,forward:Vector2,radius:float) -> bool:
	return in_circle(point,center,radius) and (point-center).dot(forward)>=0

# Preserve the product in the original sign predicate. A cross product
# changes points on axis-aligned edges and many points outside the shape.
static func negative(point:Vector2,a:Vector2,b:Vector2) -> bool:
	var u := point-b
	var v := a-b
	return u.x*v.y*v.x*u.y<0.0

static func in_triangle(point:Vector2,a:Vector2,b:Vector2,c:Vector2) -> bool:
	var first := negative(point,a,b)
	return first==negative(point,b,c) and first==negative(point,c,a)

static func in_quad(point:Vector2,a:Vector2,b:Vector2,c:Vector2,d:Vector2) -> bool:
	return in_triangle(point,a,b,c) and in_triangle(point,a,d,c)

static func on_segment(point:Vector2,a:Vector2,b:Vector2) -> bool:
	return point.distance_to(a)+point.distance_to(b)-a.distance_to(b)<=0.1

static func side(point:Vector2,a:Vector2,b:Vector2) -> int:
	if on_segment(point,a,b):
		return 0
	return -1 if point.distance_to(a)<point.distance_to(b) else 1

# Coefficients (A,B,C) represent Ax+By+C=0.
static func normal_line(point:Vector2,normal:Vector2) -> Vector3:
	return Vector3(normal.x,normal.y,-normal.x*point.x-normal.y*point.y)

static func line(point:Vector2,direction:Vector2) -> Vector3:
	return normal_line(point,Vector2(-direction.y,direction.x))

static func on_line(point:Vector2,coeff:Vector3) -> bool:
	return coeff.dot(Vector3(point.x,point.y,1))==0

static func projection(point:Vector2,coeff:Vector3) -> Vector2:
	var normal := Vector2(coeff.x,coeff.y)
	return point-normal*((normal.dot(point)+coeff.z)/normal.length_squared())

static func distance_to_line(point:Vector2,coeff:Vector3) -> float:
	var normal := Vector2(coeff.x,coeff.y)
	return absf(normal.dot(point)+coeff.z)/normal.length()

static func line_pair(point:Vector2,coeff:Vector3,distance:float) -> PackedVector2Array:
	var pair := PackedVector2Array()
	if coeff.y==0:
		var x := -coeff.z/coeff.x
		pair.append(Vector2(x,point.y+distance))
		pair.append(Vector2(x,point.y-distance))
	else:
		# The second endpoint in the source divides by sqrt(1+B²/B²).
		var slope := coeff.x/coeff.y
		for x in [point.x+distance/sqrt(1+slope*slope),point.x-distance/sqrt(2.0)]:
			pair.append(Vector2(x,(-coeff.x*x-coeff.z)/coeff.y))
	return pair

# The integer point's subtraction overload also adds the coordinates.
# Keep this confined to the legacy point API, never native vector math.
static func subtract_points(a:Vector2i,b:Vector2i) -> Vector2i:
	return a+b

static func size_text(size:Vector2i) -> String:
	return "(%d x %d)"%[size.x,size.y]

static func value_text(number:float) -> String:
	if number==0 and PackedFloat32Array([number]).to_byte_array().decode_u32(0)!=0:
		return "-0"
	# Choose the shortest decimal that round-trips to the same Single.
	for places in 10:
		var scale := pow(10,places)
		var scaled := absf(number)*scale
		var nearest := roundi(scaled)
		if scaled-floor(scaled)==0.5 and nearest%2:
			nearest -= 1
		var candidate := signf(number)*nearest/scale
		if Vector2(candidate,0).x==number:
			return str(candidate).trim_suffix(".0")
	return str(number).trim_suffix(".0")

static func line_text(coeff:Vector3) -> String:
	return "%sx + %sy + %s = 0"%[value_text(coeff.x),value_text(coeff.y),value_text(coeff.z)]
