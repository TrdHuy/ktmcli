extends RefCounted

static var requests_core := KtmRequests.new()

# Binary account verification and voice share the timed request contract.
# Initial sign-in uses a plain form POST without an application timer.
# Other forms retain the local transport limit.
const TIMED_SECONDS := 10
const RAW := "application/octet-stream"
const FORM := "application/x-www-form-urlencoded"
enum Outcome { SUCCESS, REJECTED, TIMEOUT, TRANSPORT, HTTP_ERROR }

static func sdk_seconds(path:String,kind:String) -> int:
	return requests_core.sdk_seconds(path,kind)

static func response(result:int,status:int,body:PackedByteArray) -> Dictionary:
	return requests_core.response(result,status,body)

# Each caller attaches its own request with its own endpoint and size cap.
# No response body crosses the error boundary.
static func read(http,url:String,fields=null,seconds:float=TIMED_SECONDS) -> Dictionary:
	# SimpleHttpTask concatenates the caller's already prepared query fields.
	if fields!=null:
		var pairs := PackedStringArray()
		for key in fields:
			pairs.append(str(key)+"="+str(fields[key]))
		url += "?"+"&".join(pairs)
	http.timeout = seconds
	http.max_redirects = 0
	return await finish(http,http.request(url))

static func post(http,url:String,kind:String,body:PackedByteArray,seconds:float=TIMED_SECONDS) -> Dictionary:
	http.timeout = seconds
	http.max_redirects = 0
	var headers := PackedStringArray(["Content-Type: "+kind])
	return await finish(http,http.request_raw(url,headers,HTTPClient.METHOD_POST,body))

static func finish(http,result:int) -> Dictionary:
	if result!=OK:
		http.queue_free()
		return {"outcome":Outcome.REJECTED}
	var reply:Array = await http.request_completed
	http.queue_free()
	return response(reply[0],reply[1],reply[3])
