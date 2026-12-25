extends RefCounted

# A request belongs to a scene. Waiters from a retired scene can never
# acknowledge a later prompt, even when the new scene needs the same digest.
class Job extends RefCounted:
	signal retry(accepted:bool)
	signal finished(available:bool)
	var serial := 0
	var key := ""

var active := {}
var waiting := []
var sequence := 0

func start(key:String) -> Job:
	var job := Job.new()
	job.key = key
	active[key] = job
	return job

func pause(job:Job):
	sequence += 1
	job.serial = sequence
	waiting.append(job)

func prompt() -> int:
	return waiting.front().serial if waiting else 0

func answer(serial:int):
	if waiting and serial==prompt():
		var job:Job = waiting.pop_front()
		job.retry.emit(true)

func finish(job:Job,available:bool):
	if active.get(job.key)!=job:
		return
	active.erase(job.key)
	job.finished.emit(available)

func cancel():
	var queued := waiting
	var jobs := active
	waiting = []
	active = {}
	for job in queued:
		job.retry.emit(false)
	for job in jobs.values():
		job.finished.emit(false)
