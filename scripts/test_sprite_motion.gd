extends SceneTree

const Motion = preload("res://game/motion.gd")

func _initialize():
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
