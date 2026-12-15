extends HTTPRequest

# One request node per transfer. Parallel map and offline requests must not
# share a response code, and callers must be able to inspect it on failure.
var completed := false
var failed := false
var response_code := 0

func read(url:String,limit:int,destination:="",progress:Dictionary={}) -> Array:
	completed = false
	failed = false
	response_code = 0
	progress.erase("response_code")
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
