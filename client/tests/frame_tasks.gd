extends RefCounted

static func check(tasks):
	var immediate = tasks.timeout(0)
	var short = tasks.timeout(0.25)
	var late = tasks.timeout(0.75)
	assert(immediate.state==tasks.WAITING)
	assert(tasks.advance(0.0)==[immediate] and immediate.state==tasks.DONE)
	assert(tasks.advance(0.0).is_empty())
	assert(tasks.advance(0.25)==[short])
	tasks.cancel(late)
	assert(late.state==tasks.CANCELLED and tasks.advance(2.0).is_empty())
	for fps in [30,60,90,120]:
		for seconds in [5,7]:
			var alarm = tasks.timeout(seconds)
			for i in range(fps*seconds-1):
				assert(tasks.advance(1.0/fps).is_empty())
			assert(tasks.advance(1.0/fps)==[alarm])
	var a = tasks.timeout(5.0)
	var b = tasks.timeout(5.0)
	assert(tasks.advance(8.0)==[a,b] and tasks.advance(8.0).is_empty())
	# The active configuration and HTTP wrappers request a bool return type.
	var config = tasks.start()
	tasks.yielded(config,null)
	assert(tasks.advance(0.0)==[config])
	tasks.yielded(config,1)
	assert(tasks.advance(0.02)==[config] and config.state==tasks.RUNNING)
	tasks.yielded(config,false)
	assert(config.state==tasks.DONE and config.value==false)
	var response = tasks.start()
	tasks.delay(response,0.1)
	assert(tasks.advance(0.05).is_empty() and tasks.advance(0.05)==[response])
	tasks.yielded(response,true)
	assert(response.state==tasks.DONE and response.value==true)
	var number = tasks.start("",10.0,TYPE_INT)
	tasks.yielded(number,0)
	assert(number.state==tasks.DONE and number.value==0)
	var failed = tasks.start()
	tasks.fail(failed,"parse")
	assert(failed.state==tasks.FAILED and failed.error=="parse")
	# No pinned caller passes a lock ID. Exercise the original per-owner FIFO
	# contract here without serializing the live HTTP requests.
	var first = tasks.start("test")
	var second = tasks.start("test")
	var third = tasks.start("test")
	var rejected = tasks.start("test",0)
	var parallel = tasks.start("independent")
	assert(rejected.state==tasks.CANCELLED and parallel.state==tasks.RUNNING)
	assert(tasks.advance(1.0).is_empty())
	tasks.finish(first)
	assert(tasks.advance(0.0)==[second])
	tasks.fail(second,"invalid")
	assert(tasks.advance(0.0)==[third])
	var slow = tasks.start("test",1.0)
	tasks.finish(third)
	assert(tasks.advance(1.0)==[slow] and slow.state==tasks.FAILED)
	tasks.cancel(parallel)
	assert(tasks.queues.is_empty() and tasks.active.is_empty())

static func compare(path:String,model) -> int:
	var samples := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var tasks = model.new()
		var delta := Vector2(1.0/row.fps,0).x
		tasks.advance(row.origin)
		var first = tasks.start(row.key)
		var second = tasks.start(row.key,row.wait)
		var frame := 0
		while tasks.active.has(second) and frame<7*row.fps:
			frame += 1
			if frame==row.release:
				tasks.yielded(first,false)
			var was_waiting:bool = second.state==tasks.WAITING
			if second in tasks.advance(delta) and second.state==tasks.RUNNING:
				tasks.yielded(second,true if was_waiting else 1)
		assert(frame==row.frame and second.value==row.value and (second.state==tasks.FAILED)==row.failed,str([count,row,frame,second.state]))
		var broken = tasks.start()
		tasks.yielded(broken,1)
		tasks.advance(delta)
		tasks.fail(broken,"failed")
		assert(int(broken.state==tasks.FAILED)==row.errors and broken.error=="failed")
		var alarm = tasks.timeout(row.wait)
		assert(alarm.duration==Vector2(row.delay,0).x and alarm.state==tasks.WAITING)
		var elapsed := maxf(0.0,alarm.duration)
		assert(tasks.advance(elapsed).count(alarm)+tasks.advance(elapsed).count(alarm)==row.calls)
		count+=1
	return count
