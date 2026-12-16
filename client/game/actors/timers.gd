extends RefCounted

enum { WAITING, TICK, DONE }
var jobs := {}

func once(key:String,now:int,delay:int):
	jobs[key] = {"next":now+delay,"period":0,"duration":0.0,"elapsed":0.0}

func repeat(key:String,now:int,duration:float,period:int):
	assert(period>0)
	jobs[key] = {"next":now,"period":period,"duration":duration,"elapsed":0.0}

func cancel(key:String):
	jobs.erase(key)

func advance(key:String,now:int) -> int:
	var job:Dictionary = jobs.get(key,{})
	if not job or now<job.next:
		return WAITING
	if job.elapsed>=job.duration:
		cancel(key)
		return DONE
	job.next = now+job.period
	# Match single-precision elapsed time after each coroutine yield.
	job.elapsed = Vector2(job.elapsed+Vector2(job.period/1000.0,0).x,0).x
	return TICK
