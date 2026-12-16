extends RefCounted

static func pair(row:Dictionary) -> Vector2:
	return Vector2(row.x,row.y)

static func check(path:String,c) -> int:
	var f := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while f.get_position()<f.get_length():
		var row:Dictionary = JSON.parse_string(f.get_line())
		if row.has("d"):
			assert(c.to_octant(int(row.d))==row.eight and c.to_sector(int(row.d))==row.sixteen,str(row))
		elif row.has("time"):
			var seconds := int(row.time)
			assert(c.days(seconds)==row.days and c.duration(seconds)==row.full,str(row))
			assert(c.duration(seconds,false)==row.brief and c.duration(seconds,false,false)==row.shortClock,str(row))
			assert(c.unix_seconds(int(row.ticks),int(row.offset))==row.stamp,str(row))
		elif row.has("v"):
			var v := pair(row.v)
			var map := Vector2(10500,9212)
			var image := Vector2(789,961)
			assert(c.grid(v)==pair(row.grid) and c.from_grid(v)==pair(row.tile),str(row))
			assert(c.map_position(v,map,image)==pair(row.nav) and c.world_position(v,map,image)==pair(row.world),str(row))
		elif row.has("numeric"):
			assert(c.decimal_label(Vector2(row.numeric,0).x)==row.grouped,str(row))
		elif row.has("n"):
			var n := int(row.n)
			assert(c.signed(n)==row.integer and c.signed(n)==row.small and c.signed(n&255)==row.octet,str(row))
			assert(c.signed(n*123456789)==row.large and c.signed(n*0.125)==row.precise,str(row))
			assert(c.signed(row.value)==row.fraction and c.decimal_label(row.value)==row.grouped,str(row))
		else:
			assert(c.decimal_label(null)==row.empty)
		count += 1
	return count
