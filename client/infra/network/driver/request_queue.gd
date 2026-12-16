extends RefCounted

const CoreRequests = preload("res://infra/network/driver/core_requests.gd")
var native_queue := CoreRequests.create()

# Compatibility scheduler for the unused pre-session request service.
# Transport and completion are supplied externally. No socket is opened here.
enum Mode { GET_WITH_DATA, BINARY, GET, FORM, GET_PROGRESS }
const DEFAULT_SECONDS := 30
var pending := []
var active := {}
var serial := 0

func enqueue(path:String,mode:Mode,listener:int,argument=null,timeout:=0,body=null):
	if native_queue:
		native_queue.enqueue(path,mode,listener,argument,timeout,body)
		if CoreRequests.mode=="native":
			return
	if path.is_empty():
		return
	# The first two overloads reset their timeout when calling the coroutine.
	if timeout<=0 or mode in [Mode.GET_WITH_DATA,Mode.BINARY]:
		timeout = DEFAULT_SECONDS
	pending.append({"path":path,"mode":mode,"timeout":timeout,"body":body,
		"listener":{"id":listener,"argument":argument,"watch":mode==Mode.GET_PROGRESS}})

# Called on the next coroutine frame. The first request owns the payload and
# timer even if a later observer asked for another method on the same URL.
func dispatch(now:float) -> Array:
	var native := native_queue
	if not native:
		return script_dispatch(now)
	var actual = native.dispatch(now)
	if CoreRequests.mode=="native":
		return actual
	var expected = script_dispatch(now)
	CoreRequests.check("dispatch",actual,expected)
	return expected

func script_dispatch(now:float) -> Array:
	var started := []
	for item in pending:
		if not active.has(item.path):
			serial += 1
			active[item.path] = {"id":serial,"start":now,"timeout":item.timeout,"listeners":[]}
			var post:bool = item.mode in [Mode.FORM,Mode.BINARY] and item.body!=null
			var request := {"id":serial,"path":item.path,"method":"POST" if post else "GET"}
			if post:
				request.body = item.body
				if item.mode==Mode.BINARY:
					request.type = "application/octet-stream"
			started.append(request)
		active[item.path].listeners.append(item.listener)
	pending.clear()
	return started

func update(now:float,states:Dictionary) -> Array:
	var native := native_queue
	if not native:
		return script_update(now,states)
	var actual = native.update(now,states)
	if CoreRequests.mode=="native":
		return actual
	var expected = script_update(now,states)
	CoreRequests.check("update",actual,expected)
	return expected

func script_update(now:float,states:Dictionary) -> Array:
	var events := []
	for path in active.keys():
		var item:Dictionary = active[path]
		var state:Dictionary = states.get(item.id,{})
		var done:bool = state.get("done",false)
		if done or now-item.start>item.timeout:
			for listener in item.listeners:
				events.append({"id":listener.id,"argument":listener.argument if done else path,
					"response":state if done else null})
			active.erase(path)
		elif item.listeners[0].watch:
			events.append({"id":item.listeners[0].id,"progress":state.get("progress",0.0)})
	return events
