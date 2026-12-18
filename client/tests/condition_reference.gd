extends RefCounted

class Motion:
	var stopped := false
	func cancel():
		stopped = true

static func check(path:String,root,field) -> int:
	var rows := FileAccess.open(path,FileAccess.READ)
	var count := 0
	var body
	var game = field.new()
	root.add_child(game)
	game.alive = true
	var motion := Motion.new()
	while rows.get_position()<rows.get_length():
		var row:Dictionary = JSON.parse_string(rows.get_line())
		if row.get("timing"):
			timing(game.Conditions,row.timing)
		if row.has("mode"):
			game.conditions = game.Conditions.new()
			game.conditions.change({2:int(row.key),3:1.0,4:1,5:0,6:0},Vector2.ZERO,motion)
			game.alive = row.mode not in ["dead","hp0"]
			game.loot.selling = row.mode=="stall"
			game.motion.walking = row.mode=="walk"
			game.motion.path = [Vector2(1,1)] if row.mode in ["run","walk"] else []
			game.skill_timing.action_end = 2000 if row.mode=="attack" else -1
			assert(game.ready_to_move(1000)==row.ready,str(row))
			count += 1
			continue
		var a := int(row.a)
		var b := int(row.b)
		var step := int(row.step)
		if step==0:
			body = game.Conditions.new()
			game.conditions = body
		if step==0 or step==5:
			body.change({2:a,3:0.5,4:1,5:0,6:0},Vector2.ZERO,motion)
			body.change({2:b,3:0.25,4:1,5:0,6:0},Vector2.ZERO,motion)
		elif step==2:
			body.change({2:a,4:0},Vector2.ZERO,motion)
			body.change({2:a,3:0.25,4:1,5:0,6:0},Vector2.ZERO,motion)
		else:
			body.advance(0.125)
		assert(body.move_allowed()==row.move and body.action_allowed()==row.logic,str(row))
		assert(body.steer_allowed()==row.steer and game.ready_to_move(1000)==row.ready,str(row))
		assert(body.tint().to_html(false)==row.tint,str(row))
		assert(motion.stopped==row.stopped,str(row))
		motion.stopped = false
		count += 1
	game.free()
	return count

static func timing(states,rows:Array):
	var motion := Motion.new()
	for row in rows:
		var body = states.new()
		var key := int(row.key)
		body.change({2:key,3:row.duration,4:1},Vector2.ZERO,motion)
		var frame := 0
		var wound := 0.0
		while body.active.has(key) and frame<row.fps*4:
			body.advance(1.0/row.fps)
			frame += 1
			if frame==1:
				wound = body.active.get(states.HURT,0.0)
		assert(frame==row.frame,str([row,frame]))
		assert(is_equal_approx(wound,row.hurt),str([row,wound]))
	print("PASS status lifetimes ",rows.size())
