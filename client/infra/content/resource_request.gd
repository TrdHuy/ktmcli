extends HTTPRequest

# One request node per transfer. Parallel map and offline requests must not
# share a response code, and callers must be able to inspect it on failure.
var completed := false
var failed := false
var response_code := 0
var first_chunk := -1

func sample_body():
	if first_chunk<0 and get_downloaded_bytes()>0:
		first_chunk = Time.get_ticks_msec()

# The persistent data directory also lives on the virtual filesystem on web.
# Never turn a cache miss into a browser request or read outside the pack store.
static func cached(path:String,limit:int) -> Array:
	if not path.begins_with("user://content/") or path.contains("\\") or path.simplify_path()!=path:
		return []
	var file := FileAccess.open(path,FileAccess.READ)
	if not file:
		return []
	var size := file.get_length()
	if size>limit:
		file.close()
		return []
	var data := file.get_buffer(size)
	file.close()
	return [data] if data.size()==size else []

func read(url:String,limit:int,destination:="",progress:Dictionary={}) -> Array:
	completed = false
	failed = false
	response_code = 0
	progress.erase("response_code")
	if url.begins_with("user://"):
		var local := cached(url,limit) if destination.is_empty() else []
		progress.response_code = 0
		failed = local.is_empty()
		completed = true
		return local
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
			failed = true
			completed = true
			return []
		timeout = minf(timeout,remaining/1000.0)
	download_file = "" if web_stage else destination
	var timed := progress.has("measure")
	var start := Time.get_ticks_msec() if timed else 0
	var answer := []
	if request(url)==OK:
		if progress.has("total"):
			progress.request = self
		if timed:
			first_chunk = -1
			get_tree().process_frame.connect(sample_body)
		answer = await request_completed
		if timed:
			get_tree().process_frame.disconnect(sample_body)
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
	progress.response_code = response_code
	failed = answer.is_empty() or answer[0]!=RESULT_SUCCESS or response_code!=200
	if web_stage and not failed:
		var body:PackedByteArray = answer[3]
		preload("res://infra/content/browser_buffers.gd").response(body.size())
		var file := FileAccess.open(destination,FileAccess.WRITE) if body.size()<=limit else null
		failed = file==null or not file.store_buffer(body)
		if file:
			file.close()
		answer[3] = PackedByteArray()
	completed = true
	return [] if failed else [answer[3]]
