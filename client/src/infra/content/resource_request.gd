extends HTTPRequest

# One request node per transfer. Parallel map and offline requests must not
# share a response code, and callers must be able to inspect it on failure.
var completed := false
var failed := false
var response_code := 0
var first_chunk := -1

# The progress panels see one sample per 100 ms. Performance measurements
# observe the original transfer independently, including the first byte.
class Progress:
	var next_ms := 0
	var received := 0

	func report(now:int,count:int,length:int):
		if now<next_ms:
			return
		received = clampi(count,0,length) if length>0 else 0
		next_ms = now+100

	func get_downloaded_bytes() -> int:
		return received

var display:Progress
# Cỡ gói theo danh mục, 0 khi không biết trước. Bản web không bao giờ biết cỡ từ trả lời HTTP: HTTPClient của Godot luôn trả -1
# ở đó, nên thanh tải đứng ở 0% tới lúc tải xong (KiemTheMobile#372).
var expected := 0

func sample_body():
	var now := Time.get_ticks_msec()
	if first_chunk<0 and get_downloaded_bytes()>0:
		first_chunk = now
	if display and now>=display.next_ms:
		var length := get_body_size()
		display.report(now,get_downloaded_bytes(),length if length>0 else expected)

# HTTPRequest.timeout runs on frame time. After one long frame, such as the
# 45 s first frame of a slow phone loading the game, it fires before the
# request even leaves, and the catalog fails with no network traffic.
# This budget counts at most STALL_MS of each frame instead.
const STALL_MS := 250
var budget_ms := 0
var last_tick := 0

func start_budget(seconds:float):
	timeout = 0
	budget_ms = int(seconds*1000)
	last_tick = Time.get_ticks_msec()
	get_tree().process_frame.connect(spend_budget)

func stop_budget():
	if get_tree().process_frame.is_connected(spend_budget):
		get_tree().process_frame.disconnect(spend_budget)

# A download the player is watching may be slow but must not stand still:
# with patience_ms set, every new byte refills the budget.
var patience_ms := 0
var seen := 0

func spend_budget():
	var now := Time.get_ticks_msec()
	if patience_ms>0 and get_downloaded_bytes()>seen:
		seen = get_downloaded_bytes()
		budget_ms = patience_ms
	budget_ms -= mini(now-last_tick,STALL_MS)
	last_tick = now
	if budget_ms<=0:
		stop_budget()
		cancel_request()
		request_completed.emit(RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray())

# The web export has no threads. A threaded cancel waits for the server.
# Optional downloads (KiemTheMobile#315) give up while the game is opening, so
# they run unthreaded: one larger read per frame and an immediate cancel.
var optional := false

func threaded() -> bool:
	return not optional and not OS.has_feature("web")

const Cached = preload("cached_resource.gd")

static func cached(path:String,limit:int) -> Array:
	var file := Cached.open(path,limit)
	if not file:
		return []
	var size := file.get_length()
	var data := file.get_buffer(size)
	file.close()
	return [data] if data.size()==size else []

func _failure():
	failed = true

func _complete(progress:Dictionary):
	progress.response_code = response_code
	completed = true

func _finish(progress:Dictionary,result:Array) -> Array:
	if result.is_empty():
		_failure()
	_complete(progress)
	return result

func read(url:String,limit:int,destination:="",progress:Dictionary={}) -> Array:
	completed = false
	failed = false
	response_code = 0
	first_chunk = -1
	progress.erase("response_code")
	if url.begins_with("user://"):
		var local := []
		if destination.is_empty():
			local = await Cached.read(url,limit,get_tree()) if OS.has_feature("web") else cached(url,limit)
		return _finish(progress,local)
	var limit_seconds := 12.0 if destination.is_empty() else 120.0
	use_threads = threaded()
	if optional:
		download_chunk_size = 1048576
	max_redirects = 0
	accept_gzip = false
	body_size_limit = limit
	expected = 0 if destination.is_empty() else limit
	# In the 4.7.2 web export, HTTPRequest removes its output file before
	# request_completed, even after a full 200 response. Stage only a bounded
	# response, then let the existing installer verify length and SHA.
	var web_stage := OS.has_feature("web") and not destination.is_empty()
	if web_stage and progress.has("pack_deadline"):
		var remaining := int(progress.pack_deadline)-Time.get_ticks_msec()
		if remaining<=0:
			return _finish(progress,[])
		limit_seconds = minf(limit_seconds,remaining/1000.0)
	download_file = "" if web_stage else destination
	var timed := progress.has("measure")
	var start := Time.get_ticks_msec() if timed else 0
	var answer := []
	if request(url)==OK:
		seen = 0
		start_budget(patience_ms/1000.0 if patience_ms>0 else limit_seconds)
		if progress.has("total"):
			display = Progress.new()
			display.report(Time.get_ticks_msec(),0,0)
			progress.request = display
		if timed or display:
			first_chunk = -1 if timed else 0
			get_tree().process_frame.connect(sample_body)
		answer = await request_completed
		stop_budget()
		if timed or display:
			get_tree().process_frame.disconnect(sample_body)
			display = null
		if timed:
			var end := Time.get_ticks_msec()
			var measure:Dictionary = progress.measure
			if not measure.has("requests"):
				measure.requests = []
			# The main thread can observe data only at frame boundaries.
			# If all data arrived in one frame, leave both fractions unknown.
			var count := maxi(get_downloaded_bytes(),answer[3].size())
			measure.network = measure.get("network",0)+end-start
			measure.bytes = measure.get("bytes",0)+count
			var kind := "pack" if destination else ("loading" if url.ends_with("loading.png") else "manifest")
			measure.requests.append({"kind":kind,"status":answer[1],"ms":end-start,"bytes":count,
				"first":first_chunk-start if first_chunk>=0 else -1,
				"body":end-first_chunk if first_chunk>=0 else -1})
		progress.erase("request")
		response_code = answer[1]
	if answer.is_empty() or answer[0]!=RESULT_SUCCESS or response_code!=200:
		return _finish(progress,[])
	if web_stage:
		var body:PackedByteArray = answer[3]
		preload("browser_buffers.gd").response(body.size())
		if body.size()>limit:
			return _finish(progress,[])
		var writer := preload("download_writer.gd").new(destination)
		writer.declared = get_body_size()
		var written := body.is_empty() or writer.append(body,body.size())
		if not writer.finish() or not written:
			return _finish(progress,[])
		answer[3] = PackedByteArray()
	return _finish(progress,[answer[3]])
