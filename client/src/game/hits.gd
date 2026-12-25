extends RefCounted

var active := [0,0,0,0]
var pending := {}
var last := {}
var flying := []
# Queues, intervals, pools and flight come from ktmcore gameplay/feedback.
var mirror := KtmHits.new()

func clear():
	mirror.clear()
	active.fill(0)
	pending.clear()
	last.clear()
	flying.clear()

# The actor left the scene: drop its queued labels and display interval.
func forget(id:int):
	mirror.forget(id)
	pending.erase(id)
	last.erase(id)

# Targets with queued labels, in the order they were first queued.
func waiting() -> Array:
	return mirror.waiting()

# Targets still inside their 100 ms interval, ascending.
func recent() -> Array:
	return mirror.recent()

func reset_intervals():
	mirror.reset_intervals()
	last.clear()

func queue(event:Dictionary,point:Vector2):
	mirror.queue(event,point)

func advance(now:int,origin:Vector2,hero=null,players:Dictionary={},monsters:Dictionary={},fallen:Dictionary={},turns:Variant=null) -> Array:
	var labels:Array = mirror.advance(now,origin,hero,players,monsters,fallen,turns)
	flying = labels
	return flying
