extends RefCounted

var text := ""
var current := 0.0
var duration := 0.0
var next_click := 0
var approach := -1

func reset_progress():
	text = ""
	current = 0
	duration = 0

func clear():
	reset_progress()
	next_click = 0
	approach = -1

func update(event:Dictionary,delta:float) -> Dictionary:
	if event.get(1)==2:
		clear()
	elif event.get(1)==1:
		duration = event[2]
		current = event[3]
		text = event[4] if event[4]!=null else ""
	if duration<=0 or current>duration:
		reset_progress()
		return {}
	var percent := int(Vector2(Vector2(current/duration,0).x*100,0).x)
	current = Vector2(current+delta,0).x
	return {"text":text,"percent":percent}

func tick(now:int,code:int,hero:Vector2,points:Dictionary,busy:bool,terrain) -> Dictionary:
	if duration>0:
		next_click = 0
		return {}
	if busy or now<next_click:
		return {}
	if next_click==0 and approach<0:
		next_click = now+500
		return {}
	var nearest := -1
	var best := INF
	var target := Vector2.ZERO
	for row in points.values():
		if row[2]!=code or (approach>=0 and row[1]!=approach):
			continue
		var pos := Vector2(row[4],row[5])
		var distance := hero.distance_to(pos)
		if nearest<0 or int(distance-best)<0:
			nearest = row[1]
			target = pos
			best = distance
	approach = -1
	next_click = now+1500
	if nearest<0:
		return {"warning":"Không tìm thấy mục tiêu nào xung quanh!"}
	if best<=50:
		return {"collect":nearest}
	var point := Vector2(Vector2i(target.move_toward(hero,45)))
	if not terrain.walkable(point):
		point = target
	if not terrain.walkable(point):
		return {"warning":"Vị trí này không đến được!"}
	approach = nearest
	next_click = now
	return {"walk":point}
