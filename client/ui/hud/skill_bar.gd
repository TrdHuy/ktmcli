extends Node2D

const CELL := 96
var textures := {}
var cells := []
var keys := []
var aura := {}
var cooldowns := {}
var aura_since := -1
var mode := 0
var directional := false
var clock := 0

func refresh(data:Dictionary,images:Dictionary,viewport:Vector2,now:int):
	textures = images
	clock = now
	mode = data.get("skill_mode",0)
	directional = data.get("directional",false)
	keys = data.get("bar",[])
	cells.clear()
	if not keys:
		cooldowns.clear()
		aura_since = -1
		hide()
		return
	show()
	var edge := viewport-Vector2(data.margin,0)+Vector2(data.get("skill_shift",Vector2.ZERO))
	var attack := edge-Vector2(160,147)
	for i in keys.size():
		var pos := attack if not i else attack+Vector2.LEFT.rotated((i-1)*0.53)*154
		cells.append([pos,76 if not i else 36])
		if not keys[i]:
			cooldowns.erase(i)
			continue
		var skill:int = keys[i].id
		var timer:Dictionary = keys[i].timer
		if timer.duration>0 and timer.left>0:
			cooldowns[i] = {"id":skill,"remaining":clampf(timer.left/timer.duration,0,1),"done":-1}
		elif cooldowns.has(i):
			var state:Dictionary = cooldowns[i]
			if state.id!=skill or (state.done>=0 and now-state.done>=500):
				cooldowns.erase(i)
			elif state.done<0:
				state.remaining = 0
				state.done = now
	var next:Dictionary = data.get("aura",{})
	if not next.get("active",false):
		aura_since = -1
	elif aura_since<0 or next.get("id")!=aura.get("id"):
		aura_since = now
	aura = next
	cells.append([attack+Vector2(99,-108),36])
	var factor := minf(viewport.x/1920.0,viewport.y/1080.0)
	for anchor in [Vector2(63,49),Vector2(148,46),Vector2(225,46)]:
		cells.append([edge-anchor*factor,35*factor])
	queue_redraw()

func at(point:Vector2) -> int:
	for i in cells.size():
		if point.distance_to(cells[i][0])<=cells[i][1]:
			return i
	return -1

func tile(index:int,center:Vector2,diameter:float):
	if not textures.has("skill_bar"):
		if index<9:
			draw_circle(center,diameter/2,Color("14191ce8"))
		return
	var region := Rect2(index%10*CELL,floori(index/10.0)*CELL,CELL,CELL)
	draw_texture_rect_region(textures.skill_bar,Rect2(center-Vector2.ONE*diameter/2,Vector2.ONE*diameter),region)

func icon(row:Dictionary,center:Vector2,width:float):
	var box:Array = row.get("icon",[])
	if box.size()>=4:
		var rect := Rect2(center-Vector2.ONE*width/2,Vector2.ONE*width)
		draw_texture_rect_region(textures.skill_icons,rect,Rect2(box[0],box[1],box[2],box[3]))

func radial(center:Vector2,radius:float,value:float):
	if value>=1.0:
		draw_circle(center,radius,Color(0,0,0,0.7647))
	elif value>0:
		var points := PackedVector2Array([center])
		var count := maxi(2,ceili(value*64))
		for i in count+1:
			points.append(center+Vector2.UP.rotated(-TAU*value*i/count)*radius)
		draw_colored_polygon(points,Color(0,0,0,0.7647))

func _draw():
	if not cells:
		return
	for i in keys.size():
		var center:Vector2 = cells[i][0]
		var width := 136.0 if i==0 else 72.0
		icon(keys[i],center,width*(170.0/180 if i==0 else 124.0/134))
		tile(0 if i==0 else 1,center,width)
		if cooldowns.has(i):
			var state:Dictionary = cooldowns[i]
			if state.done>=0:
				tile(9+int((clock-state.done)*15/500.0),center,width)
			else:
				radial(center,width*0.46,state.remaining)
	var point:Vector2 = cells[keys.size()][0]
	tile(2,point,72)
	icon(aura,point,59)
	if aura_since>=0:
		tile(24+int(((clock-aura_since)%2000)*62/2000.0),point,98)
	for i in range(keys.size()+1,cells.size()):
		var anchor:Vector2 = cells[i][0]
		var radius:float = cells[i][1]
		var offset:int = i-keys.size()-1
		if offset==0:
			tile(7+int(directional),anchor,radius*2.1)
		else:
			tile(3+(offset-1)*2+int(mode==i),anchor,radius*2)
		if offset==0 or not textures.has("skill_bar"):
			var text := ("Không" if directional else "Quái") if not offset else ("Auto" if offset==1 else "PK")
			draw_string(ThemeDB.fallback_font,anchor+Vector2(-radius,radius*0.22),text,HORIZONTAL_ALIGNMENT_CENTER,radius*2,maxi(10,int(radius*0.55)))
