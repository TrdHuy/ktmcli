extends RefCounted

class Job:
	var id := 0
	var handle := -1
	var busy := true
	var joined := false
	var events := []
	var error := OK
	var lock := Mutex.new()
	var changed := false
	var percentage := 0

	func execute():
		pass

	func report(value:int):
		lock.lock()
		percentage = value
		changed = true
		lock.unlock()

	func publish():
		lock.lock()
		if changed:
			changed = false
			events.append({"progress":percentage})
		lock.unlock()

	func join():
		if not joined:
			error = WorkerThreadPool.wait_for_task_completion(handle)
			joined = true

var jobs:Array[Job] = []
static var serial := 0

func submit(job:Job,synchronous:=false,inline:=false):
	if job in jobs:
		return
	if not job.id:
		serial += 1
		job.id = serial
	job.busy = true
	job.joined = false
	job.error = OK
	jobs.append(job)
	if inline:
		# A single-thread browser export must not wait for a worker thread.
		job.execute()
		job.joined = true
		return
	job.handle = WorkerThreadPool.add_task(job.execute)
	if synchronous:
		job.join()

func update():
	var index := 0
	while index<jobs.size():
		var job := jobs[index]
		if job.joined or WorkerThreadPool.is_task_completed(job.handle):
			job.join()
			job.publish()
			job.busy = false
			job.events.append({"completed":true})
			jobs.remove_at(index)
		else:
			job.publish()
		# Removing the current entry defers its immediate successor one tick.
		index += 1

func shutdown():
	for job in jobs:
		job.join()
		job.busy = false
	jobs.clear()

static func run(job:Job) -> bool:
	var manager := new()
	manager.submit(job,false,OS.has_feature("web"))
	while job.busy:
		await Engine.get_main_loop().process_frame
		manager.update()
	return job.error==OK
