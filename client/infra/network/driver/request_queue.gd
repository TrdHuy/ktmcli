extends RefCounted

var native_queue := KtmRequests.new()

# Compatibility scheduler for the unused pre-session request service.
# Transport and completion are supplied externally. No socket is opened here.
enum Mode { GET_WITH_DATA, BINARY, GET, FORM, GET_PROGRESS }

func enqueue(path:String,mode:Mode,listener:int,argument=null,timeout:=0,body=null):
	native_queue.enqueue(path,mode,listener,argument,timeout,body)

# Called on the next coroutine frame. The first request owns the payload and
# timer even if a later observer asked for another method on the same URL.
func dispatch(now:float) -> Array:
	return native_queue.dispatch(now)

func update(now:float,states:Dictionary) -> Array:
	return native_queue.update(now,states)
