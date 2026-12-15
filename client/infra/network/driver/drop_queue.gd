extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const FRAME_INTERVAL := 5
const LIFETIME_MS := 60000

var catalog := {}
var pending := []
var live := {}
var expires := {}
var last_frame := -1

func clear():
	pending.clear()
	live.clear()
	expires.clear()
	last_frame = -1

func receive(command:int,payload:PackedByteArray):
	match command:
		147:
			var row = Proto.decode("new_goods_pack_data",Proto.unwrap(payload),[2,5])
			if row!=null and catalog.has(str(row[5])):
				pending.append(row)
		148:
			var fields := payload.get_string_from_utf8().split(":")
			if fields.size()!=2 or not fields[0].is_valid_int() or not fields[1].is_valid_int():
				return
			var id := int(fields[0])
			# A removal may precede the first render or cancel multiple repeated spawns.
			for index in range(pending.size()-1,-1,-1):
				if pending[index][2]==id:
					pending.remove_at(index)
			live.erase(id)
			expires.erase(id)

func advance(frame:int,local_ms:int,server_delta:int):
	if frame==last_frame:
		return
	last_frame = frame
	# The start tick is local. The render pass compares it with the synced clock.
	if expires:
		var server_ms := local_ms+server_delta
		for id in expires.keys():
			if server_ms>=expires[id]:
				live.erase(id)
				expires.erase(id)
	if not pending or frame%FRAME_INTERVAL:
		return
	# Duplicates use one slot in the queue without restarting the visible item.
	var row:Dictionary = pending.pop_front()
	var id:int = row[2]
	if not live.has(id):
		live[id] = row
		expires[id] = local_ms+LIFETIME_MS
