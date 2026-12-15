extends RefCounted

# A completion alone never emits finish. It must be followed by another start.
var waiting:Array[Dictionary] = []
var current := {}
var completed := false
var events:Array[Dictionary] = []

func enqueue(process:Dictionary,finish:Dictionary):
	waiting.append({"process":process,"finish":finish})

func tick():
	if waiting.is_empty() or (current and not completed):
		return
	if current and current.finish:
		events.append(current.finish)
	current = waiting.pop_front()
	completed = false
	if current.process:
		events.append(current.process)

func drain() -> Array:
	var batch := events
	events = []
	return batch
