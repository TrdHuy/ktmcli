extends RefCounted

const Geometry = preload("res://game/geometry.gd")

# Coefficients for y = ax² + bx + c. The runtime jump path does not
# enable the optional parabola flag. Keep the sampler independent.
static func single(x:float) -> float:
	return Vector2(x,0).x

static func through(peak:Vector2,point:Vector2) -> Vector3:
	var gap := point.x-peak.x
	var a := single((point.y-peak.y)/single(gap*gap))
	return Vector3(a,-2*a*peak.x,peak.y+single(single(a*peak.x)*peak.x))

static func vertex(curve:Vector3) -> Vector2:
	if curve.x==0:
		return Vector2(NAN,NAN)
	var x := -curve.y/(2*curve.x)
	return Vector2(x,value(curve,x))

static func value(curve:Vector3,x:float) -> float:
	return single(single(single(single(curve.x*x)*x)+single(curve.y*x))+curve.z)

static func polynomial(curve:Vector3) -> String:
	return "P: y = %sx² + %sx + %s"%[Geometry.value_text(curve.x),Geometry.value_text(curve.y),Geometry.value_text(curve.z)]

static func curve_between(start:Vector2,finish:Vector2,height:float,inner:bool):
	if start.x==finish.x:
		return null
	# Keep Single rounding at each stage. Small errors in the root become
	# large displacements for steep arcs on large world coordinates.
	var a := single(finish.y-start.y)
	var lo := start.x
	var hi := finish.x
	var b := single(single(2*lo*height)-single(2*hi*height))
	b = single(single(single(b-single(2*lo*a))-single(2*lo*start.y))+single(2*hi*start.y))
	var c := single(single(single(a*lo)*lo)+single(single(height*hi)*hi))
	c = single(c-single(single(height*lo)*lo))
	c = single(single(c-single(single(hi*hi)*start.y))+single(single(lo*lo)*start.y))
	if a==0:
		return through(Vector2(-c/b,height),start)
	var delta := single(single(b*b)-single(4*a*c))
	if delta<0:
		return null
	var root := single(sqrt(delta))
	var x := single(single(-b+root)/(2*a))
	if delta>0:
		var other := single(single(-b-root)/(2*a))
		var low := minf(lo,hi)
		var high := maxf(lo,hi)
		var first_inside := x>=low and x<=high
		if not first_inside and (other<low or other>high):
			return null
		if first_inside!=inner:
			x = other
	var denom := single(single(hi*hi)-single(lo*lo))
	denom = single(single(denom+single(2*lo*x))-single(2*hi*x))
	var curvature := single(a/denom)
	return Vector3(curvature,-2*curvature*x,height+single(single(curvature*x)*x))

static func flight(height:int,start:Vector2,finish:Vector2,count:int) -> PackedVector2Array:
	var points := PackedVector2Array()
	if count==1:
		return points
	var curve = curve_between(start,finish,height,true)
	var lift := height-minf(start.y,finish.y)
	points.append(start)
	for i in range(1,count-1):
		var point := Geometry.offset(start,finish-start,single(single(start.distance_to(finish)/(count-1))*i))
		if curve==null:
			var t := (i+1.0)/count
			point.y += lift*(1-absf(2*t-1))
		else:
			point.y = value(curve,point.x)
		points.append(point)
	points.append(finish)
	return points

static func arc(center:Vector2,axis:Vector2,radius:float,angle:int,count:int) -> PackedVector2Array:
	var result := PackedVector2Array()
	var step := 0.0 if count<=1 else float(angle)/(count-1)
	if count%2:
		result.append(Geometry.offset(center,axis,radius))
	# Odd counts start the first pair at zero, repeating the center ray.
	for i in count/2:
		var theta := step*(i+(0.0 if count%2 else 0.5))
		for degrees in [theta,360-theta]:
			result.append(Geometry.offset(center,Geometry.rotate(axis,degrees),radius))
	return result

static func circle(center:Vector2,radius:float,count:int,axis:=Vector2(0,1)) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in count:
		var angle := (360/count)*(i+1)
		result.append(Geometry.offset(center,Geometry.rotate(axis,angle),radius))
	return result

static func strip(line:Vector3,center:Vector2,width:int,count:int) -> PackedVector2Array:
	var result := PackedVector2Array()
	if count%2:
		result.append(center)
	for i in count/2:
		result.append_array(Geometry.line_pair(center,line,(width/count)*(i+1)))
	return result

static func edges(center:Vector2,peak:Vector2,width:int,count:int) -> PackedVector2Array:
	var result := PackedVector2Array()
	if count%2:
		result.append(peak)
	var ends := Geometry.line_pair(center,Geometry.normal_line(center,peak-center),width)
	var length := Vector2(width/2,peak.distance_to(center)).length()
	for i in count/2:
		for end in ends:
			result.append(Geometry.offset(peak,end-peak,length/(count/2)*(i+1)))
	return result

static func pair(center:float,amount:float) -> Array:
	return [center] if amount==0 else [center-amount,center+amount]

static func pattern(center:Vector2,width:int,height:int,radius:float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in width/2:
		var x_pair := pair(center.x,radius*(width-1-2*i))
		for j in height/2:
			var y_pair := pair(center.y,radius*(height-1-2*j))
			for x in x_pair:
				for y in y_pair:
					result.append(Vector2(x,y))
	if width%2:
		for j in height/2:
			for y in pair(center.y,radius*(height-1-2*j)):
				result.append(Vector2(center.x,y))
	if height%2:
		for i in width/2:
			for x in pair(center.x,radius*(width-1-2*i)):
				result.append(Vector2(x,center.y))
	if width%2 and height%2:
		result.append(center)
	return result
