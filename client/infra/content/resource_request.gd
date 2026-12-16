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

func sample_body():
	var now := Time.get_ticks_msec()
	if first_chunk<0 and get_downloaded_bytes()>0:
		first_chunk = now
	if display and now>=display.next_ms:
		display.report(now,get_downloaded_bytes(),get_body_size())

const Cached = preload("res://infra/content/cached_resource.gd")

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
	timeout = 12 if destination.is_empty() else 120
	use_threads = not OS.has_feature("web")
	max_redirects = 0
	accept_gzip = false
	body_size_limit = limit
	# In the 4.7.2 web export, HTTPRequest removes its output file before
	# request_completed, even after a full 200 response. Stage only a bounded
	# response, then let the existing installer verify length and SHA.
	var web_stage := OS.has_feature("web") and not destination.is_empty()
	if web_stage and progress.has("pack_deadline"):
		var remaining := int(progress.pack_deadline)-Time.get_ticks_msec()
		if remaining<=0:
			return _finish(progress,[])
		timeout = minf(timeout,remaining/1000.0)
	download_file = "" if web_stage else destination
	var timed := progress.has("measure")
	var start := Time.get_ticks_msec() if timed else 0
	var answer := []
	if request(url)==OK:
		if progress.has("total"):
			display = Progress.new()
			display.report(Time.get_ticks_msec(),0,0)
			progress.request = display
		if timed or display:
			first_chunk = -1 if timed else 0
			get_tree().process_frame.connect(sample_body)
		answer = await request_completed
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
		preload("res://infra/content/browser_buffers.gd").response(body.size())
		if body.size()>limit:
			return _finish(progress,[])
		var writer := preload("res://infra/content/download_writer.gd").new(destination)
		writer.declared = get_body_size()
		var written := body.is_empty() or writer.append(body,body.size())
		if not writer.finish() or not written:
			return _finish(progress,[])
		answer[3] = PackedByteArray()
	return _finish(progress,[answer[3]])
