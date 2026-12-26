extends RefCounted

var elapsed := 0.0
var last := 0
var fps := 0.0

func record(frame:int,seconds:float):
	if seconds>elapsed:
		fps = (frame-last)/(seconds-elapsed)
	last = frame
	elapsed = seconds

func battery() -> int:
	if not Engine.has_singleton("AndroidRuntime"):
		return -1
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity()
	if activity==null:
		return -1
	var service = activity.getSystemService("batterymanager")
	if service==null:
		return -1
	const CAPACITY := 4
	var value:int = service.getIntProperty(CAPACITY)
	return value if value>=0 and value<=100 else -1
