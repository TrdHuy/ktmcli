extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const COMMAND = 50009
var pending := []

func receive(body:PackedByteArray):
	var list = Proto.parse(PackedStringArray(["*g2_c_show_debug_object"]),{1:[]},Proto.unwrap(body))
	if not list:
		return
	# ktmcore/scene: which marks are drawn comes from ktmcore.
	pending.append_array(Core.route("scene",&"KtmSceneEvents","scene marks",func(core):
		return core.marks(list).map(func(mark): return {"point":Vector2(mark[0],mark[1]),"size":mark[2],"seconds":mark[3]}),
		script_marks.bind(list)))

static func script_marks(list:Dictionary) -> Array:
	var marks := []
	for item in list[1]:
		if item[3]>0 and is_finite(item[4]):
			marks.append({"point":Vector2(item[1],item[2]),"size":item[3],"seconds":item[4]})
	return marks

func take() -> Array:
	var result := pending
	pending = []
	return result
