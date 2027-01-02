# Máy đang chạy và trang web chứa game.
extends "contract/device.gd"

const Browser = preload("browser_observation.gd")
const FEEL := "feel"
var services
var probe = Browser.new() if Browser.available() else null
var drawn := false
# Rung và giảm chuyển động, chỉ nhớ trên máy này.
var feel_path := "user://feel.cfg"

func _init(source):
	services = source

func launch() -> Launch:
	var result := Launch.new()
	result.platform = OS.get_name()
	result.origin = services.gateway.address()
	result.reachability = reachability()
	result.remembers = services.accounts.supported()
	result.trace_portals = services.trace_portals()
	result.trace_panels = OS.has_feature("qa_load_perf") and services.trace.enabled()
	read_feel(result)
	var request:Dictionary = services.watch_request()
	if request:
		result.watch_route = request.route
		# Trang không đưa vé thì ticket là null.
		result.watch_ticket = request.ticket if request.ticket else ""
	return result

# Thiếu file, file hỏng hay giá trị sai kiểu thì giữ mặc định của Launch.
func read_feel(result:Launch):
	var file := ConfigFile.new()
	if not FileAccess.file_exists(feel_path) or file.load(feel_path)!=OK:
		return
	for name in ["vibration","calm"]:
		result.set(name,file.get_value(FEEL,name,result.get(name)))    # sai kiểu thì Godot bỏ qua

func save_feel(vibration:bool,calm:bool) -> void:
	var file := ConfigFile.new()
	file.set_value(FEEL,"vibration",vibration)
	file.set_value(FEEL,"calm",calm)
	file.save(feel_path)

func vibrate(milliseconds:int) -> void:
	Input.vibrate_handheld(milliseconds)

# Loại mạng của máy, đọc trước khi kiểm bản cập nhật. Android trả lời qua ConnectivityManager.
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

# Android phủ một lớp mờ lên view đang giữ focus khi máy rời chế độ chạm (phím rời, tay cầm). Khung vẽ của Godot chiếm cả
# màn hình nên cả game tối đi 14% (KiemTheMobile#547). View chỉ được sửa trên luồng giao diện của Android.
func keep_bright() -> void:
	if OS.get_name()!="Android" or not Engine.has_singleton("AndroidRuntime"):
		return
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity()
	var canvas = activity.getGodot().getRenderView() if activity else null
	# Android 7 chưa có lớp mờ này, cũng chưa có hàm tắt.
	if canvas==null or not canvas.has_java_method("setDefaultFocusHighlightEnabled"):
		return
	activity.runOnUiThread(runtime.createRunnableFromGodotCallable(func(): canvas.setDefaultFocusHighlightEnabled(false)))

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
	var trace:RefCounted = services.trace
	match step:
		"login_ui_ready":
			trace.finish(step)
		"reveal":
			trace.reveal(detail)
		"move":
			trace.moved(detail)
		"blocked":
			trace.blocked(detail)
		_:
			trace.mark(step)

func observe_due(login_visible:bool) -> bool:
	return probe!=null and probe.due(Time.get_ticks_msec(),login_visible)

func observe(state:Observation) -> void:
	if not probe:
		return
	probe.extra = state.extra
	probe.publish(state.scene,state.screens,state.online,state.hero,services.gateway.phase(),services.gateway.character(),services.library.buffer_report())
