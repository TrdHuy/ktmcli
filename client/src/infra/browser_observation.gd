extends RefCounted

# Read-only QA bridge. Never call session.snapshot() here: it drains gameplay events.
var next_ms := 0
var started := false
# Extra fields such as the spectator label, set by main before publish.
var extra := {}

static func available() -> bool:
	return OS.has_feature("web") and OS.is_debug_build() and not OS.has_feature("editor")

func due(now:int,login_visible:=false) -> bool:
	# The login screen can open and close between two quarter-second samples.
	started = started or login_visible
	if now<next_ms:
		return false
	next_ms = now+250
	return true

func sample(scene:String,frame:int,active:Array,playing:bool,role:Dictionary,point:Vector2) -> Dictionary:
	var ids := active.duplicate()
	ids.sort()
	started = started or "login" in ids
	var stage := "none" if started else "bootstrap"
	if "map-loading" in ids:
		stage = "map"
	elif "game-loading" in ids:
		stage = "game"
	elif "resource-update" in ids:
		stage = "resources"
	var items = null
	if role.get(27) is Array:
		items = []
		for item in role[27]:
			items.append({"id":item.get(2,0),"count":item.get(9,0),"usingSlot":item.get(3,0)})
	return {"scene":scene,"frame":frame,"uiIds":ids,"loading":stage,"playing":playing,
		"rid":role.get(1,0),"role":role.get(2,""),"map":role.get(12,0),"level":role.get(5,0),
		"x":int(point.x),"y":int(point.y),"hp":role.get(16,0),"mp":role.get(18,0),
		"money":role.get(7,0),"boundMoney":role.get(41,0),"experience":role.get(9,0),"items":items}

func publish(scene:String,ids:Array,online:bool,point:Vector2,phase:String,role:Dictionary):
	if not available():
		return
	var bridge = Engine.get_singleton("JavaScriptBridge")
	if not bridge:
		return
	var state := sample(scene,Engine.get_process_frames(),ids,online and phase=="playing",
		role,point if online else Vector2.ZERO)
	state.merge(preload("res://infra/content/browser_buffers.gd").snapshot())
	state.merge(extra)
	var window = bridge.get_interface("window")
	window.__ktmObservation = bridge.get_interface("JSON").parse(JSON.stringify(state))
