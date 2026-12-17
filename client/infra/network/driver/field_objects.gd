extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const POINT_BASE := 0x7F400000
const AREA_BASE := 0x7F410000
const INTERVAL := 5

# Gathering points and dynamic areas have independent frame slots. Neither
# payload carries a server clock or a lifespan. Only the server removes them.
var base:int
var pending := []
var live := {}
var rows := {}
var previous_frame := -1
var serial := 0
var mirror := Core.create("scene",&"KtmFieldObjects")

func _init(scene_base:int):
	base = scene_base

func clear():
	if mirror:
		mirror.clear()
	previous_frame = -1
	pending.clear()
	rows.clear()
	live.clear()

func receive(payload:PackedByteArray):
	var bytes := Proto.unwrap(payload)
	var row = Proto.decode("grow_point_object",bytes,[1,2]) if base==POINT_BASE else Proto.decode("dynamic_area",bytes,[1,4])
	if row!=null:
		pending.append(row)
		if mirror:
			mirror.receive(row[1])

func erase(id:int) -> bool:
	if not mirror:
		return script_erase(id)
	var decided:bool = mirror.erase(id)
	var original := script_erase(id)
	if Core.mode("scene")!="native":
		Core.check("scene","object erase",decided,original)
		return original
	return decided

func script_erase(id:int) -> bool:
	for index in range(pending.size()-1,-1,-1):
		if pending[index][1]==id:
			pending.remove_at(index)
	rows.erase(id)
	return live.erase(id)

func advance(frame:int) -> bool:
	if not mirror:
		return script_advance(frame)
	var head:int = pending[0][1] if pending else 0
	var decided:Array = mirror.advance(frame)
	if Core.mode("scene")!="native":
		var original := script_advance(frame)
		Core.check("scene","object advance",decided,[head,serial] if original else [])
		return original
	if decided.is_empty():
		return false
	serial = decided[1]-1
	place(pending.pop_front())
	return true

func script_advance(frame:int) -> bool:
	if frame==previous_frame or frame%INTERVAL or pending.is_empty():
		return false
	previous_frame = frame
	place(pending.pop_front())
	return true

func place(row:Dictionary):
	var id:int = row[1]
	var point := base==POINT_BASE
	var resource:int = row[2] if point else row[4]
	var label = row[3] if point else row[5]
	var x:int = row[4] if point else row[2]
	var y:int = row[5] if point else row[3]
	# The raw ID is used for collection. The scene needs a distinct sprite key
	# even if a replacement has identical coordinates and art.
	serial += 1
	live[id] = row
	var actor := [base+id,resource,false,"gather" if point else "zone",serial]
	rows[id] = [base+id,resource,label,x,y,0,false,actor]
