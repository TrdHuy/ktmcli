extends SceneTree

const Dates = preload("res://src/infra/network/driver/date_ticks.gd")

const DatesOld = preload("../out/baseline/infra/network/driver/date_ticks.gd")
const Proto = preload("res://src/infra/network/driver/proto.gd")

func _initialize():
	for ticks in [0,1,Dates.EPOCH,Dates.LAST-1,Dates.LAST]:
		check(ticks)
	for unit in Dates.STEPS:
		check(Dates.EPOCH-unit)
		check(Dates.EPOCH+unit)
	for fields in [{1:-1},{1:0,2:15},{1:3,2:15},{2:6},{2:-1},{2:4294967296},
			{1:"3"},{2:0.0},{1:9223372036854775807},{1:Dates.EPOCH*2+1,2:5}]:
		assert(Dates.from_fields(fields)==null)
	assert(Dates.from_fields({})==Dates.EPOCH)
	for invalid in [-1,Dates.LAST+1]:
		assert(Dates.to_fields(invalid)==DatesOld.script_split(invalid))
	print("PASS date fields ","native")
	quit()

func check(ticks:int):
	var pair := Dates.to_fields(ticks)
	assert(pair==DatesOld.script_split(ticks))
	assert(Dates.from_fields({1:pair[0],2:pair[1]})==ticks)
	var wire := PackedByteArray()
	Proto.append_value(wire,1,"date",ticks,true)
	assert(Proto.parse(PackedStringArray(["date"]),{},wire)=={1:ticks})
