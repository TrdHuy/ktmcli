extends RefCounted

# Pausing affects the rendered animation, not movement packets, the camera,
# actor opacity, status colors or the lifetime of a combat action.
const MODEL := ["action","facing","fraction","outfit","glow"]
var last := {}

func reset():
	last.clear()

func leader(state:Dictionary,paused:bool):
	if paused and last:
		# Keep the live action and timing available to audio and the HUD.
		state.paused_model = last
		state.outfit = last.outfit
		state.glow = last.glow
		return
	if state.has("body_frame"):
		last.body_frame = state.body_frame
	else:
		last.erase("body_frame")
	for key in MODEL:
		last[key] = state[key]

static func hold(peer:Dictionary,paused:bool,hidden:bool) -> bool:
	if hidden:
		# Showing a hidden peer starts its current action from the beginning.
		peer.action = ""
	return (paused or hidden) and peer.has("model_frame")

static func present(peer:Dictionary,id:int,where:Vector2,stall:String,pose:Dictionary={}) -> Dictionary:
	if pose:
		peer.model_frame = pose
	var entry := {"depth":peer.conditions.opacity.depth,"id":id,"pos":where,"title":peer.title,"stall":stall,"tint":peer.conditions.tint()}
	entry.merge(peer.model_frame)
	return entry
