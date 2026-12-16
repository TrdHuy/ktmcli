extends SceneTree

const Jobs = preload("res://infra/content/background_jobs.gd")
const Queue = preload("res://infra/network/driver/request_queue.gd")
const Maps = preload("res://infra/content/offline_maps.gd")

class Work extends Jobs.Job:
	var count := 0

	func execute():
		report(20)
		count += 1
		report(85)

func _initialize():
	verify.call_deferred()

func verify():
	batch()
	await workers()
	await changed_map()
	print("PASS deferred service queue and background job lifecycle")
	quit()

func batch():
	var scheduler := Queue.new()
	scheduler.enqueue("",Queue.Mode.GET,0)
	scheduler.enqueue("first",Queue.Mode.GET_PROGRESS,1,11,3)
	scheduler.enqueue("first",Queue.Mode.GET_PROGRESS,2,12,9)
	scheduler.enqueue("first",Queue.Mode.BINARY,3,13,1,PackedByteArray([1]))
	scheduler.enqueue("second",Queue.Mode.GET_WITH_DATA,4,14,1)
	assert(scheduler.active.is_empty())
	var starts := scheduler.dispatch(10)
	assert(starts.size()==2 and starts[0].method=="GET")
	var first:int = starts[0].id
	var state := {first:{"progress":0.25}}
	assert(scheduler.update(13,state)==[{"id":1,"progress":0.25}])
	state[first] = {"done":true,"status":404}
	var events := scheduler.update(14,state)
	assert(events.size()==3)
	for i in 3:
		assert(events[i].id==i+1 and events[i].argument==11+i and events[i].response.status==404)
	assert(scheduler.update(40,{}).is_empty())
	assert(scheduler.update(40.01,{})==[{"id":4,"response":null,"argument":"second"}])
	scheduler.enqueue("first",Queue.Mode.BINARY,5,null,1,PackedByteArray([4]))
	scheduler.enqueue("second",Queue.Mode.FORM,6,null,2,{"data":1})
	scheduler.enqueue("third",Queue.Mode.GET,7,null,2)
	scheduler.enqueue("third",Queue.Mode.GET_PROGRESS,8)
	starts = scheduler.dispatch(50)
	assert(starts[0].id!=first and starts[0].type=="application/octet-stream")
	assert(starts[1].method=="POST" and starts[1].body=={"data":1})
	assert(scheduler.update(52,state).is_empty())
	events = scheduler.update(53,{})
	assert(events.size()==3 and events[0].id==6 and events[1].id==7 and events[2].id==8)
	assert(scheduler.update(81,{})==[{"id":5,"response":null,"argument":"first"}])
	assert(scheduler.active.is_empty() and scheduler.pending.is_empty())

func workers():
	var pool := Jobs.new()
	var one := Work.new()
	var two := Work.new()
	assert(one.busy)
	pool.submit(one,true)
	pool.submit(two,false,true)
	assert(one.busy and two.busy and one.count==1 and one.events.is_empty())
	assert(one.id!=two.id and pool.jobs.size()==2)
	pool.update()
	assert(not one.busy and two.busy and one.events==[{"progress":85},{"completed":true}])
	pool.update()
	assert(not two.busy and pool.jobs.is_empty())
	var original := one.id
	pool.submit(one)
	pool.shutdown()
	assert(one.id==original and one.count==2 and not one.busy)
	# A frame between the two reports publishes both. Within one frame,
	# only the most recent percentage is observed. Cover both schedules.
	var split := Work.new()
	split.report(20)
	split.publish()
	split.publish()
	split.report(85)
	split.publish()
	assert(split.events==[{"progress":20},{"progress":85}])
	var async_work := Work.new()
	assert(await Jobs.run(async_work))
	assert(async_work.count==1 and not async_work.busy)
	assert(async_work.events==two.events or async_work.events==split.events+[{"completed":true}])

class Store:
	func path(_item:Dictionary):
		return "res://missing-test-image-pack.zip"

class Content:
	var store := Store.new()
	func ensure(_item:Dictionary,_progress:Dictionary):
		return true

func sample_pending(progress:Dictionary,samples:Array):
	samples.append(progress.done+progress.get("verifying_bytes",0))

func changed_map():
	var model := Maps.new()
	model.pending[4] = {"size":12,"parts":["images"],"tiles":3,"doc":{"images":{"size":12}}}
	var progress := {}
	var samples := []
	sample_pending.call_deferred(progress,samples)
	model.clear.call_deferred()
	assert(await model.download(Content.new(),4,progress)=="download")
	assert(not model.transferring and progress.done==0 and not progress.has("verifying_bytes"))
	assert(samples==[12])
	model.pending[4] = {"size":12,"parts":["images"],"tiles":3,"doc":{"images":{"size":12}}}
	sample_pending.call_deferred(progress,samples)
	assert(await model.download(Content.new(),4,progress)=="unpack")
	assert(samples==[12,12])
	assert(model.pending.has(4) and progress.done==0 and not progress.has("verifying_bytes"))
