extends RefCounted

# One queue per owner. The caller supplies scaled frame delta and consumes the
# returned handles; native asynchronous operations remain Godot awaits.
enum { RUNNING, QUEUED, WAITING, DONE, CANCELLED, FAILED }

class Task:
	var state := RUNNING
	var lock_id:Variant = null
	var queued_at := 0.0
	var duration := 0.0
	var elapsed := 0.0
	var alarm := false
	var result_type := TYPE_BOOL
	var value:Variant = false
	var error := ""

var active := {}
var queues := {}
var scaled_time := 0.0

func start(lock_id:Variant=null,wait:float=10.0,result_type:int=TYPE_BOOL) -> Task:
	var task := Task.new()
	task.result_type = result_type
	if result_type!=TYPE_BOOL:
		task.value = type_convert(0,result_type) if result_type in [TYPE_INT,TYPE_FLOAT] else null
	task.lock_id = lock_id
	if lock_id!=null:
		if queues.has(lock_id):
			task.duration = Vector2(wait,0).x
			if task.duration<=0:
				task.state = CANCELLED if task.duration==0 else FAILED
				if task.state==FAILED:
					task.error = "Timeout: "+lock_id
				return task
			task.state = QUEUED
			task.queued_at = Vector2(scaled_time,0).x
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
	if task.lock_id!=null:
		var queue:Array = queues[task.lock_id]
		queue.erase(task)
		if queue.is_empty():
			queues.erase(task.lock_id)

func advance(delta:float) -> Array:
	var ready := []
	scaled_time += delta
	for task in active.keys():
		if task.state==RUNNING:
			continue
		if task.state==QUEUED:
			# The wait condition checks the scaled clock. Only after that
			# loop exits is the float accumulator checked for timeout.
			task.elapsed = Vector2(task.elapsed+Vector2(delta,0).x,0).x
			var age := Vector2(Vector2(scaled_time,0).x-task.queued_at,0).x
			if queues[task.lock_id].front()!=task and age<task.duration:
				continue
			if task.elapsed>=task.duration:
				fail(task,"Timeout: "+task.lock_id)
				ready.append(task)
				continue
		else:
			task.elapsed += delta
			if Vector2(task.elapsed,0).x<task.duration:
				continue
		if task.alarm:
			finish(task)
		else:
			task.state = RUNNING
		ready.append(task)
	return ready
