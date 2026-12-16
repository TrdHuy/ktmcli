extends RefCounted

const CoreRequests = preload("res://infra/network/driver/core_requests.gd")

# Binary account verification and voice share the timed request contract.
# Initial sign-in uses a plain form POST without an application timer.
# Other forms retain the local transport limit.
const TIMED_SECONDS := 10
const FORM_SECONDS := 12
const RAW := "application/octet-stream"
const FORM := "application/x-www-form-urlencoded"
const FORMS := ["GetServerList.aspx","RegisterSDK.aspx","ChangePasswordSDK.aspx"]
enum Outcome { SUCCESS, REJECTED, TIMEOUT, TRANSPORT, HTTP_ERROR }

static func sdk_seconds(path:String,kind:String) -> int:
	var native := CoreRequests.policy()
	if not native:
		return script_sdk_seconds(path,kind)
	var actual = native.sdk_seconds(path,kind)
	if CoreRequests.mode=="native":
		return actual
	var expected = script_sdk_seconds(path,kind)
	CoreRequests.check("sdk_seconds",actual,expected)
	return expected

static func script_sdk_seconds(path:String,kind:String) -> int:
	if path=="VerifyAccount.aspx" and kind==RAW:
		return TIMED_SECONDS
	if path=="LoginSDK.aspx" and kind==FORM:
		return 0
	if path in FORMS and kind==FORM:
		return FORM_SECONDS
	return -1

static func response(result:int,status:int,body:PackedByteArray) -> Dictionary:
	var native := CoreRequests.policy()
	if not native:
		return script_response(result,status,body)
	var actual = native.response(result,status,body)
	if CoreRequests.mode=="native":
		return actual
	var expected = script_response(result,status,body)
	CoreRequests.check("response",actual,expected)
	return expected

static func script_response(result:int,status:int,body:PackedByteArray) -> Dictionary:
	if result==HTTPRequest.RESULT_TIMEOUT:
		return {"outcome":Outcome.TIMEOUT}
	if result!=HTTPRequest.RESULT_SUCCESS:
		return {"outcome":Outcome.TRANSPORT}
	if status<200 or status>=300:
		return {"outcome":Outcome.HTTP_ERROR,"status":status}
	return {"outcome":Outcome.SUCCESS,"status":status,"body":body}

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
