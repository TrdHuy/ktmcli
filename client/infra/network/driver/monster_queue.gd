extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

const FRAME_INTERVAL := 5
const WALK := 2
const RUN := 3
const DEATH := 10

# The network table is authoritative immediately. Scene actors appear in FIFO order.
var live := {}
var pending := []
var last_frame := -1
var inserted := 0
# ktmcore/scene: the C++ queue runs in step and decides each frame slot.
var mirror := Core.create("scene",&"KtmMonsterQueue")

func clear():
	if mirror:
		mirror.clear()
	live.clear()
	pending.clear()
	last_frame = -1
	inserted = 0

func receive(row:Dictionary):
	if mirror:
		mirror.receive(row[1],row.get(9,0))
	if row[9]>0:
		pending.append(row)
	elif live.has(row[1]):
		live[row[1]] = row

func depart(id:int):
	if mirror:
		mirror.depart(id)
	live.erase(id)
	# Keep the frame slot but never reintroduce a previous visit after ID reuse.
	for i in pending.size():
		if pending[i].get(1)==id:
			pending[i] = {}

func advance(frame:int) -> int:
	if not mirror:
		return script_advance(frame)
	var head:Dictionary = pending[0] if pending else {}
	var decided:Array = mirror.advance(frame,head.get(9,0))
	if Core.mode("scene")=="native":
		if not decided[0]:
			return 0
		var row:Dictionary = pending.pop_front()
		if not decided[1]:
			return 0
		inserted = decided[1]
		live[inserted] = row
		return inserted
	var original := script_advance(frame)
	Core.check("scene","monster advance",[decided[1],mirror.pending_size()],[original,pending.size()])
	return original

func script_advance(frame:int) -> int:
	if frame==last_frame or frame%FRAME_INTERVAL or pending.is_empty():
		return 0
	last_frame = frame
	var row:Dictionary = pending.pop_front()
	if not row or row[9]<=0:
		return 0
	inserted = row[1]
	live[inserted] = row
	return inserted

func loaded(reply:Dictionary,steering:Array) -> bool:
	if not mirror:
		return script_loaded(reply,steering)
	var decided:Dictionary = mirror.loaded(reply,live[reply[1]].get(9,0) if live.has(reply[1]) else 0)
	if Core.mode("scene")=="native":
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
	var count := steering.size()
	var original := script_loaded(reply,steering)
	var moved:bool = original and steering.size()>count and steering.back().has("from")
	Core.check("scene","monster loaded",[not decided.is_empty(),decided.get("moving",false)],[original,moved])
	return original

func script_loaded(reply:Dictionary,steering:Array) -> bool:
	if not live.has(reply[1]):
		return false
	var id:int = reply[1]
	var row:Dictionary = live[id]
	if row[9]<=0:
		return false
	var origin := Vector2(reply[2],reply[3])
	var destination := Vector2(reply[7],reply[8])
	var path:String = reply[6] if reply[6] is String else ""
	if reply[5]==DEATH:
		# Mark only the displayed actor dead. HP is owned by the life and revival packets.
		row = row.duplicate()
		row[9] = 0
		live[id] = row
	row[6] = reply[2]
	row[7] = reply[3]
	row[8] = reply[4]
	if reply[5] in [WALK,RUN] and (path or (reply[7]!=-1 and reply[8]!=-1 and origin!=destination)):
		steering.append({"monster":id,"from":origin,"to":destination if not path else Vector2(-1,-1),
			"nodes":path,"walk":reply[5]==WALK,"direction":reply[4]})
	else:
		steering.append({"monster":id,"spawn":origin,"direction":reply[4]})
	return true
