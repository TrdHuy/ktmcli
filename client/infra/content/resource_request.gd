extends HTTPRequest

# One request node per transfer. Parallel map and offline requests must not
# share a response code, and callers must be able to inspect it on failure.
var completed := false
var failed := false
var response_code := 0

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
	download_file = destination
	var answer := []
	if request(url)==OK:
		if progress.has("total"):
			progress.request = self
		answer = await request_completed
		progress.erase("request")
		response_code = answer[1]
	progress.response_code = response_code
	failed = answer.is_empty() or answer[0]!=RESULT_SUCCESS or response_code!=200
	completed = true
	return [] if failed else [answer[3]]
