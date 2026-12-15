extends RefCounted

# One queue per owner. The caller supplies scaled frame delta and consumes the
# returned handles; native asynchronous operations remain Godot awaits.
enum { RUNNING, QUEUED, WAITING, DONE, CANCELLED, FAILED }

class Task:
	var state := RUNNING
	var lock_id := ""
	var duration := 0.0
	var elapsed := 0.0
	var alarm := false
	var result_type := TYPE_BOOL
	var value:Variant = false
	var error := ""

var active := {}
var queues := {}

func start(lock_id:String="",wait:float=10.0,result_type:int=TYPE_BOOL) -> Task:
	var task := Task.new()
	task.result_type = result_type
	if result_type!=TYPE_BOOL:
		task.value = type_convert(0,result_type) if result_type in [TYPE_INT,TYPE_FLOAT] else null
	task.lock_id = lock_id
	if not lock_id.is_empty():
		if queues.has(lock_id):
			if wait==0:
				task.state = CANCELLED
				return task
			task.state = QUEUED
			task.duration = Vector2(wait,0).x
		else:
			queues[lock_id] = []
		queues[lock_id].append(task)
	active[task] = true
	return task

func timeout(seconds:float) -> Task:
	var task := start()
	task.alarm = true
	delay(task,seconds)
	return task

func delay(task:Task,seconds:float):
	if active.has(task) and task.state==RUNNING:
		task.state = WAITING
		task.duration = Vector2(seconds,0).x
		task.elapsed = 0.0

func yielded(task:Task,value:Variant):
	if not active.has(task) or task.state!=RUNNING:
		return
	# A yielded false is a completed bool result. Only null or a different
	# type yields control back to the next frame.
	if value!=null and typeof(value)==task.result_type:
		task.value = value
		finish(task)
	else:
		delay(task,0.0)

func finish(task:Task):
	remove(task,DONE)

func cancel(task:Task):
	remove(task,CANCELLED)

func fail(task:Task,reason:String):
	if active.has(task):
		task.error = reason
		remove(task,FAILED)

func remove(task:Task,state:int):
	if not active.erase(task):
		return
	task.state = state
	if not task.lock_id.is_empty():
		var queue:Array = queues[task.lock_id]
		queue.erase(task)
		if queue.is_empty():
			queues.erase(task.lock_id)

func advance(delta:float) -> Array:
	var ready := []
	for task in active.keys():
		if task.state==RUNNING:
			continue
		task.elapsed += delta
		# Compare at Unity float precision so 300 steps at 60 Hz reach 5s.
		var expired:bool = Vector2(task.elapsed,0).x>=task.duration
		if task.state==QUEUED:
			if expired:
				fail(task,"Timeout: "+task.lock_id)
				ready.append(task)
				continue
			if queues[task.lock_id].front()!=task:
				continue
		elif not expired:
			continue
		if task.alarm:
			finish(task)
		else:
			task.state = RUNNING
		ready.append(task)
	return ready
