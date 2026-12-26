# Máy đang chạy và trang web chứa game.
extends "contract/device.gd"

const Browser = preload("browser_observation.gd")
var services
var probe = Browser.new() if Browser.available() else null
var drawn := false

func _init(source):
	services = source

func launch() -> Launch:
	var result := Launch.new()
	result.platform = OS.get_name()
	result.origin = services.origin()
	result.reachability = reachability()
	result.remembers = services.accounts.supported()
	result.trace_portals = services.trace_portals()
	result.trace_panels = OS.has_feature("qa_load_perf") and services.perf.enabled
	var request:Dictionary = services.watch_request()
	if request:
		result.watch_route = request.route
		# Trang không đưa vé thì ticket là null.
		result.watch_ticket = request.ticket if request.ticket else ""
	return result

# Bản sao của platform/reachability.gd: file đó còn được app/main.gd dùng, và gọi vào nó từ đây là vi phạm
# ranh giới mới. Bỏ một trong hai khi main.gd chuyển sang cửa này.
# Lỗi hoặc thiếu quyền trả "unknown", không bao giờ chặn người chơi.
func reachability() -> String:
	if OS.get_name()!="Android" or not Engine.has_singleton("AndroidRuntime"):
		return "unknown"
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity() if runtime else null
	if activity==null or activity.checkSelfPermission("android.permission.ACCESS_NETWORK_STATE")!=0:
		return "unknown"
	var manager = activity.getSystemService("connectivity")
	if manager==null:
		return "unknown"
	var network = manager.getActiveNetwork()
	if network==null:
		return "none"
	var capabilities = manager.getNetworkCapabilities(network)
	if capabilities==null:
		return "none"
	# NetworkCapabilities.TRANSPORT_CELLULAR
	return "carrier" if capabilities.hasTransport(0) else "local"

func saved_account() -> Dictionary:
	return services.accounts.read()

func margin(width:float) -> float:
	return services.margin(width)

func toggle_trial() -> void:
	services.toggle_trial()

func trial() -> Dictionary:
	return services.stats()

func frame_drawn() -> void:
	if not drawn:
		drawn = true
		services.report_frame()
	services.sample()

# Tên mốc ghi ở AGENTS.md.
func mark(step:String,detail:Variant) -> void:
	var perf = services.perf
	match step:
		"login_ui_ready":
			perf.finish(step)
		"reveal":
			perf.reveal(detail)
		"move":
			perf.movement(detail)
		"blocked":
			perf.blocked_by(detail)
		_:
			perf.mark(step)

func observe_due(login_visible:bool) -> bool:
	return probe!=null and probe.due(Time.get_ticks_msec(),login_visible)

func observe(state:Observation) -> void:
	if not probe:
		return
	probe.extra = state.extra
	probe.publish(state.scene,state.screens,state.online,state.hero,services.connection.phase,services.connection.driver.character)
