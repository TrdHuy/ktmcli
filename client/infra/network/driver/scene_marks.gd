extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
static var scene_events_core := KtmSceneEvents.new()
const COMMAND = 50009
var pending := []

func receive(body:PackedByteArray):
	var list = Proto.parse(PackedStringArray(["*g2_c_show_debug_object"]),{1:[]},Proto.unwrap(body))
	if not list:
		return
	# ktmcore/scene: which marks are drawn comes from ktmcore.
	pending.append_array(scene_events_core.marks(list).map(func(mark): return {"point":Vector2(mark[0],mark[1]),"size":mark[2],"seconds":mark[3]}))

func take() -> Array:
	var result := pending
	pending = []
	return result
