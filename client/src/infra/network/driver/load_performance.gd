extends RefCounted

# Durations use a monotonic clock. Never pass payloads, credentials or URLs.
const COMMANDS := {100:"login_on",101:"role_list",104:"init_game",105:"sync_time",106:"play_game",123:"map_change",124:"enter_map"}
var enabled := false
var sequence := 0
var active := 0
var journey := ""
var destination := -1
var portal_id := -1
var attempt := 0
var started := 0
var changed := 0
var previous := ""
var blocker := ""
var stages := ""
var requests := {}
var waiting_for_move := false
var origin := Vector2.ZERO
var startup_age := 0

static func requested(development:bool,query:String,extra:bool) -> bool:
	return development and (extra or "ktmLoadPerf=1" in query.lstrip("?").split("&"))

# Page navigation and process creation precede the first engine tick.
# Unsupported hosts report an unknown age instead of a partial duration.
static func startup_ms() -> int:
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var window = Engine.get_singleton("JavaScriptBridge").get_interface("window")
		if window!=null and window.performance!=null:
			return int(window.performance.now())
	if OS.get_name()=="Android" and Engine.has_singleton("JavaClassWrapper"):
		var classes = Engine.get_singleton("JavaClassWrapper")
		var version = classes.wrap("android.os.Build$VERSION")
		if version!=null and version.SDK_INT>=24:
			var clock = classes.wrap("android.os.SystemClock")
			var process = classes.wrap("android.os.Process")
			if clock!=null and process!=null:
				return maxi(0,int(clock.elapsedRealtime())-int(process.getStartElapsedRealtime()))
	return -1

func boot(query:String):
	var dev := OS.has_feature("debug") or OS.has_feature("qa_load_perf")
	if not dev:
		return
	var extra := false
	if OS.get_name()=="Android" and Engine.has_singleton("AndroidRuntime"):
		var activity = Engine.get_singleton("AndroidRuntime").getActivity()
		if activity!=null:
			extra = activity.getIntent().getBooleanExtra("ktmLoadPerf",false)
	enabled = requested(dev,query if OS.has_feature("web") else "",extra)
	if enabled:
		startup_age = startup_ms()
		begin("startup")
		mark("engine_ready",-1," beforeEngineMs=%d"%startup_age)

func write(id:int,stage:String,detail:String):
	print("[KTMLoadPerf] flow=",id," stage=",stage," ",detail)

func begin(kind:String,map_id:=-1):
	if not enabled:
		return
	finish("interrupted")
	sequence += 1
	active = sequence
	journey = kind
	destination = map_id
	requests.clear()
	waiting_for_move = false
	started = Time.get_ticks_msec()
	previous = ""
	blocker = ""
	stages = ""
	mark("begin")

const REGION_STAGES := {"initialize":"scene_objects","music":"map_music","components":"map_tiles","unpack":"map_unpack"}

# The updater records boundaries on its own clock, including cold-cache work.
# Ignore a completed request if its caller already started another journey.
func prepared_boot(flow:int,measure:Dictionary):
	if not flow or flow!=active or journey!="startup":
		return
	for event in measure.get("boot_stages",[]):
		mark(event[0],event[1])

func prepared(flow:int,measure:Dictionary):
	if not flow or flow!=active:
		return
	for event in measure.get("region_stages",[]):
		mark(REGION_STAGES[event[0]],event[1])

func ensure_enter():
	if enabled and (not active or journey!="enter_game"):
		begin("enter_game")

func blocked_by(reason:String):
	if not active or not reason or blocker==reason:
		return
	blocker = reason
	mark("presentation_wait")

func mark(stage:String,at:=-1,context:=""):
	if not active:
		return
	var now := Time.get_ticks_msec() if at<0 else at
	if previous:
		stages += " %sMs=%d"%[previous,now-changed]
	previous = blocker if stage=="presentation_wait" else stage
	changed = now
	var detail := "journey=%s map=%d sinceStartMs=%d"%[journey,destination,now-started]
	if stage=="presentation_wait":
		detail += " reason="+blocker
	write(active,stage,detail+context)

