extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const COMMAND = 50009
var pending := []

func receive(body:PackedByteArray):
	var list = Proto.parse(PackedStringArray(["*g2_c_show_debug_object"]),{1:[]},Proto.unwrap(body))
	if not list:
		return
	for item in list[1]:
		if item[3]>0 and is_finite(item[4]):
			pending.append({"point":Vector2(item[1],item[2]),"size":item[3],"seconds":item[4]})

func take() -> Array:
	var result := pending
	pending = []
	return result
