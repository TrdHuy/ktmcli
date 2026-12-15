extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const FRAME_INTERVAL := 5
const WALK := 2
const RUN := 3
const DEATH := 10

# The network table is authoritative immediately. Scene actors appear in FIFO order.
var live := {}
var pending := []
var last_frame := -1
var inserted := 0

func clear():
	live.clear()
	pending.clear()
	last_frame = -1
	inserted = 0

func receive(row:Dictionary):
	if row[9]>0:
		pending.append(row)
	elif live.has(row[1]):
		live[row[1]] = row

func depart(id:int):
	live.erase(id)
	# Keep the frame slot but never reintroduce a previous visit after ID reuse.
	for i in pending.size():
		if pending[i].get(1)==id:
			pending[i] = {}

func advance(frame:int) -> int:
	if frame==last_frame or frame%FRAME_INTERVAL or pending.is_empty():
		return 0
	last_frame = frame
	var row:Dictionary = pending.pop_front()
	if not row or row[9]<=0:
		return 0
	inserted = row[1]
	live[inserted] = row
	return inserted

func loaded(payload:PackedByteArray,steering:Array) -> bool:
	var reply = Proto.decode("load_already_data",Proto.unwrap(payload),[1])
	if reply==null or not live.has(reply[1]):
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
