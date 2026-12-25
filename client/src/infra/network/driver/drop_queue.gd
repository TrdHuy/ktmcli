extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const LIFETIME_MS := 60000

var catalog := {}
var pending := []
var live := {}
var expires := {}
var last_frame := -1

# Dictionary enumeration in the client reuses the most recently vacated
# slot. Keep this order independent from the public drop insertion order.
var slots := []
var vacant := []
var positions := {}
var snapshot := []
var cursor := 0
var used := 0
# ktmcore/scene: the C++ queue decides arrival, expiry and slot reuse.
var mirror := KtmDrops.new()

func clear():
	mirror.clear()
	pending.clear()
	live.clear()
	expires.clear()
	slots.clear()
	vacant.clear()
	positions.clear()
	snapshot.clear()
	cursor = 0
	used = 0
	last_frame = -1

func receive(command:int,payload:PackedByteArray):
	match command:
		147:
			var row = Proto.decode("new_goods_pack_data",Proto.unwrap(payload),[2,5])
			if row!=null and catalog.has(str(row[5])):
				enqueue(row)
		148:
			var fields := payload.get_string_from_utf8().split(":")
			if fields.size()!=2 or not fields[0].is_valid_int() or not fields[1].is_valid_int():
				return
			var id := int(fields[0])
			# A removal may precede the first render or cancel multiple repeated spawns.
			for index in range(pending.size()-1,-1,-1):
				if pending[index][2]==id:
					pending.remove_at(index)
			remove(id)

# A decoded drop waits for its render frame in both queues.
func enqueue(row:Dictionary):
	pending.append(row)
	mirror.receive(row[2])

# Removal from outside the queue: the core queue drops it too.
func remove(id:int):
	mirror.remove(id)
	vacate(id)

func vacate(id:int):
	if not positions.has(id):
		return
	var slot:int = positions[id]
	vacant.append(slot)
	slots[slot] = null
	positions.erase(id)
	live.erase(id)
	expires.erase(id)

func advance(frame:int,local_ms:int,server_delta:int):
	var decided:Dictionary = mirror.advance(frame,local_ms,server_delta)
	if frame==last_frame:
		return
	last_frame = frame
	for id in decided.expired:
		vacate(id)
	if not decided.consumed:
		return
	var row:Dictionary = pending.pop_front()
	var id:int = row[2]
	if live.has(id):
		return
	var native_slots:Array = mirror.slots()
	var slot := native_slots.find(id)
	if slot<slots.size():
		vacant.erase(slot)
		slots[slot] = id
	else:
		slots.append(id)
	positions[id] = slot
	live[id] = row
	expires[id] = local_ms+LIFETIME_MS
