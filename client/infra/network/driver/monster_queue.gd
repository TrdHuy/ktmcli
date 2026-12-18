extends RefCounted

const WALK := 2

# The network table is authoritative immediately. Scene actors appear in FIFO order.
var live := {}
var pending := []
var last_frame := -1
var inserted := 0
# ktmcore/scene: the C++ queue runs in step and decides each frame slot.
var mirror := KtmMonsterQueue.new()

func clear():
	mirror.clear()
	live.clear()
	pending.clear()
	last_frame = -1
	inserted = 0

func receive(row:Dictionary):
	mirror.receive(row[1],row.get(9,0))
	if row[9]>0:
		pending.append(row)
	elif live.has(row[1]):
		live[row[1]] = row

func depart(id:int):
	mirror.depart(id)
	live.erase(id)
	# Keep the frame slot but never reintroduce a previous visit after ID reuse.
	for i in pending.size():
		if pending[i].get(1)==id:
			pending[i] = {}

func advance(frame:int) -> int:
	var head:Dictionary = pending[0] if pending else {}
	var decided:Array = mirror.advance(frame,head.get(9,0))
	if not decided[0]:
		return 0
	var row:Dictionary = pending.pop_front()
	if not decided[1]:
		return 0
	inserted = decided[1]
	live[inserted] = row
	return inserted

func loaded(reply:Dictionary,steering:Array) -> bool:
	var decided:Dictionary = mirror.loaded(reply,live[reply[1]].get(9,0) if live.has(reply[1]) else 0)
	if decided.is_empty():
		return false
	var id:int = reply[1]
	var row:Dictionary = live[id]
	if decided.dead:
		row = row.duplicate()
		row[9] = 0
		live[id] = row
	row[6] = reply[2]
	row[7] = reply[3]
	row[8] = reply[4]
	var path:String = reply[6] if reply[6] is String else ""
	if decided.moving:
		steering.append({"monster":id,"from":Vector2(reply[2],reply[3]),
			"to":Vector2(reply[7],reply[8]) if not path else Vector2(-1,-1),
			"nodes":path,"walk":decided.walk,"direction":reply[4]})
	else:
		steering.append({"monster":id,"spawn":Vector2(reply[2],reply[3]),"direction":reply[4]})
	return true
