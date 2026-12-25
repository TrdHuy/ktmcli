extends SceneTree

const Cycle = preload("res://src/infra/content/playback_cycle.gd")

func _initialize():
	test()
	quit()

func test():
	var cycle := Cycle.new()
	assert(cycle.begin(3,false,9,1)==Cycle.Command.NONE)
	assert(cycle.advance(0.75,false)==Cycle.Command.NONE)
	assert(cycle.advance(20,false)==Cycle.Command.PLAY)
	cycle.paused = true
	assert(cycle.advance(3,true)==Cycle.Command.STOP)
	assert(cycle.advance(1,false)==Cycle.Command.NONE)
	cycle.release()
	assert(not cycle.paused)
	assert(cycle.begin(1,true,0)==Cycle.Command.LOOP)
	assert(cycle.advance(20,true)==Cycle.Command.NONE)
	assert(cycle.begin(1,true,-1)==Cycle.Command.LOOP)
	assert(cycle.begin(1,true,0.5)==Cycle.Command.PLAY)
	assert(cycle.advance(0.5,true)==Cycle.Command.NONE)
	assert(cycle.advance(0.45,false)==Cycle.Command.NONE)
	assert(cycle.advance(0.05,false)==Cycle.Command.PLAY)
	assert(cycle.begin(1,false,0,2)==Cycle.Command.NONE)
	assert(cycle.stop()==Cycle.Command.STOP)
	assert(cycle.advance(10,false)==Cycle.Command.NONE)
	assert(cycle.begin(2,true,10)==Cycle.Command.NONE)
	for i in 7:
		assert(cycle.advance(4,false)==Cycle.Command.NONE)
	assert(cycle.silent==8)
	cycle.paused = true
	assert(cycle.advance(2,false)==Cycle.Command.NONE)
	cycle.paused = false
	assert(cycle.advance(0.5,false)==Cycle.Command.NONE)
	assert(cycle.advance(0.5,false)==Cycle.Command.NONE)
	assert(cycle.advance(1,false)==Cycle.Command.PLAY)
	assert(cycle.silent==0)
	assert(cycle.advance(2,true)==Cycle.Command.NONE and cycle.silent==0)
	cycle.release()
	assert(cycle.phase==Cycle.Phase.IDLE and not cycle.repeating)
	print("PASS playback delay, immediate and timed repeat, pause and release")
