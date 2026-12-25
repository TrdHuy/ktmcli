extends SceneTree

const Motion = preload("res://src/game/motion.gd")

func _initialize():
	assert(check_routes())
	var m := Motion.new()
	m.facing = Motion.heading(Vector2.DOWN)
	var original := m.facing
	m.path = [Vector2.RIGHT,Vector2(4,0)]
	var p := m.integrate(Vector2.ZERO,10,0.005)
	assert(p==Vector2(1,0) and m.facing==original)
	p = m.integrate(p,10,0.01)
	assert(p==Vector2(3,0) and m.facing==original)
	p = m.integrate(p,10,0.005)
	assert(p==Vector2(4,0) and not m.path)
	m.path = [Vector2(19,0),Vector2(19,30)]
	p = m.integrate(p,10,0.05)
	assert(p==Vector2(11,0) and m.facing==Motion.heading(Vector2.RIGHT))
	m.stamina(4,100)
	p = m.integrate(p,10,0.15)
	assert(not m.walking and p==Vector2(19,0) and m.path.size()==1)
	p = m.integrate(p,10,0.1)
	assert(m.walking and p==Vector2(19,7) and m.facing==original)
	p = m.integrate(p,10,0.1)
	assert(p==Vector2(19,15))
	m.cancel()
	m.stamina(5,100)
	assert(m.tired)
	m.path = [Vector2(19,30)]
	p = m.integrate(p,10,0.05)
	assert(not m.walking and p==Vector2(19,22))
	m.cancel()
	m.path = [Vector2(19,23)]
	m.final_heading = 5
	assert(m.integrate(p,0,0.05)==p and m.path)
	assert(m.integrate(p,10,0.001)==Vector2(19,23) and m.facing==5)
	m.cancel()
	m.path = [Vector2(30,23)]
	for i in 60:
		p = m.integrate(p,1,1.0/60)
	assert(p==Vector2(30,23) and not m.path)
	print("PASS sprite motion")
	quit()

class Grid:
	var count := 0
	func journey(origin:Vector2,destination:Vector2,_current:Vector2) -> Dictionary:
		count += 1
		return {"path":[origin,destination]}

func check_routes() -> bool:
	var grid := Grid.new()
	var motion := Motion.new()
	var actor := Vector2(100,200)
	var event := {"from":Vector2.ZERO,"to":Vector2(10,20),"walk":false,"nodes":""}
	motion.redirect(grid,actor,event)
	assert(not motion.path and grid.count==0)
	event.from = actor
	event.to = Vector2.ZERO
	motion.redirect(grid,actor,event)
	assert(not motion.path and grid.count==0)
	motion.redirect(grid,actor,{"stop":Vector2.ZERO,"direction":3})
	assert(not motion.path and motion.final_heading==-1 and grid.count==0)
	event.to = Vector2(200,200)
	motion.redirect(grid,actor,event)
	assert(motion.path==[actor,event.to] and grid.count==1)
	for invalid in ["0_0","0_0|","0_0|1_2|3","1_2|4_A","1_2|3_4|","1_2|3_4|2147483648_0","1_2|0_-2147483649","1_2|999999999999999999999_3"]:
		event.nodes = invalid
		motion.redirect(grid,actor,event)
		assert(motion.path.is_empty() and grid.count==1,invalid)
	event.nodes = "unused|  +3_  -5 _extra|0000000000000000000000000000000000004_2"
	motion.redirect(grid,actor,event)
	assert(motion.path==[Vector2(3,-5),Vector2(4,2)])
	assert(Motion.decode_nodes("0_0|0_15",false)==[Vector2.ZERO,Vector2(0,15)])
	motion.stamina(5,100)
	event.nodes = "0_0|0_15"
	motion.redirect(grid,actor,event)
	assert(motion.path==[Vector2(0,15)] and not motion.walking)
	event.nodes = "unused|2147483647_-2147483648"
	motion.redirect(grid,actor,event)
	assert(motion.path==[Vector2(2147483647,-2147483648)])
	assert(motion.start({"path":[actor]}).is_empty() and motion.path.size()==1)
	return true