func finish(result:String):
	if not active:
		return
	var now := Time.get_ticks_msec()
	var total := now-started+(maxi(0,startup_age) if journey=="startup" else 0)
	write(active,"summary","journey=%s map=%d result=%s totalMs=%d%s %sMs=%d"%[journey,destination,result,total,stages,previous,now-changed])
	active = 0

# A task may outlive the journey that started it. A span only carries
# a timestamp and the originating id, never the payload or the driver.
class Span:
	var flow:int
	var start_ms:int

	func _init(id:int):
		flow = id
		start_ms = Time.get_ticks_msec()

	func elapsed() -> int:
		return Time.get_ticks_msec()-start_ms

func measure() -> Span:
	return Span.new(active) if active else null

func end_span(span:Span,stage:String,detail:=""):
	if span!=null:
		write(span.flow,stage,"ms=%d"%span.elapsed()+(" "+detail if detail else ""))

func send(command:int):
	if active and COMMANDS.has(command):
		requests[command] = measure()
		write(active,"server_send","command="+COMMANDS[command])

func receive(command:int,detail:=""):
	if enabled and requests.has(command):
		var span:Span = requests[command]
		requests.erase(command)
		end_span(span,"server_receive","command="+COMMANDS[command]+detail)

func portal(map_id:int,key:int,serial:int,gate:Dictionary={},source:=-1):
	if not enabled:
		return
	# A repeated trigger replaces the timer, even when no reply could
	# be associated. This is not proof that the server received a packet.
	if active and journey=="portal" and requests.has(123):
		write(active,"portal_pending","map=%d key=%d attempt=%d elapsedMs=%d"%[destination,portal_id,attempt,requests[123].elapsed()])
	begin("portal",map_id)
	portal_id = key
	attempt = serial
	mark("portal_request",-1," from=%d teleport=%d attempt=%d"%[source,key,serial])
	if active and gate.has("distance") and gate.has("radius"):
		write(active,"portal_check","gate=%d attempt=%d distance=%.2f radius=%.2f"%[key,serial,gate.distance,gate.radius])
	send(123)

func response(map_id:int,key:int,serial:int,code:int):
	if not active or journey!="portal" or not requests.has(123):
		return
	# Errors 0..4 can carry only the role and error code. Preserve the
	# unresolved request rather than charging a stale reply to this attempt.
	if map_id!=destination or portal_id!=key or (serial>0 and serial!=attempt):
		write(active,"portal_reply_unmatched","map=%d key=%d attempt=%d code=%d"%[map_id,key,serial,code])
		return
	receive(123," to=%d attempt=%d code=%d"%[map_id,serial,code])
	if code!=-1:
		finish("portal_rejected")

func loading(map_id:int):
	if not enabled:
		return
	if not active or (journey!="enter_game" and (journey!="portal" or destination!=map_id)):
		begin("map_load",map_id)
	destination = map_id
	mark("overlay_open")

func reveal(hero:Vector2):
	if active:
		origin = hero
		waiting_for_move = true
		mark("overlay_closed")
		if RenderingServer.frame_post_draw.is_connected(rendered):
			RenderingServer.frame_post_draw.disconnect(rendered)
		RenderingServer.frame_post_draw.connect(rendered.bind(active),CONNECT_ONE_SHOT)

func rendered(id:int):
	if id==active:
		finish("world_frame")

func movement(hero:Vector2):
	if waiting_for_move and hero!=origin:
		waiting_for_move = false
		write(sequence,"first_step","sinceStartMs=%d"%(Time.get_ticks_msec()-started))

const CONFIG_NAMES := ["actor_sheets","effect_icons","spells","items","atlases","tables","sound_visual","travel","hud","interface_icons","portraits","elements"]

func resources(measure:Dictionary):
	if active:
		write(active,"resources","networkMs=%d bytes=%d cacheHits=%d decodeMs=%d"%[
			measure.get("network",0),measure.get("bytes",0),measure.get("hits",0),measure.get("decode",0)])
		for sample in measure.get("requests",[]):
			write(active,"resource_request","kind=%s status=%d ms=%d bytes=%d firstObservedMs=%d bodyMs=%d"%[
				sample.kind,sample.status,sample.ms,sample.bytes,sample.first,sample.body])
		for index in measure.get("times",{}):
			write(active,"config_group","name=%s ms=%d"%[CONFIG_NAMES[index],floori(measure.times[index]/1000.0)])
