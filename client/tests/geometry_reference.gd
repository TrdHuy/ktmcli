extends RefCounted

static func vector(v:Dictionary) -> Vector2:
	return Vector2(v.x,v.y)

static func coefficients(v:Dictionary) -> Vector3:
	return Vector3(v.A,v.B,v.C)

static func points(actual:PackedVector2Array,expected:Array,label:String):
	assert(actual.size()==expected.size(),label)
	for i in actual.size():
		assert(actual[i].distance_to(vector(expected[i]))<0.002,"%s %d: %s ≠ %s"%[label,i,actual[i],expected[i]])

static func parabola(samples,actual,expected,label:String):
	if expected==null:
		assert(actual==null,label)
		return
	var target := coefficients(expected)
	assert(actual!=null,label)
	for i in 3:
		assert(absf(actual[i]-target[i])<maxf(0.002,absf(target[i])*0.0005),"%s: %s ≠ %s"%[label,actual,target])
	assert((actual.x>0)==expected.IsUp)
	var vertex:Vector2 = samples.vertex(actual)
	if expected.Vertex.x is String:
		assert(not vertex.is_finite())
	else:
		assert(vertex.distance_to(vector(expected.Vertex))<maxf(0.01,vertex.length()*0.0001),label)

static func check(path:String,geo,samples,crowd) -> int:
	crowd.units = [[7,42,"",0,0,2,false]]
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		if row.has("from"):
			assert(geo.turn_steps(int(row.from),int(row.to))==row.turns.map(func(n): return int(n)),str(row))
		elif row.has("degree"):
			crowd.watch(7,vector(row.ray),count)
			assert(crowd.watching[7].direction==row.facing,str([row.degree,row.facing,crowd.watching[7].direction]))
			var dir := int(row.dir)
			assert(geo.octant(row.degree)==row.octant and geo.sector(row.degree)==row.sector)
			assert(geo.axis(dir)==vector(row.eight) and geo.axis(dir,16)==vector(row.sixteen))
			assert(geo.move(Vector2(7,-9),dir,173).is_equal_approx(vector(row.moved)))
		else:
			sample(row,geo,samples)
		count += 1
	return count

static func sample(r:Dictionary,g,s):
	var a := vector(r.a)
	var b := vector(r.b)
	var c := vector(r.c)
	var p := vector(r.p)
	var d := b-a
	var n := int(r.n)
	var radius := int(r.radius)
	var tag := str(r.i)
	var q := Vector2i(a)
	var t := Vector2i(b)
	assert(str(q)==r.point and g.size_text(q)==r.size and Vector2(q)==vector(r.shortPoint))
	assert(Vector2(q+t)==vector(r.sum) and Vector2(g.subtract_points(q,t))==vector(r.diff))
	assert(Vector2(q*5)==vector(r.scaled) and Vector2(q/3)==vector(r.split))
	assert((q==t)==r.matches and (q==t)==r.same and (q!=t)==r.distinct and r.hashStable)
	var line:Vector3 = g.line(a,d)
	assert(line==coefficients(r.line) and g.normal_line(a,d)==coefficients(r.normal))
	assert(g.line_text(line)==r.formula,"%s: %s, %s"%[tag,g.line_text(line),r.formula])
	var minimum:Vector3 = s.through(Vector2(a.x+8,30),a)
	parabola(s,minimum,r.minimum,tag+" minimum")
	assert(s.polynomial(minimum)==r.polynomial,"%s: %s, %s"%[tag,s.polynomial(minimum),r.polynomial])
	parabola(s,s.curve_between(a,b,r.top,true),r.middle,tag+" inner")
	parabola(s,s.curve_between(a,b,r.top,false),r.outside,tag+" outer")
	points(s.flight(int(r.top),a,b,n),r.flight,tag+" flight")
	assert(absf(g.angle_from(a,p)-r.angle)<0.002 and absf(g.bearing(p)-r.polar)<0.002,tag)
	assert(absf(g.sweep(a,p)-r.around)<0.002 and absf(g.sweep(a,p,b)-r.relative)<0.002,tag)
	points(g.line_pair(a,line,radius),[r.sides.Key,r.sides.Value],tag+" line pair")
	points([g.offset(a,d,radius),g.from_end(a,b,radius),g.rotate(d,radius)],[r.along,r.between,r.rotated],tag+" rays")
	assert(g.in_circle(p,a,radius)==r.inside and g.in_half(p,a,d,radius)==r.half,tag)
	assert(g.in_triangle(p,a,b,c)==r.tri and g.in_quad(p,a,b,c,a+c-b)==r.rect,tag)
	assert(g.side(p,a,b)==r.side and g.on_line(p,line)==r.on and g.on_segment(p,a,b)==r.segment,tag)
	assert(g.projection(p,line).distance_to(vector(r.projection))<0.002 and absf(g.distance_to_line(p,line)-r.distance)<0.002,tag)
	points(s.arc(a,d,radius,109,n),r.arc,tag+" arc")
	points(s.circle(a,radius,n),r.circle,tag+" circle")
	points(s.circle(a,radius,n,d),r.directed,tag+" directed circle")
	points(s.strip(line,a,radius,n),r.strip,tag+" line")
	points(s.edges(a,b,radius,n),r.triangle,tag+" edges")
	points(s.pattern(a,n,1+int(r.i)%6,radius),r.pattern,tag+" grid")
